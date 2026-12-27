// Shaders ISF, Materials y Surface FX de MadMapper en el motor. MapikoCore lee el archivo y lo lleva a GLSL 4.50,
// MapikoShaders lo pasa a Metal (glslang y SPIRV-Cross, probados en Windows), y aquí se compila para la GPU y se
// dibuja cada cuadro en una textura del tamaño de la superficie, con sus pases, el cuadro anterior y los
// generadores. Esa textura se pone después en la superficie como una imagen más.
//
// Orientación: los shaders ISF esperan la fila de abajo primero, como en GL. Lo que dibujan aquí queda así
// (MapikoShaders voltea el vértice), y las imágenes que llegan de afuera con la fila de arriba primero
// (imágenes y videos de la superficie) se leen volteadas con `_imagen_flip`.
import Foundation
import MapikoCore
import MapikoShaders
import Metal
import MetalKit
import Observation
import QuartzCore
import os

private let registro = Logger(subsystem: "mx.entropy.mapiko", category: "isf")

/// Para pasar objetos de Metal entre el hilo principal y el compilador: Metal deja usarlos desde cualquier hilo.
nonisolated struct Enviable<T>: @unchecked Sendable {
    let valor: T
}

/// Lo que se lee del disco para compilar un shader.
nonisolated struct FuentesDeShader: Sendable {
    let fs: String
    let vs: String?
    let incluidos: [String: String]
}

/// Un shader listo para dibujar: su encabezado, dónde quedó cada cosa en Metal y la tubería.
nonisolated struct ShaderCompilado {
    let isf: ShaderISF
    let vertice: EtapaMetal
    let fragmento: EtapaMetal
    let tuberia: any MTLRenderPipelineState
    /// Las entradas por su nombre: los uniforms se buscan así en cada cuadro.
    let entradas: [String: EntradaISF]
}

/// Compila de uno en uno y fuera del hilo principal: con librerías grandes como MadNoise, glslang y el
/// compilador de Metal tardan lo bastante para trabar la salida.
private actor Compilador {
    func compilar(_ f: FuentesDeShader, defines: String, gpu: Enviable<any MTLDevice>) -> Enviable<Result<ShaderCompilado, any Error>> {
        Enviable(valor: Result {
            let isf = try analizarISF(f.fs)
            let glsl = try traducirISF(isf, vs: f.vs, incluidos: f.incluidos, defines: defines)
            let s: ShaderMetal
            do {
                s = try traducirAMetal(vertice: glsl.vertice, fragmento: glsl.fragmento)
            } catch let e as ErrorDeShader {
                let vertice = e.etapa == "vértice"
                let archivos = vertice ? glsl.archivosVertice : glsl.archivosFragmento
                throw Falla((vertice ? "In the vertex shader: " : "") + explicarError(e.registro, archivos: archivos))
            }
            let v = try gpu.valor.makeLibrary(source: s.vertice.codigo, options: nil)
            let fr = try gpu.valor.makeLibrary(source: s.fragmento.codigo, options: nil)
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = v.makeFunction(name: s.vertice.entrada)
            d.fragmentFunction = fr.makeFunction(name: s.fragmento.entrada)
            d.colorAttachments[0].pixelFormat = .rgba16Float
            let t = try gpu.valor.makeRenderPipelineState(descriptor: d)
            return ShaderCompilado(isf: isf, vertice: s.vertice, fragmento: s.fragmento, tuberia: t,
                                   entradas: Dictionary(isf.entradas.map { ($0.nombre, $0) }, uniquingKeysWith: { a, _ in a }))
        })
    }
}

/// Un valor para el búfer de uniforms, ya con el tipo que espera el shader.
private enum Uniforme {
    case f([Float])
    case i(Int32)
    case b(Bool)
}

@Observable
final class MotorISF {
    /// Las texturas de los pases y de la salida son de punto flotante: los Materials sin límite dan más de 1.
    static let formato = MTLPixelFormat.rgba16Float

    /// Por qué no compiló cada shader, por su ruta, para decirlo en el panel.
    private(set) var errores: [String: String] = [:]

    @ObservationIgnored private let gpu: any MTLDevice
    @ObservationIgnored private let compilador = Compilador()
    @ObservationIgnored private let muestreo: any MTLSamplerState
    @ObservationIgnored private var compilados: [String: ShaderCompilado] = [:]
    @ObservationIgnored private var pendientes: Set<String> = []
    /// Las versiones (ruta, contenido y defines) que no compilaron: esas no se vuelven a intentar.
    @ObservationIgnored private var fallidos: Set<String> = []
    /// Lo leído de cada shader: con qué revisión del proyecto se revisó, la huella de sus archivos y su encabezado.
    @ObservationIgnored private var analisis: [String: Analizado] = [:]
    @ObservationIgnored private var estados: [String: Estado] = [:]
    /// Las imágenes de IMPORTED por ruta, también las que no se pudieron abrir (para no leer el disco en cada cuadro).
    @ObservationIgnored private var importadas: [String: (revision: Int, huella: Int, textura: (any MTLTexture)?)] = [:]
    /// Pasa una textura a otra de distinto tamaño (ver preparar).
    @ObservationIgnored private let copiadora: (any MTLRenderPipelineState)?
    @ObservationIgnored private var disparos: Set<String> = []
    /// Para las imágenes que no hay: las entradas de imagen, por ahora.
    @ObservationIgnored private let negro: any MTLTexture
    /// Lo que se oyó en este cuadro: se analiza una vez aunque varios shaders lo usen.
    @ObservationIgnored private var audio: (hora: CFTimeInterval, cuadro: CuadroDeAudio)?
    /// Mientras se dibuja una miniatura: sus entradas de audio llegan en silencio y no encienden el micrófono.
    @ObservationIgnored private var sinMicrofono = false

    private struct Analizado {
        var revision: Int
        let huella: Int
        let encabezado: Result<ShaderISF, Falla>
    }

    /// Lo que cada superficie lleva de un cuadro al siguiente.
    private final class Estado {
        let clave: String
        let inicio: CFTimeInterval
        var generadores: Generadores
        var ultima: CFTimeInterval = -1
        var cuadro: Int32 = 0
        var tamano = (0, 0)
        /// La salida en dos texturas que se turnan: la del cuadro anterior es mm_LastFrame.
        var salidas: [any MTLTexture] = []
        var actual = 0
        /// Cada pase con destino también en dos texturas: [0] es la que se lee.
        var objetivos: [String: [any MTLTexture]] = [:]
        var curvas: [String: (puntos: [Double], textura: any MTLTexture)] = [:]
        /// Por entrada de audio: la envolvente del espectro y tres texturas que se turnan (la GPU puede seguir
        /// leyendo las de los cuadros anteriores).
        var envolventes: [String: Envolvente] = [:]
        var audio: [String: (texturas: [any MTLTexture], turno: Int)] = [:]
        var resultado: (any MTLTexture)?
        /// Por deslizador con respuesta: dónde va, camino a su valor.
        var suavizados: [String: Double] = [:]

        init(clave: String, inicio: CFTimeInterval, generadores: Generadores) {
            (self.clave, self.inicio, self.generadores) = (clave, inicio, generadores)
        }
    }

    init?(gpu: any MTLDevice) {
        let d = MTLSamplerDescriptor()
        d.minFilter = .linear
        d.magFilter = .linear
        d.sAddressMode = .clampToEdge
        d.tAddressMode = .clampToEdge
        let dn = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
        dn.usage = .shaderRead
        guard let m = gpu.makeSamplerState(descriptor: d), let n = gpu.makeTexture(descriptor: dn) else { return nil }
        var p: [UInt8] = [0, 0, 0, 255]
        n.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &p, bytesPerRow: 4)
        self.gpu = gpu
        muestreo = m
        negro = n
        let dc = MTLRenderPipelineDescriptor()
        let biblioteca = gpu.makeDefaultLibrary()
        dc.vertexFunction = biblioteca?.makeFunction(name: "copiarVertice")
        dc.fragmentFunction = biblioteca?.makeFunction(name: "copiarFragmento")
        dc.colorAttachments[0].pixelFormat = Self.formato
        copiadora = dc.vertexFunction == nil ? nil : try? gpu.makeRenderPipelineState(descriptor: dc)
    }

    /// La clave del estado de un shader en una superficie: su contenido y su efecto llevan cada uno el suyo.
    /// Lleva el archivo para que, en un fundido entre dos shaders, el que sale siga con su tiempo y su cuadro
    /// anterior. La copia que sale en un fundido (id negativo) usa la clave de su superficie.
    /// Cada escena lleva sus propios estados: una escena y su clon tienen los mismos ids de superficie.
    static func clave(_ c: CapaDeMapeo, escena: Int, efecto: Bool, ruta: String) -> String {
        "\(escena) \(c.dibujoCompartido ?? String(c.id < 0 ? -c.id - 1 : c.id)) \(efecto ? "efecto" : "contenido") \(ruta)"
    }

    /// La de un efecto de la superficie: cada efecto de la pila lleva la suya, aunque dos sean el mismo shader.
    static func claveDeEfecto(_ c: CapaDeMapeo, escena: Int, _ e: EfectoDeCapa) -> String {
        clave(c, escena: escena, efecto: true, ruta: e.id == 0 ? e.ruta : "\(e.ruta) #\(e.id)")
    }

    /// Un botón (entrada "event"): vale verdadero en el siguiente cuadro y luego vuelve a falso.
    func disparar(_ clave: String, _ nombre: String) {
        disparos.insert("\(clave) \(nombre)")
    }

    /// El encabezado del shader, para los controles del panel y para saber si es efecto.
    func encabezado(_ ruta: String, revision: Int) -> Result<ShaderISF, Falla> {
        analizado(ruta, revision: revision).encabezado
    }

    /// Se lee del disco una vez por revisión del proyecto. Si los archivos de este shader son los mismos, su huella
    /// no cambia y sigue con lo compilado y con su tiempo: elegir o importar otra cosa no lo toca.
    private func analizado(_ ruta: String, revision: Int) -> Analizado {
        if let a = analisis[ruta], a.revision == revision { return a }
        let r: Analizado
        do {
            let f = try Self.fuentes(ruta, conLibrerias: false)
            var h = Hasher()
            h.combine(f.fs)
            h.combine(f.vs)
            h.combine(f.incluidos)
            let huella = h.finalize()
            if var a = analisis[ruta], a.huella == huella {
                a.revision = revision
                analisis[ruta] = a
                return a
            }
            r = Analizado(revision: revision, huella: huella, encabezado: Result { try analizarISF(f.fs) }.mapError { Falla("\($0)") })
        } catch {
            r = Analizado(revision: revision, huella: 0, encabezado: .failure(Falla("\(error)")))
        }
        analisis[ruta] = r
        return r
    }

    /// El último cuadro del shader si todavía sirve: en el mismo cuadro (lo pide otra pantalla) o, con calor, con la
    /// GPU llena o con Heat Saver (`intervalo`), en los que se salta. `nil` si toca dibujar.
    func vigente(_ clave: String, intervalo: Double, hora: CFTimeInterval) -> (any MTLTexture)? {
        guard let e = estados[clave], let r = e.resultado, hora > e.ultima - 1,
              hora < e.ultima + max(Vigilante.compartido.intervaloDeShaders, intervalo) else { return nil }
        return r
    }

    /// Dibuja el shader de `ruta` en su textura y la devuelve, con la fila de abajo primero. `nil` mientras
    /// compila o si no compila. `entrada` es lo que hay abajo, para los efectos; `voltear`, si llega con la
    /// fila de arriba primero. Con dos pantallas, el segundo pedido del mismo cuadro recibe lo ya dibujado.
    /// `intervalo`: lo menos que pasa entre un cuadro dibujado y el siguiente (Heat Saver); entre uno y otro se
    /// reusa el último.
    func textura(_ ruta: String, clave: String, parametros: [String: [Double]], enlaces: [String: Senal] = [:],
                 respuestas: [String: Respuesta] = [:],
                 entrada: (textura: any MTLTexture, voltear: Bool)?,
                 tamano: (Int, Int), intervalo: Double = 0, revision: Int, hora: CFTimeInterval,
                 comandos: any MTLCommandBuffer) -> (any MTLTexture)? {
        if let r = vigente(clave, intervalo: intervalo, hora: hora) { return r }
        let leido = analizado(ruta, revision: revision)
        guard case .success(let nuevo) = leido.encabezado else { return nil }
        var valores = valoresPorDefecto(nuevo.entradas).merging(parametros) { _, nuevo in nuevo }
        if nuevo.entradas.contains(where: { senal(de: $0, enlaces: enlaces) != nil }) {
            aplicarAudio(&valores, entradas: nuevo.entradas, enlaces: enlaces, senales: senalesDeAudio(), respuestas: respuestas)
        }
        let defines = definesDe(nuevo, valores: valores)
        var claveDelShader = "\(ruta)#\(leido.huella)#\(defines)"
        let s: ShaderCompilado
        if let listo = compilado(ruta, clave: claveDelShader, defines: defines) {
            s = listo
        } else if let viejo = estados[clave], let anterior = compilados[viejo.clave] {
            // Mientras compila la versión nueva (otra opción del panel, el archivo cambió), sigue la de antes: en
            // pleno show la superficie no se queda vacía. Si la nueva no compila, también.
            s = anterior
            claveDelShader = viejo.clave
        } else {
            return nil
        }
        let isf = s.isf

        let e: Estado
        if let viejo = estados[clave], viejo.clave == claveDelShader {
            e = viejo
        } else {
            e = Estado(clave: claveDelShader, inicio: hora, generadores: Generadores(isf.generadores, entradas: isf.entradas))
            estados[clave] = e
        }
        let dt = e.ultima < 0 ? 0 : max(0, hora - e.ultima)
        e.ultima = hora
        // Cada deslizador con respuesta va hacia su valor (mano más audio) a su paso, en vez de saltar.
        for (n, r) in respuestas {
            guard let v = valores[n], v.count == 1 else { continue }
            let x = e.suavizados[n].map { seguir($0, hacia: v[0], dt: dt, r) } ?? v[0]
            e.suavizados[n] = x
            valores[n] = [x]
        }

        for ent in isf.entradas where ent.tipo == .event {
            valores[ent.nombre] = [disparos.remove("\(clave) \(ent.nombre)") != nil ? 1 : 0]
        }
        // time_base con bpm_sync y link_speed_to_global_bpm siguen el tempo del show.
        e.generadores.bpm = Proyecto.compartido.show.tempo
        let generados = e.generadores.paso(dt, entradas: valores)

        guard preparar(e, isf, tamano: tamano, comandos: comandos) else { return nil }
        var deAudio: [String: any MTLTexture] = [:]
        for ent in isf.entradas where ent.tipo == .audio || ent.tipo == .audiofft {
            if let t = texturaDeAudio(e, ent, dt: dt, hora: hora) { deAudio[ent.nombre] = t }
        }
        let entradaDeEfecto = isf.entradaDeEfecto
        let carpeta = Self.archivo(ruta).deletingLastPathComponent()

        // Dónde está cada imagen que el shader puede leer, y si hay que voltearla.
        func imagen(_ n: String) -> (any MTLTexture, Bool)? {
            if n == "mm_LastFrame" { return (e.salidas[1 - e.actual], false) }
            if let t = deAudio[n] { return (t, false) }
            if let o = e.objetivos[n] { return (o[0], false) }
            if n == entradaDeEfecto, let entrada { return (entrada.textura, entrada.voltear) }
            if let i = isf.importados.first(where: { $0.nombre == n }), let t = importada(i, carpeta: carpeta, revision: revision) {
                return (t, false)
            }
            if let ent = s.entradas[n], ent.tipo == .curve,
               let t = curva(e, n, valores[n] ?? [0, 0, 1, 1]) {
                return (t, false)
            }
            // La cámara, con la fila de arriba primero. Las miniaturas no la encienden.
            if !sinMicrofono, let cual = EntradaDeCamara(n) {
                // La IA corre solo si el shader compilado de verdad lee la silueta (no con Bright UV ni Dark Backlight).
                let leida = s.fragmento.texturas[n] != nil || s.vertice.texturas[n] != nil
                let c = Camara.compartida.texturas(gpu: gpu, silueta: cual == .silueta && leida)
                if let t = cual == .imagen ? c.imagen : c.silueta { return (t, true) }
            }
            return (negro, false)
        }

        let ahora = Date()
        var pase: Int32 = 0
        var tamanoDelPase = tamano

        func valor(_ n: String) -> Uniforme? {
            switch n {
            case "PASSINDEX": return .i(pase)
            case "RENDERSIZE": return .f([Float(tamanoDelPase.0), Float(tamanoDelPase.1)])
            case "TIME": return .f([Float(hora - e.inicio)])
            case "TIMEDELTA": return .f([Float(dt)])
            case "FRAMEINDEX": return .i(e.cuadro)
            case "DATE":
                let fecha = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second, .nanosecond], from: ahora)
                let segundosDelDia = Float((fecha.hour ?? 0) * 3600 + (fecha.minute ?? 0) * 60 + (fecha.second ?? 0))
                    + Float(fecha.nanosecond ?? 0) / 1e9
                return .f([Float(fecha.year ?? 0), Float(fecha.month ?? 0), Float(fecha.day ?? 0), segundosDelDia])
            case "CLOCK_TIME": return .f([Float(ahora.timeIntervalSince1970.truncatingRemainder(dividingBy: 86400))])
            default: break
            }
            if let g = generados[n] { return .f([Float(g)]) }
            if let ent = s.entradas[n] {
                let v = valores[n] ?? [0]
                switch ent.tipo {
                case .bool, .event: return .b((v.first ?? 0) != 0)
                case .long, .int: return .i(Int32((v.first ?? 0).rounded()))
                default: return .f(v.map { Float($0) })
                }
            }
            // Lo que acompaña a cada imagen: _nombre_imgSize, _nombre_imgRect, _nombre_flip.
            for sufijo in ["_imgSize", "_imgRect", "_flip"] where n.hasPrefix("_") && n.hasSuffix(sufijo) {
                let nombre = String(n.dropFirst().dropLast(sufijo.count))
                guard let r = imagen(nombre) else { return nil }
                let (t, voltear) = r
                switch sufijo {
                case "_imgSize": return .f([Float(t.width), Float(t.height)])
                case "_imgRect": return .f([0, 0, Float(t.width), Float(t.height)])
                default: return .b(voltear)
                }
            }
            return nil
        }

        for (i, p) in isf.pases.enumerated() {
            pase = Int32(i)
            let destino: any MTLTexture
            if let o = p.objetivo, let par = e.objetivos[o] {
                destino = par[1]
            } else {
                destino = e.salidas[e.actual]
            }
            tamanoDelPase = (destino.width, destino.height)
            let d = MTLRenderPassDescriptor()
            d.colorAttachments[0].texture = destino
            d.colorAttachments[0].loadAction = .clear
            d.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            d.colorAttachments[0].storeAction = .store
            guard let cod = comandos.makeRenderCommandEncoder(descriptor: d) else { return nil }
            cod.setRenderPipelineState(s.tuberia)
            atar(s.vertice, vertice: true, cod, valor, imagen)
            atar(s.fragmento, vertice: false, cod, valor, imagen)
            cod.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            cod.endEncoding()
            // Lo recién dibujado pasa a ser lo que leen los pases siguientes (y el cuadro que sigue).
            if let o = p.objetivo, let par = e.objetivos[o] {
                e.objetivos[o] = [par[1], par[0]]
            }
        }
        e.resultado = e.salidas[e.actual]
        e.actual = 1 - e.actual
        e.cuadro &+= 1
        return e.resultado
    }

    /// La miniatura de un shader para la galería: lo dibuja 12 cuadros seguidos (del segundo 0 al 2.2) en una
    /// textura chica, sin micrófono, y devuelve el último, con la fila de abajo primero. Un efecto recibe
    /// `entrada` como lo de abajo. `nil` mientras compila o si no compila (ver `errores`).
    func miniatura(_ ruta: String, tamano: (Int, Int), entrada: (any MTLTexture)?, comandos: any MTLCommandBuffer) -> (any MTLTexture)? {
        let clave = "miniatura \(ruta)"
        let base = CACurrentMediaTime()
        sinMicrofono = true
        defer {
            sinMicrofono = false
            estados[clave] = nil
        }
        var r: (any MTLTexture)?
        for k in 0..<12 {
            r = textura(ruta, clave: clave, parametros: [:], entrada: entrada.map { ($0, false) }, tamano: tamano,
                        revision: 0, hora: base + Double(k) * 0.2, comandos: comandos)
            if r == nil { return nil }
        }
        return r
    }

    /// Suelta lo compilado de un shader que ya no se usa (el de una miniatura ya hecha).
    func olvidar(_ ruta: String) {
        compilados = compilados.filter { !$0.key.hasPrefix("\(ruta)#") }
        analisis[ruta] = nil
    }

    /// Cuando iOS avisa que falta memoria: las imágenes de los shaders se vuelven a leer cuando hagan falta, y
    /// de lo compilado se queda solo lo que se está dibujando.
    func liberar() {
        importadas = [:]
        let enUso = Set(estados.values.map(\.clave))
        compilados = compilados.filter { enUso.contains($0.key) }
    }

    /// Se olvida de los shaders que nadie dibujó en el último segundo y medio. Por tiempo y no por lista: el
    /// proyector y la vista previa pueden dibujar escenas distintas, y cada uno dibuja solo la suya.
    func conservar(hora: CFTimeInterval) {
        if estados.values.contains(where: { $0.ultima < hora - 1.5 }) {
            estados = estados.filter { $0.value.ultima >= hora - 1.5 }
        }
    }

    // MARK: Compilación

    private func compilado(_ ruta: String, clave: String, defines: String) -> ShaderCompilado? {
        if let s = compilados[clave] { return s }
        guard !pendientes.contains(clave) else { return nil }
        // Un shader que no compiló no se vuelve a intentar hasta que cambie (otra revisión u otros defines).
        guard !fallidos.contains(clave) else { return nil }
        let fuentes: FuentesDeShader
        do {
            fuentes = try Self.fuentes(ruta, conLibrerias: true)
        } catch {
            errores[ruta] = "Couldn't read: \(error.localizedDescription)"
            fallidos.insert(clave)
            return nil
        }
        pendientes.insert(clave)
        if errores[ruta] != nil { errores[ruta] = nil }
        let gpu = Enviable(valor: gpu)
        let compilador = compilador
        Task { [self] in
            let r = await compilador.compilar(fuentes, defines: defines, gpu: gpu)
            pendientes.remove(clave)
            switch r.valor {
            case .success(let s):
                compilados[clave] = s
            case .failure(let error):
                registro.error("\(ruta, privacy: .public) no compiló: \(String(describing: error), privacy: .public)")
                errores[ruta] = (error as? Falla)?.errorDescription ?? String(describing: error)
                fallidos.insert(clave)
            }
        }
        return nil
    }

    /// Compila un .fs suelto sin ponerlo en ninguna superficie (lo que escribe Claude), con el mismo compilador que
    /// los demás: `nil` si compila, o por qué no, explicado como en el panel.
    func probar(_ fs: String) async -> String? {
        let isf: ShaderISF
        do {
            isf = try analizarISF(fs)
        } catch {
            return (error as? Falla)?.errorDescription ?? String(describing: error)
        }
        let r = await compilador.compilar(FuentesDeShader(fs: fs, vs: nil, incluidos: Self.librerias),
                                          defines: definesDe(isf, valores: valoresPorDefecto(isf.entradas)),
                                          gpu: Enviable(valor: gpu))
        if case .failure(let e) = r.valor { return (e as? Falla)?.errorDescription ?? String(describing: e) }
        return nil
    }

    /// Las librerías de MadMapper que trae la app. No cambian: se leen una vez.
    private static let librerias: [String: String] = {
        guard let libs = Bundle.main.url(forResource: "Librerias", withExtension: nil, subdirectory: "Shaders") else { return [:] }
        var r: [String: String] = [:]
        for f in (try? FileManager.default.contentsOfDirectory(atPath: libs.path(percentEncoded: false))) ?? []
        where f.lowercased().hasSuffix(".glsl") {
            r[f] = try? leer(libs.appending(path: f))
        }
        return r
    }()

    /// El .fs, su .vs si hay, y los archivos que puede incluir: las librerías de MadMapper que trae la app y
    /// los .glsl de su carpeta (que mandan si se llaman igual).
    private static func fuentes(_ ruta: String, conLibrerias: Bool) throws -> FuentesDeShader {
        let fs = archivo(ruta)
        let carpeta = fs.deletingLastPathComponent()
        let fm = FileManager.default
        var incluidos = conLibrerias ? librerias : [:]
        for f in (try? fm.contentsOfDirectory(atPath: carpeta.path(percentEncoded: false))) ?? [] where f.lowercased().hasSuffix(".glsl") {
            incluidos[f] = try leer(carpeta.appending(path: f))
        }
        let vs = fs.deletingPathExtension().appendingPathExtension("vs")
        return FuentesDeShader(fs: try leer(fs),
                               vs: fm.fileExists(atPath: vs.path(percentEncoded: false)) ? try leer(vs) : nil,
                               incluidos: incluidos)
    }

    /// Dónde está un shader: su ruta dentro de la carpeta de medios, o una ruta completa (empieza con /), como
    /// los que trae la app cuando se dibuja su miniatura.
    static func archivo(_ ruta: String) -> URL {
        ruta.hasPrefix("/") ? URL(filePath: ruta) : Proyecto.carpetaDeMedios.appending(path: ruta)
    }

    /// Casi todos vienen en UTF-8; algunos viejos, en Latin-1.
    static func leer(_ url: URL) throws -> String {
        let datos = try Data(contentsOf: url)
        return String(data: datos, encoding: .utf8) ?? String(data: datos, encoding: .isoLatin1) ?? ""
    }

    // MARK: Texturas

    /// Las texturas de la salida y de los pases, del tamaño pedido. Si cambia el tamaño (la superficie, o la calidad
    /// que baja por la carga) se hacen de nuevo con lo que tenían las anteriores, para que un eco no se corte.
    private func preparar(_ e: Estado, _ isf: ShaderISF, tamano: (Int, Int), comandos: any MTLCommandBuffer) -> Bool {
        var nuevas: [(textura: any MTLTexture, de: (any MTLTexture)?)] = []
        func hacer(_ w: Int, _ h: Int, de vieja: (any MTLTexture)?) -> (any MTLTexture)? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.formato, width: max(w, 1), height: max(h, 1), mipmapped: false)
            d.usage = [.shaderRead, .renderTarget]
            d.storageMode = .private
            let t = gpu.makeTexture(descriptor: d)
            if let t { nuevas.append((t, vieja)) }
            return t
        }
        if e.salidas.isEmpty || e.tamano != tamano {
            guard let a = hacer(tamano.0, tamano.1, de: e.salidas.first),
                  let b = hacer(tamano.0, tamano.1, de: e.salidas.last) else { return false }
            e.salidas = [a, b]
            e.tamano = tamano
        }
        let variables = ["WIDTH": Double(tamano.0), "HEIGHT": Double(tamano.1)]
        for p in isf.pases {
            guard let o = p.objetivo else { continue }
            let w = p.ancho.flatMap { try? evaluarTamano($0, variables: variables) } ?? Double(tamano.0)
            let h = p.alto.flatMap { try? evaluarTamano($0, variables: variables) } ?? Double(tamano.1)
            let (wi, hi) = (min(max(Int(w.rounded()), 1), 4096), min(max(Int(h.rounded()), 1), 4096))
            if let par = e.objetivos[o], par[0].width == wi, par[0].height == hi { continue }
            guard let a = hacer(wi, hi, de: e.objetivos[o]?.first), let b = hacer(wi, hi, de: e.objetivos[o]?.last) else { return false }
            e.objetivos[o] = [a, b]
        }
        // Las texturas nuevas empiezan en transparente (Metal no las limpia solo) o con lo de la anterior.
        for (t, vieja) in nuevas {
            let d = MTLRenderPassDescriptor()
            d.colorAttachments[0].texture = t
            d.colorAttachments[0].loadAction = .clear
            d.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            d.colorAttachments[0].storeAction = .store
            guard let cod = comandos.makeRenderCommandEncoder(descriptor: d) else { continue }
            if let vieja, let copiadora {
                cod.setRenderPipelineState(copiadora)
                cod.setFragmentTexture(vieja, index: 0)
                cod.setFragmentSamplerState(muestreo, index: 0)
                cod.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            }
            cod.endEncoding()
        }
        return true
    }

    /// Una imagen de IMPORTED, de la carpeta del shader, con la fila de abajo primero como espera ISF.
    private func importada(_ i: ImportadoISF, carpeta: URL, revision: Int) -> (any MTLTexture)? {
        let url = carpeta.appending(path: i.ruta)
        let k = url.path(percentEncoded: false)
        if let i = importadas[k], i.revision == revision { return i.textura }
        let huella = Proyecto.huellaDeArchivo(url)
        if let i = importadas[k], i.huella == huella {
            importadas[k]?.revision = revision
            return i.textura
        }
        let opciones: [MTKTextureLoader.Option: Any] = [.SRGB: false, .origin: MTKTextureLoader.Origin.bottomLeft]
        do {
            let t = try MTKTextureLoader(device: gpu).newTexture(URL: url, options: opciones)
            importadas[k] = (revision, huella, t)
            return t
        } catch {
            registro.error("no se pudo abrir \(i.ruta, privacy: .public): \(error.localizedDescription, privacy: .public)")
            importadas[k] = (revision, huella, nil)
            return nil
        }
    }

    /// Kick, snare, hats, bajo, melodía y nivel: de la timeline mientras suena; si no, del micrófono, que se
    /// enciende la primera vez que un shader tiene una entrada enlazada.
    func senalesDeAudio() -> [Senal: Double] {
        if sinMicrofono { return [:] }
        let timeline = ReproductorDeAudio.compartido
        if timeline.sonando { return timeline.senales() }
        EntradaDeAudio.compartido.encender()
        return EntradaDeAudio.compartido.senales()
    }

    /// Una entrada de audio es una textura de una fila: la onda (de -1 a 1) o el espectro con su envolvente
    /// (de 0 a 1). Mientras suena el audio de la timeline, los shaders oyen ese; si no, el micrófono, que se
    /// enciende la primera vez que se pide.
    private func texturaDeAudio(_ e: Estado, _ ent: EntradaISF, dt: Double, hora: CFTimeInterval) -> (any MTLTexture)? {
        if sinMicrofono { return nil }
        let timeline = ReproductorDeAudio.compartido
        let fuente = EntradaDeAudio.compartido
        if !timeline.sonando { fuente.encender() }
        if audio?.hora != hora {
            audio = (hora, timeline.sonando ? timeline.cuadro() : fuente.cuadro(ganancia: Proyecto.compartido.show.gananciaDeAudio))
        }
        guard let a = audio?.cuadro else { return nil }
        let valores: [Float]
        if ent.tipo == .audio {
            valores = a.onda(ent.muestras ?? 512)
        } else {
            var env = e.envolventes[ent.nombre] ?? Envolvente()
            valores = env.paso(a.espectro(ent.muestras ?? 256), dt: dt, ataque: ent.ataque, caida: ent.caida, liberacion: ent.liberacion)
            e.envolventes[ent.nombre] = env
        }
        var medios = valores.map { Float16($0) }
        var par = e.audio[ent.nombre] ?? (texturas: [], turno: 0)
        if par.texturas.first?.width != medios.count {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Float, width: medios.count, height: 1, mipmapped: false)
            d.usage = .shaderRead
            par.texturas = (0..<3).compactMap { _ in gpu.makeTexture(descriptor: d) }
            guard par.texturas.count == 3 else { return nil }
        }
        par.turno = (par.turno + 1) % 3
        let t = par.texturas[par.turno]
        t.replace(region: MTLRegionMake2D(0, 0, medios.count, 1), mipmapLevel: 0, withBytes: &medios, bytesPerRow: medios.count * 2)
        e.audio[ent.nombre] = par
        return t
    }

    /// Una curva de MadMapper es una textura de 256×1 con su valor en cada x.
    private func curva(_ e: Estado, _ nombre: String, _ puntos: [Double]) -> (any MTLTexture)? {
        if let c = e.curvas[nombre], c.puntos == puntos { return c.textura }
        var bytes = muestrearCurva(puntos).map { UInt8(($0 * 255).rounded()) }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: bytes.count, height: 1, mipmapped: false)
        d.usage = .shaderRead
        guard let t = gpu.makeTexture(descriptor: d) else { return nil }
        t.replace(region: MTLRegionMake2D(0, 0, bytes.count, 1), mipmapLevel: 0, withBytes: &bytes, bytesPerRow: bytes.count)
        e.curvas[nombre] = (puntos, t)
        return t
    }

    // MARK: Uniforms

    /// Llena el búfer de uniforms de una etapa con los valores de ahora y le pone sus texturas.
    private func atar(_ etapa: EtapaMetal, vertice: Bool, _ cod: any MTLRenderCommandEncoder,
                      _ valor: (String) -> Uniforme?, _ imagen: (String) -> (any MTLTexture, Bool)?) {
        if let indice = etapa.buferDeUniformes, etapa.tamanoDeUniformes > 0 {
            var datos = [UInt8](repeating: 0, count: etapa.tamanoDeUniformes)
            datos.withUnsafeMutableBytes { p in
                for (nombre, desde) in etapa.desplazamientos {
                    guard let u = valor(nombre) else { continue }
                    switch u {
                    case .f(let xs):
                        for (k, x) in xs.enumerated() where desde + 4 * k + 4 <= p.count {
                            p.storeBytes(of: x, toByteOffset: desde + 4 * k, as: Float.self)
                        }
                    case .i(let x):
                        if desde + 4 <= p.count { p.storeBytes(of: x, toByteOffset: desde, as: Int32.self) }
                    case .b(let x):
                        if desde + 4 <= p.count { p.storeBytes(of: UInt32(x ? 1 : 0), toByteOffset: desde, as: UInt32.self) }
                    }
                }
            }
            if datos.count <= 4096 {
                if vertice {
                    cod.setVertexBytes(datos, length: datos.count, index: indice)
                } else {
                    cod.setFragmentBytes(datos, length: datos.count, index: indice)
                }
            } else if let b = gpu.makeBuffer(bytes: datos, length: datos.count, options: []) {
                if vertice {
                    cod.setVertexBuffer(b, offset: 0, index: indice)
                } else {
                    cod.setFragmentBuffer(b, offset: 0, index: indice)
                }
            }
        }
        for (nombre, indice) in etapa.texturas {
            guard let t = imagen(nombre)?.0 else { continue }
            if vertice {
                cod.setVertexTexture(t, index: indice)
                cod.setVertexSamplerState(muestreo, index: indice)
            } else {
                cod.setFragmentTexture(t, index: indice)
                cod.setFragmentSamplerState(muestreo, index: indice)
            }
        }
    }
}
