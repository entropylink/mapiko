// El motor de dibujo: todas las superficies visibles con su contenido, en Metal, en orden de abajo hacia arriba.
// Dibuja igual en el proyector y en la vista previa del iPad. Las mallas salen de MapikoCore (probadas en
// Windows); aquí solo se suben a la GPU y se dibujan.
import AVFoundation
import CoreGraphics
import CoreVideo
import ImageIO
import MapikoCore
import Metal
import MetalKit
import QuartzCore
import os

private nonisolated let registro = Logger(subsystem: "mx.entropy.mapiko", category: "motor")

/// Mismo orden y tamaño que `Estilo` en Render.metal.
private struct Estilo {
    var forma: Int32
    var difuminado: Float
    var opacidad: Float = 1
    var tiempo: Float = 0
    var recorte = SIMD4<Float>(0, 0, 1, 1)
    var generador: Int32 = 0
    var matiz: Float = 0
    var tinte = SIMD4<Float>(0, 0, 0, 0)
    var acomodoS = SIMD4<Float>(1, 0, 0, 0)
    var acomodoT = SIMD4<Float>(0, 1, 0, 0)
    var mascara: Int32 = 0
    var recortar: Int32 = 0
    var lienzo = SIMD2<Float>(1, 1)
    var planoS = SIMD4<Float>(0, 0, 0, 0)
    var planoT = SIMD4<Float>(0, 0, 0, 0)
    var planoW = SIMD4<Float>(0, 0, 0, 0)

    /// El contenido va por lugar del lienzo: `m` es la matriz de 3×3 de `CajaPlana.matriz`.
    mutating func poner(plano m: [Double]) {
        let f = m.map(Float.init)
        planoS = SIMD4<Float>(f[0], f[1], f[2], 0)
        planoT = SIMD4<Float>(f[3], f[4], f[5], 0)
        planoW = SIMD4<Float>(f[6], f[7], f[8], 0)
    }
}

/// Mismo orden y tamaño que `PatronDeLuz` en Render.metal: lo que proyecta el AI mapping mientras escanea.
struct PatronDeLuz: Equatable {
    var eje: Int32
    var bit: Int32 = 0
    var bits: Int32 = 0
    var invertido: Int32 = 0
    var lienzo = SIMD2<Float>(1, 1)

    static let blanco = PatronDeLuz(eje: 2)
    static let negro = PatronDeLuz(eje: 3)
}

/// Mismo orden y tamaño que `Mezclador` en Render.metal.
private struct Mezclador {
    var tipo: Int32
    var k: Float
}

/// Lo que se dibuja: el mapeo de una escena. El id separa lo guardado de cada escena (mallas, máscaras, shaders),
/// porque una escena y su clon tienen los mismos ids de superficie.
struct EscenaADibujar {
    let mapeo: Mapeo
    let id: Int
}

/// Las mallas y las máscaras se guardan por escena y superficie.
private struct Llave: Hashable {
    let escena: Int
    let id: Int
}

final class Motor {
    /// Mientras el AI mapping escanea, todas las salidas proyectan esto en lugar del show.
    static var patron: PatronDeLuz?
    /// Mientras se endereza la pared, todas las salidas proyectan la rejilla en lugar del show.
    static var enderezando = false
    /// `nil` solo si no hay GPU de Metal, lo que no pasa en un iPad real.
    static let compartido: Motor? = Motor()
    static let formato = MTLPixelFormat.bgra8Unorm

    let gpu: MTLDevice
    let medios: Medios
    /// Los shaders ISF y de MadMapper: se dibujan cada uno en su textura antes que las superficies.
    let isf: MotorISF
    private let cola: MTLCommandQueue
    /// Agranda con MetalFX los shaders que se dibujaron más chicos por la carga.
    private let reescalador: Reescalador
    /// Una tubería por cada shader y cada mezcla: la mezcla es el blending de la GPU, fijo en la tubería.
    private let tuberias: [String: [Mezcla: MTLRenderPipelineState]]
    private let muestreo: MTLSamplerState
    /// Los generadores cuentan el tiempo desde que arrancó la app.
    private let inicio = CACurrentMediaTime()
    private var mallas: [Llave: (superficie: Superficie, vertices: MTLBuffer, indices: MTLBuffer, cuenta: Int)] = [:]
    /// La forma de cada máscara dibujada en una textura, y el cuadro de todo el lienzo donde se pone.
    private var tapas: [Llave: (superficie: Superficie, difuminado: Double, lienzo: Punto, textura: MTLTexture)] = [:]
    /// Cuándo se usó por última vez cada malla y cada máscara: lo que nadie dibuja en dos segundos se suelta.
    private var usadas: [Llave: CFTimeInterval] = [:]
    private var ultimaLimpieza: CFTimeInterval = 0
    /// Cuadros mandados a la GPU que no ha terminado, por pantalla.
    private var enVuelo: [ObjectIdentifier: Int] = [:]
    private var todoElLienzo: (lienzo: Punto, vertices: MTLBuffer, indices: MTLBuffer)?
    /// Durante una transición, las dos escenas se dibujan aparte en estas texturas (del tamaño de la salida).
    private var intermedias: [String: [MTLTexture]] = [:]
    private var ultimaTransicion: CFTimeInterval = 0
    /// Lo que MetalFX agranda en este cuadro va en este paquete, que se manda antes que el de las superficies. Solo
    /// existe si hay algo que agrandar.
    private var deReescalar: (any MTLCommandBuffer)?
    private let juntar: MTLRenderPipelineState

    private init?() {
        guard let gpu = MTLCreateSystemDefaultDevice(),
              let cola = gpu.makeCommandQueue(),
              let biblioteca = gpu.makeDefaultLibrary()
        else {
            registro.error("sin GPU de Metal o sin shaders compilados")
            return nil
        }
        func tuberia(_ fragmento: String, _ mezcla: Mezcla) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = biblioteca.makeFunction(name: "vertice")
            d.fragmentFunction = biblioteca.makeFunction(name: fragmento)
            let color = d.colorAttachments[0]!
            color.pixelFormat = Motor.formato
            // Los shaders dan el color multiplicado por su alfa (c·a, a); abajo ya hay d. Con eso:
            // normal c·a + d(1-a), suma c·a + d, pantalla c·a + d(1-c·a), multiplicar d·c·a + d(1-a).
            // Las máscaras multiplican igual: el shader ya les cambió c por lo que dejan pasar.
            color.isBlendingEnabled = true
            color.rgbBlendOperation = .add
            color.alphaBlendOperation = .add
            color.sourceAlphaBlendFactor = .one
            color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            switch mezcla {
            case .normal:
                color.sourceRGBBlendFactor = .one
                color.destinationRGBBlendFactor = .oneMinusSourceAlpha
            case .suma:
                color.sourceRGBBlendFactor = .one
                color.destinationRGBBlendFactor = .one
            case .pantalla:
                color.sourceRGBBlendFactor = .one
                color.destinationRGBBlendFactor = .oneMinusSourceColor
            case .multiplicar, .mascara, .mascaraDeColor:
                color.sourceRGBBlendFactor = .destinationColor
                color.destinationRGBBlendFactor = .oneMinusSourceAlpha
            }
            do {
                return try gpu.makeRenderPipelineState(descriptor: d)
            } catch {
                registro.error("shader \(fragmento, privacy: .public) \(mezcla.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
                return nil
            }
        }
        let dm = MTLSamplerDescriptor()
        dm.minFilter = .linear
        dm.magFilter = .linear
        dm.sAddressMode = .clampToEdge
        dm.tAddressMode = .clampToEdge
        var tuberias: [String: [Mezcla: MTLRenderPipelineState]] = [:]
        let sinMezcla: Set = ["tapa", "patronDeLuz", "rejillaDePared"]
        for f in ["conTextura", "blanco", "alineacion", "generador", "tapa", "patronDeLuz", "rejillaDePared"] {
            for mezcla in Mezcla.allCases where !sinMezcla.contains(f) || mezcla == .normal {
                guard let t = tuberia(f, mezcla) else { return nil }
                tuberias[f, default: [:]][mezcla] = t
            }
        }
        // Para juntar las dos escenas de una transición: sin blending, tapa todo.
        let dj = MTLRenderPipelineDescriptor()
        dj.vertexFunction = biblioteca.makeFunction(name: "vertice")
        dj.fragmentFunction = biblioteca.makeFunction(name: "transicion")
        dj.colorAttachments[0].pixelFormat = Motor.formato
        guard let m = gpu.makeSamplerState(descriptor: dm), let isf = MotorISF(gpu: gpu),
              let juntar = try? gpu.makeRenderPipelineState(descriptor: dj) else { return nil }
        self.juntar = juntar
        self.isf = isf
        self.gpu = gpu
        self.cola = cola
        self.tuberias = tuberias
        muestreo = m
        medios = Medios(gpu: gpu)
        reescalador = Reescalador(gpu: gpu)
    }

    /// Dibuja un cuadro de una escena. `hora` es cuándo se va a ver (targetTimestamp del CADisplayLink), para
    /// pedirle a cada video justo ese cuadro. `zona` es la parte del lienzo que se ve (la lupa); sin ella, todo.
    /// Con `desde`, está a la mitad de una transición: se dibujan las dos escenas y se juntan.
    func dibujar(en capa: CAMetalLayer, _ escena: EscenaADibujar,
                 desde: (escena: EscenaADibujar, tipo: TipoDeTransicion, avance: Double)? = nil,
                 revision: Int, hora: CFTimeInterval, zona: CGRect? = nil) {
        // Si la GPU va atrasada con esta pantalla, este cuadro se salta: esperar un dibujable libre trabaría toda
        // la app (se pide en el hilo principal), y el siguiente cuadro ya trae la hora correcta.
        let pantalla = ObjectIdentifier(capa)
        guard enVuelo[pantalla, default: 0] < 2 else { return }
        guard let dibujable = capa.nextDrawable(), let comandos = cola.makeCommandBuffer() else { return }
        let destino = dibujable.texture
        let lienzo = escena.mapeo.lienzo
        if let d = desde, let par = intermediasDe(destino.width, destino.height), let q = cuadroDe(lienzo) {
            ultimaTransicion = hora
            pintar(d.escena, en: par[0], revision: revision, hora: hora, zona: zona, comandos: comandos)
            pintar(escena, en: par[1], revision: revision, hora: hora, zona: zona, comandos: comandos)
            let pase = MTLRenderPassDescriptor()
            pase.colorAttachments[0].texture = destino
            pase.colorAttachments[0].loadAction = .dontCare
            pase.colorAttachments[0].storeAction = .store
            if let cod = comandos.makeRenderCommandEncoder(descriptor: pase) {
                var vista = SIMD4<Float>(0, 0, Float(lienzo.x), Float(lienzo.y))
                var m = Mezclador(tipo: Int32(TipoDeTransicion.allCases.firstIndex(of: d.tipo) ?? 1), k: Float(d.avance))
                cod.setRenderPipelineState(juntar)
                cod.setVertexBuffer(q.vertices, offset: 0, index: 0)
                cod.setVertexBytes(&vista, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
                cod.setFragmentBytes(&m, length: MemoryLayout<Mezclador>.stride, index: 0)
                cod.setFragmentTexture(par[0], index: 0)
                cod.setFragmentTexture(par[1], index: 1)
                cod.setFragmentSamplerState(muestreo, index: 0)
                cod.drawIndexedPrimitives(type: .triangle, indexCount: 6, indexType: .uint16,
                                          indexBuffer: q.indices, indexBufferOffset: 0)
                cod.endEncoding()
            }
        } else {
            pintar(escena, en: destino, revision: revision, hora: hora, zona: zona, comandos: comandos)
        }
        if let r = deReescalar {
            deReescalar = nil
            r.addCompletedHandler { hecho in
                let (a, b) = (hecho.gpuStartTime, hecho.gpuEndTime)
                Task { @MainActor in Vigilante.compartido.medirShaders(de: a, a: b) }
            }
            r.commit()
        }
        comandos.present(dibujable)
        enVuelo[pantalla, default: 0] += 1
        comandos.addCompletedHandler { [weak self] hecho in
            let (a, b) = (hecho.gpuStartTime, hecho.gpuEndTime)
            Task { @MainActor in
                self?.enVuelo[pantalla, default: 1] -= 1
                Vigilante.compartido.medirGPU(de: a, a: b)
            }
        }
        comandos.commit()

        medios.pausarVideos(hora: hora)
        isf.conservar(hora: hora)
        if hora - ultimaLimpieza > 1 {
            ultimaLimpieza = hora
            let viejas = Set(usadas.filter { $0.value < hora - 2 }.map(\.key))
            if !viejas.isEmpty {
                mallas = mallas.filter { !viejas.contains($0.key) }
                tapas = tapas.filter { !viejas.contains($0.key) }
                usadas = usadas.filter { !viejas.contains($0.key) }
            }
            if !intermedias.isEmpty, hora - ultimaTransicion > 5 { intermedias = [:] }
            if lookSuave.values.contains(where: { $0.hora < hora - 2 }) { lookSuave = lookSuave.filter { $0.value.hora >= hora - 2 } }
            medios.precargar(Proyecto.compartido.imagenesDelShow, revision: revision)
            EntradaDeAudio.compartido.revisarUso(hora)
        }
    }

    /// Dibuja todas las superficies visibles de una escena en `textura`, sobre negro.
    private func pintar(_ escena: EscenaADibujar, en textura: MTLTexture, revision: Int, hora: CFTimeInterval,
                        zona: CGRect?, comandos: any MTLCommandBuffer) {
        let mapeo = escena.mapeo
        let zonas = mapeo.zonasUnidas()
        let pared = Proyecto.compartido.pared
        // Don't Distort: dónde va plano el contenido de cada una.
        let cajas = Dictionary(mapeo.capas.filter { $0.plana && !$0.oculta && $0.superficie.forma != .mascara }.compactMap { c in
            mapeo.cajaPlana(c.id, pared: pared).map { (c.id, $0) }
        }, uniquingKeysWith: { a, _ in a })
        let texturas = texturasDe(escena, zonas: zonas, cajas: cajas, revision: revision, hora: hora)
        let senales: [Senal: Double] = mapeo.capas.contains { $0.colorConAudio.map { $0 != .ninguna } ?? false }
            ? isf.senalesDeAudio() : [:]
        let pase = MTLRenderPassDescriptor()
        pase.colorAttachments[0].texture = textura
        pase.colorAttachments[0].loadAction = .clear
        pase.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        pase.colorAttachments[0].storeAction = .store
        guard let cod = comandos.makeRenderCommandEncoder(descriptor: pase) else { return }

        let z = zona ?? CGRect(x: 0, y: 0, width: mapeo.lienzo.x, height: mapeo.lienzo.y)
        var vista = SIMD4<Float>(Float(z.minX), Float(z.minY), Float(z.width), Float(z.height))
        cod.setVertexBytes(&vista, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
        cod.setFragmentSamplerState(muestreo, index: 0)
        if var p = Motor.patron, let q = cuadroDe(mapeo.lienzo) {
            p.lienzo = SIMD2<Float>(Float(mapeo.lienzo.x), Float(mapeo.lienzo.y))
            cod.setRenderPipelineState(tuberia("patronDeLuz", .normal))
            cod.setVertexBuffer(q.vertices, offset: 0, index: 0)
            cod.setFragmentBytes(&p, length: MemoryLayout<PatronDeLuz>.stride, index: 0)
            cod.drawIndexedPrimitives(type: .triangle, indexCount: 6, indexType: .uint16,
                                      indexBuffer: q.indices, indexBufferOffset: 0)
            cod.endEncoding()
            return
        }
        if Motor.enderezando, let q = cuadroDe(mapeo.lienzo) {
            var estilo = Estilo(forma: 0, difuminado: 0)
            let cuadro = mapeo.lienzo.y / 9
            let m = pared.matriz(mapeo.lienzo)
            estilo.poner(plano: m.prefix(6).map { $0 / cuadro } + m.suffix(3))
            cod.setRenderPipelineState(tuberia("rejillaDePared", .normal))
            cod.setVertexBuffer(q.vertices, offset: 0, index: 0)
            cod.setFragmentBytes(&estilo, length: MemoryLayout<Estilo>.stride, index: 0)
            cod.drawIndexedPrimitives(type: .triangle, indexCount: 6, indexType: .uint16,
                                      indexBuffer: q.indices, indexBufferOffset: 0)
            cod.endEncoding()
            return
        }
        let tiempo = Float(hora - inicio)
        for c in mapeo.capas where !c.oculta {
            let llave = Llave(escena: escena.id, id: c.id)
            usadas[llave] = hora
            if c.superficie.forma == .mascara {
                guard let t = tapaDe(c, llave, lienzo: mapeo.lienzo), let q = cuadroDe(mapeo.lienzo) else { continue }
                var estilo = Estilo(forma: c.invertida ? 4 : 3, difuminado: 0)
                cod.setRenderPipelineState(tuberia("tapa", .normal))
                cod.setVertexBuffer(q.vertices, offset: 0, index: 0)
                cod.setFragmentBytes(&estilo, length: MemoryLayout<Estilo>.stride, index: 0)
                cod.setFragmentTexture(t, index: 0)
                cod.drawIndexedPrimitives(type: .triangle, indexCount: 6, indexType: .uint16,
                                          indexBuffer: q.indices, indexBufferOffset: 0)
                continue
            }
            guard let m = mallaDe(c, llave) else { continue }
            let forma: Int32 = switch c.superficie.forma {
            case .cuadro, .linea, .mascara: 0
            case .circulo: 1
            case .triangulo: 2
            }
            let r = c.recorte ?? .completo
            var estilo = Estilo(forma: forma, difuminado: Float(c.difuminado), opacidad: Float(c.opacidad), tiempo: tiempo,
                                recorte: SIMD4<Float>(Float(r.x), Float(r.y), Float(r.ancho), Float(r.alto)),
                                matiz: Float(c.giroDeTono(senales)),
                                tinte: SIMD4<Float>(c.colorDeTinte.count >= 3 ? c.colorDeTinte.prefix(3).map(Float.init) + [Float(c.tenido)] : [0, 0, 0, 0]))
            cod.setVertexBuffer(m.vertices, offset: 0, index: 0)
            // Esquinas redondeadas: la forma redondeada, dibujada en una textura del lienzo, recorta el contenido.
            // La figura del AI mapping recorta igual.
            if c.superficie.redondeoEfectivo > 0 || c.superficie.figura != nil,
               let t = tapaDe(c, llave, lienzo: mapeo.lienzo) {
                cod.setFragmentTexture(t, index: 1)
                estilo.recortar = 1
                estilo.lienzo = SIMD2<Float>(Float(mapeo.lienzo.x), Float(mapeo.lienzo.y))
            }
            if let z = c.zonaUnida.flatMap({ zonas[$0] }) {
                let n = z.max - z.min
                estilo.poner(plano: [1 / n.x, 0, -z.min.x / n.x, 0, 1 / n.y, -z.min.y / n.y, 0, 0, 1])
            }
            // Cómo entra un contenido de esa proporción: plano sobre la pared o acomodado en la superficie.
            func acomodar(_ a: Acomodo, _ proporcion: Double) {
                if let caja = cajas[c.id] {
                    estilo.poner(plano: caja.matriz(a, contenido: proporcion))
                } else if a != Acomodo() {
                    let n = c.superficie.tamanoNatural
                    let m = matrizDeAcomodo(a, forma: n.y > 0 ? n.x / n.y : 1, contenido: proporcion).map(Float.init)
                    estilo.acomodoS = SIMD4<Float>(m[0], m[1], m[2], 0)
                    estilo.acomodoT = SIMD4<Float>(m[3], m[4], m[5], 0)
                }
            }
            var fragmento = "alineacion"
            switch c.contenido {
            case .nada, .alineacion:
                break
            case .blanco:
                fragmento = "blanco"
            case .generador(let g):
                fragmento = "generador"
                estilo.generador = Int32(Generador.allCases.firstIndex(of: g) ?? 0)
                // Un generador no tiene proporciones: cuenta como un cuadrado, para que sus anillos salgan redondos.
                acomodar(c.acomodo ?? Acomodo(), 1)
            case .imagen, .video, .shader, .pintura:
                if let t = texturas[c.id] {
                    fragmento = "conTextura"
                    cod.setFragmentTexture(t.textura, index: 0)
                    // Las vinculadas comparten un solo dibujo, con las proporciones de la más grande: en las demás
                    // llena la superficie en vez de estirarse, para que un círculo siga siendo un círculo.
                    let suyo = c.acomodo ?? Acomodo()
                    let a = suyo == Acomodo() && c.vinculo != nil && t.deAbajo ? Acomodo(ajuste: .llenar) : suyo
                    acomodar(a, Double(t.textura.width) / Double(max(t.textura.height, 1)))
                    // Lo que dibujó un shader tiene la fila de abajo primero: se lee de abajo hacia arriba.
                    if t.deAbajo { estilo.recorte = SIMD4<Float>(Float(r.x), Float(1 - r.y), Float(r.ancho), Float(-r.alto)) }
                }
            }
            // Vacía, sin archivo o sin su cuadro todavía (el video abriendo, el shader compilando): no se dibuja
            // nada, para que en pleno show no se asome la rejilla. La rejilla solo sale cuando se pide.
            if fragmento == "alineacion", c.contenido != .alineacion { continue }
            if c.mezcla.esMascara {
                estilo.mascara = (c.mezcla == .mascara ? 1 : 2) + (c.invertida ? 2 : 0)
            }
            cod.setRenderPipelineState(tuberia(fragmento, c.mezcla))
            cod.setFragmentBytes(&estilo, length: MemoryLayout<Estilo>.stride, index: 0)
            cod.drawIndexedPrimitives(type: .triangle, indexCount: m.cuenta, indexType: .uint16,
                                      indexBuffer: m.indices, indexBufferOffset: 0)
        }
        cod.endEncoding()
    }

    /// Las dos texturas de una transición, del tamaño de la salida. Se rehacen solo si cambia el tamaño.
    private func intermediasDe(_ w: Int, _ h: Int) -> [MTLTexture]? {
        let k = "\(w)x\(h)"
        if let par = intermedias[k] { return par }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Motor.formato, width: w, height: h, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .private
        let par = (0..<2).compactMap { _ in gpu.makeTexture(descriptor: d) }
        guard par.count == 2 else { return nil }
        // A lo más dos tamaños guardados: el del proyector y el del iPad.
        if intermedias.count >= 2 { intermedias = [:] }
        intermedias[k] = par
        return par
    }

    /// La textura de cada superficie con imagen, video o shader, con sus efectos encima si tiene. Los shaders y
    /// los efectos se dibujan aquí, antes de empezar a dibujar las superficies.
    private func texturasDe(_ escena: EscenaADibujar, zonas: [String: (min: Punto, max: Punto)], cajas: [Int: CajaPlana],
                            revision: Int, hora: CFTimeInterval) -> [Int: (textura: any MTLTexture, deAbajo: Bool)] {
        var r: [Int: (textura: any MTLTexture, deAbajo: Bool)] = [:]
        let vigilante = Vigilante.compartido
        // Las vinculadas, y con One Picture las del grupo con el mismo shader, se dibujan una sola vez con los
        // valores y los efectos de la primera: así van al mismo tiempo y cuestan como una. Con One Picture, del
        // tamaño de la zona que cubren juntas (cada una muestra su parte); si no, del de la más grande.
        var compartidas: [String: (textura: any MTLTexture, deAbajo: Bool)] = [:]
        var mayores: [Int: Punto] = [:]
        for c in escena.mapeo.capas where !c.oculta && c.superficie.forma != .mascara {
            guard let v = c.vinculo else { continue }
            let n = cajas[c.id]?.tamano ?? c.superficie.tamanoNatural
            if let m = mayores[v], m.x * m.y >= n.x * n.y { continue }
            mayores[v] = n
        }
        for c in escena.mapeo.capas where !c.oculta && c.superficie.forma != .mascara {
            // Durante un fundido, las copias de antes (id negativo) comparten entre ellas y no con las nuevas.
            let llave = c.dibujoCompartido.map { c.id < 0 ? "-\($0)" : $0 }
            if let llave, let t = compartidas[llave] {
                r[c.id] = t
                continue
            }
            // Del tamaño completo de la superficie; si la GPU no alcanza o la superficie tiene Heat Saver, más chico
            // y MetalFX lo agranda. Con Heat Saver, además, se dibuja a menos cuadros por segundo.
            let natural = (c.vinculo == nil || c.unida ? cajas[c.id]?.tamano : nil) ?? c.zonaUnida.flatMap { llave == nil ? nil : zonas[$0] }.map { $0.max - $0.min }
                ?? c.vinculo.flatMap { mayores[$0] } ?? c.superficie.tamanoNatural
            let completo = Self.tamanoDeShader(natural, escala: vigilante.escalaTermica)
            let tamano = Self.tamanoDeShader(natural, escala: vigilante.escalaTermica * vigilante.escalaPorCarga
                                                          * (c.ahorro?.escala ?? 1))
            // Un poco menos que el intervalo exacto, para no saltarse un cuadro de más por lo que varía la hora.
            let intervalo = c.ahorro.map { 1 / Double($0.cuadros) - 0.004 } ?? 0
            var t: (textura: any MTLTexture, deAbajo: Bool)?
            switch c.contenido {
            case .imagen(let nombre):
                t = medios.textura(imagen: nombre, revision: revision).map { ($0, false) }
            case .video(let nombre):
                t = medios.textura(video: nombre, llave: Medios.llave(escena: escena.id, video: nombre), ajustes: c.video ?? AjustesDeVideo(),
                                   rapidez: rapidezDeVideoLook(c, escena: escena.id, revision: revision, hora: hora),
                                   revision: revision, hora: hora).map { ($0, false) }
            case .shader(let ruta):
                let clave = MotorISF.clave(c, escena: escena.id, efecto: false, ruta: ruta)
                t = medido(ruta, clave: clave, intervalo: intervalo, hora: hora, tamano: tamano) {
                    isf.textura(ruta, clave: clave, parametros: c.parametros, enlaces: c.enlacesDeAudio, respuestas: c.respuestas, entrada: nil, tamano: tamano,
                                intervalo: intervalo, revision: revision, hora: hora, comandos: $0)
                }.map { ($0, true) }
            case .pintura(let nombre):
                // Lo que se está pintando, al momento; se pinta en segundo plano y llega con un cuadro de atraso.
                let pinturas = Pinturas.compartido
                t = pinturas.textura(nombre, gpu: gpu, hora: hora, senales: pinturas.oye(nombre) ? isf.senalesDeAudio() : [:])
                    .map { ($0, false) }
            case .nada, .alineacion, .blanco, .generador:
                break
            }
            // Los efectos en orden: cada uno recibe lo que dejó el anterior.
            if var base = t {
                for e in c.efectos {
                    let clave = MotorISF.claveDeEfecto(c, escena: escena.id, e)
                    let a = c.ajustes(de: e)
                    let entrada = base
                    // Mientras un efecto compila, se salta.
                    if let f = medido(e.ruta, clave: clave, intervalo: intervalo, hora: hora, tamano: tamano, {
                        isf.textura(e.ruta, clave: clave, parametros: a.parametros, enlaces: a.enlaces, respuestas: a.respuestas,
                                    entrada: (entrada.textura, !entrada.deAbajo), tamano: tamano,
                                    intervalo: intervalo, revision: revision, hora: hora, comandos: $0)
                    }) {
                        base = (f, true)
                    }
                }
                t = base
            }
            // Los shaders de cámara dejan transparente lo que no es la persona, y no se puede confiar en que MetalFX
            // conserve el alfa al agrandar: esos se dejan chicos y la superficie los suaviza al dibujarlos.
            var conTransparencia = false
            if case .shader(let ruta) = c.contenido, case .success(let i) = isf.encabezado(ruta, revision: revision) {
                conTransparencia = i.usaCamara
            }
            if let u = t, u.deAbajo, tamano != completo, !conTransparencia,
               let grande = reescalador.agrandar(u.textura, a: completo.0, completo.1, llave: "\(escena.id) \(c.id)",
                                                 hora: hora, comandos: paqueteDeReescalar) {
                t = (grande, true)
            }
            r[c.id] = t
            if let llave, let t { compartidas[llave] = t }
        }
        return r
    }

    /// Un shader o un efecto en su propio paquete de trabajo, que se manda en seguida (antes que el de las
    /// superficies, que lo usa): así se mide lo que cuesta él solo, para el Vigilante y para avisar si es pesado.
    /// Si el último cuadro del shader todavía sirve, se reusa sin hacer paquete.
    private func medido(_ ruta: String, clave: String, intervalo: Double, hora: CFTimeInterval, tamano: (Int, Int),
                        _ dibujar: (any MTLCommandBuffer) -> (any MTLTexture)?) -> (any MTLTexture)? {
        if let t = isf.vigente(clave, intervalo: intervalo, hora: hora) { return t }
        guard let propio = cola.makeCommandBuffer() else { return nil }
        propio.label = ruta
        // Sin nada que dibujar (compila todavía, o no compila), el paquete no se manda.
        guard let t = dibujar(propio) else { return nil }
        let pixeles = tamano.0 * tamano.1
        propio.addCompletedHandler { hecho in
            let (a, b) = (hecho.gpuStartTime, hecho.gpuEndTime)
            guard b > a else { return }
            Task { @MainActor in
                Vigilante.compartido.medirShaders(de: a, a: b)
                Vigilante.compartido.medirShader(ruta, segundos: b - a, pixeles: pixeles)
            }
        }
        propio.commit()
        return t
    }

    private func paqueteDeReescalar() -> (any MTLCommandBuffer)? {
        if deReescalar == nil {
            deReescalar = cola.makeCommandBuffer()
            deReescalar?.label = "MetalFX"
        }
        return deReescalar
    }

    /// Speed y Scratch del efecto Video Look de la superficie, con la música y la respuesta que les toque: por
    /// cuánto se multiplica la velocidad del video (negativo, hacia atrás; Scratch en ½, quieto). Sin Video Look, 1.
    private func rapidezDeVideoLook(_ c: CapaDeMapeo, escena: Int, revision: Int, hora: CFTimeInterval) -> Double {
        guard let e = c.efectos.first(where: { ($0.ruta as NSString).lastPathComponent == Proyecto.archivoDeVideoLook }),
              case .success(let s) = isf.encabezado(e.ruta, revision: revision) else { return 1 }
        let a = c.ajustes(de: e)
        var v = valoresPorDefecto(s.entradas).merging(a.parametros) { _, nuevo in nuevo }
        if s.entradas.contains(where: { senal(de: $0, enlaces: a.enlaces) != nil }) {
            aplicarAudio(&v, entradas: s.entradas, enlaces: a.enlaces, senales: isf.senalesDeAudio(), respuestas: a.respuestas)
        }
        // Como los sliders del shader: con respuesta, va hacia su valor a su paso (el disco frena y regresa).
        for n in ["velocidad", "scratch"] {
            guard let r = a.respuestas[n], let x = v[n]?.first else { continue }
            let k = "\(escena) \(c.id) \(n)"
            let y = lookSuave[k].map { seguir($0.valor, hacia: x, dt: max(0, hora - $0.hora), r) } ?? x
            lookSuave[k] = (y, hora)
            v[n] = [y]
        }
        return (v["velocidad"]?.first ?? 1) * (1 - 2 * (v["scratch"]?.first ?? 0))
    }

    private var lookSuave: [String: (valor: Double, hora: CFTimeInterval)] = [:]

    /// Un shader se dibuja del tamaño de la superficie misma (a lo más 1920 por lado; girada mide lo mismo, así
    /// no se estira), redondeado a múltiplos de 32 para no rehacer sus texturas con cada empujón de una esquina.
    /// Con calor o con la GPU al tope, `escala` lo hace más chico.
    private static func tamanoDeShader(_ n: Punto, escala: Double) -> (Int, Int) {
        let (w, h) = (n.x, n.y)
        let f = min(1, 1920 / max(w, h, 1)) * escala
        func lado(_ x: Double) -> Int { min(max(Int((x * f / 32).rounded(.up)) * 32, 32), 1920) }
        return (lado(w), lado(h))
    }

    /// Con poca memoria: suelta las imágenes y los videos que ninguna superficie usa, y lo que sobra de los shaders.
    func liberar(dejando mapeos: [Mapeo]) {
        var nombres = Set<String>()
        for c in mapeos.flatMap(\.capas) {
            switch c.contenido {
            case .imagen(let n): nombres.insert(n)
            case .video(let n):
                nombres.insert(n)
                nombres.formUnion(c.video?.lista ?? [])
            default: break
            }
        }
        medios.liberar(dejando: nombres)
        isf.liberar()
    }

    /// Todas se crean al arrancar (si una falla no hay motor), así que aquí siempre existe.
    private func tuberia(_ fragmento: String, _ mezcla: Mezcla) -> MTLRenderPipelineState {
        tuberias[fragmento]![mezcla]!
    }

    /// Dos triángulos que cubren todo el lienzo, para poner encima la textura de una máscara.
    private func cuadroDe(_ lienzo: Punto) -> (vertices: MTLBuffer, indices: MTLBuffer)? {
        if let q = todoElLienzo, q.lienzo == lienzo { return (q.vertices, q.indices) }
        let pts = [Punto(0, 0), Punto(lienzo.x, 0), lienzo, Punto(0, lienzo.y)]
        let (v, i) = mallaDeDibujo(Superficie(forma: .cuadro, pts: pts), divisiones: 1)
        guard let bv = gpu.makeBuffer(bytes: v, length: v.count * MemoryLayout<VerticeDeDibujo>.stride, options: []),
              let bi = gpu.makeBuffer(bytes: i, length: i.count * MemoryLayout<UInt16>.stride, options: [])
        else { return nil }
        todoElLienzo = (lienzo, bv, bi)
        return (bv, bi)
    }

    /// La forma de la máscara en una textura del tamaño del lienzo (a lo más 1920 de ancho, para que dibujarla
    /// al arrastrar no tarde): blanco adentro, negro afuera, y la orilla difuminada. Se rehace solo si cambia.
    /// También la de un cuadro o un triángulo con esquinas redondeadas, sin difuminar (su borde lo hace el shader).
    private func tapaDe(_ c: CapaDeMapeo, _ llave: Llave, lienzo: Punto) -> MTLTexture? {
        let difuminado = c.superficie.forma == .mascara ? c.difuminado : 0
        if let t = tapas[llave], t.superficie == c.superficie, t.difuminado == difuminado, t.lienzo == lienzo {
            return t.textura
        }
        // Con figura (la de un objeto que encontró el AI mapping), esa figura; si no, el borde redondeado.
        let figura = c.superficie.forma == .mascara ? nil : c.superficie.figuraEnLienzo
        let tramos = c.superficie.bordeRedondeado
        let f = min(1, 1920 / lienzo.x)
        let (w, h) = (max(Int(lienzo.x * f), 1), max(Int(lienzo.y * f), 1))
        guard let primero = tramos.first,
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { return nil }
        func cg(_ p: Punto) -> CGPoint { CGPoint(x: p.x, y: p.y) }
        let camino = CGMutablePath()
        if let figura {
            camino.addLines(between: figura.map(cg))
        } else {
            camino.move(to: cg(primero.a))
            for t in tramos { camino.addCurve(to: cg(t.b), control1: cg(t.c1), control2: cg(t.c2)) }
        }
        camino.closeSubpath()
        // La memoria empieza por la fila de arriba: se voltea para dibujar con y hacia abajo, como el lienzo.
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: f, y: -f)
        ctx.setFillColor(gray: 1, alpha: 1)
        let borroso = difuminado * lienzo.y * f
        if borroso >= 0.5 {
            // Para difuminar, la forma se rellena fuera del lienzo y solo cae su sombra borrosa, centrada en la orilla.
            let lejos = lienzo.x * 2
            ctx.setShadow(offset: CGSize(width: -lejos * f, height: 0), blur: borroso, color: CGColor(gray: 1, alpha: 1))
            ctx.translateBy(x: lejos, y: 0)
        }
        ctx.addPath(camino)
        ctx.fillPath()
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: w, height: h, mipmapped: false)
        d.usage = .shaderRead
        guard let datos = ctx.data, let textura = gpu.makeTexture(descriptor: d) else { return nil }
        textura.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: datos, bytesPerRow: ctx.bytesPerRow)
        tapas[llave] = (c.superficie, difuminado, lienzo, textura)
        return textura
    }

    /// La malla se sube a la GPU solo cuando cambia la superficie. Un búfer nuevo en cada cambio,
    /// para no escribir encima del que la GPU puede estar leyendo.
    private func mallaDe(_ c: CapaDeMapeo, _ llave: Llave) -> (vertices: MTLBuffer, indices: MTLBuffer, cuenta: Int)? {
        let s = c.superficie
        if let m = mallas[llave], m.superficie == s { return (m.vertices, m.indices, m.cuenta) }
        // Con perspectiva válida, sin malla de ajuste y sin lados curvos, una celda es exacta (ver Dibujo.swift).
        let exacta = s.malla == nil && !s.tieneCurvas && s.pts.count == 4 && Homografia(s.pts) != nil
        let (v, i) = mallaDeDibujo(s, divisiones: exacta ? 1 : 32)
        guard !i.isEmpty,
              let bv = gpu.makeBuffer(bytes: v, length: v.count * MemoryLayout<VerticeDeDibujo>.stride, options: []),
              let bi = gpu.makeBuffer(bytes: i, length: i.count * MemoryLayout<UInt16>.stride, options: [])
        else {
            mallas[llave] = nil
            return nil
        }
        mallas[llave] = (s, bv, bi, i.count)
        return (bv, bi, i.count)
    }
}

/// Imágenes y videos convertidos en texturas de Metal. Cada imagen se abre una vez aunque la usen varias
/// superficies. Cada video lleva su reproductor por escena: las superficies de una escena que empiezan con el
/// mismo video comparten el suyo (así un video repartido entre superficies con recortes sigue en sincronía), y
/// ese reproductor recorre su playlist, a su velocidad, y obedece siguiente, anterior, adelantar y pausa.
final class Medios {
    private final class Video {
        let clave: String
        /// El archivo que suena ahora (cambia con la playlist).
        let archivo: String
        let reproductor: AVPlayer
        let salida: AVPlayerItemVideoOutput
        var alTerminar: (any NSObjectProtocol)?
        var cuadro: MTLTexture?
        /// Las texturas del video se guardan unos cuadros: la GPU puede seguir leyendo la anterior.
        var enUso: [CVMetalTexture] = []
        /// Lo que pidió la superficie en el último cuadro: con eso se decide qué sigue al terminar.
        var ajustes = AjustesDeVideo()
        var dela = ""
        /// Pausado a mano (no por no verse).
        var enPausa = false
        /// Se acabó con "Stop at End": se queda en el último cuadro.
        var detenido = false
        /// Recién abierto: si va hacia atrás, empieza desde el final en vez de acabarse de inmediato.
        var desdeElFinal = true
        /// Cuándo se acabó la última vez, para no contar dos veces el mismo final.
        var termino: CFTimeInterval = 0
        /// Para mover la posición con una perilla sin amontonar búsquedas: la que falta y si hay una en camino.
        var buscando = false
        var pendiente: Double?

        init(clave: String, archivo: String, reproductor: AVPlayer, salida: AVPlayerItemVideoOutput) {
            (self.clave, self.archivo, self.reproductor, self.salida) = (clave, archivo, reproductor, salida)
        }
    }

    private let gpu: MTLDevice
    private var cache: CVMetalTextureCache?
    /// Cada imagen con la revisión del proyecto en que se revisó y la huella de su archivo.
    private var imagenes: [String: (revision: Int, huella: Int, textura: MTLTexture?)] = [:]
    private var abriendo: Set<String> = []
    private var huellas: [String: (revision: Int, huella: Int)] = [:]
    /// Después de un aviso de poca memoria, las imágenes de otras escenas ya no se abren por adelantado.
    private var conPrecarga = true
    /// Por llave (escena y primer video), no por archivo.
    private var videos: [String: Video] = [:]
    /// Cuándo pidió un cuadro cada video, para pausar los que ninguna salida dibuja.
    private var pedidos: [String: CFTimeInterval] = [:]
    private var revisionDeVideos = 0

    init(gpu: MTLDevice) {
        self.gpu = gpu
        CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, gpu, nil, &cache)
    }

    /// El reproductor de una superficie: el de su escena y el video con el que empieza.
    static func llave(escena: Int, video: String) -> String { "\(escena) \(video)" }

    /// La huella del archivo, que cambia solo si cambia ese archivo: se revisa una vez por revisión del proyecto.
    private func huella(_ nombre: String, _ revision: Int) -> Int {
        if let h = huellas[nombre], h.revision == revision { return h.huella }
        let h = Proyecto.huellaDeArchivo(Proyecto.carpetaDeMedios.appending(path: nombre))
        huellas[nombre] = (revision, h)
        return h
    }

    /// Se abre en segundo plano, para no trabar el proyector; mientras, `nil` o la versión anterior del archivo.
    func textura(imagen nombre: String, revision: Int) -> MTLTexture? {
        let hay = imagenes[nombre]
        if let hay, hay.revision == revision { return hay.textura }
        let h = huella(nombre, revision)
        if let hay, hay.huella == h {
            imagenes[nombre]?.revision = revision
            return hay.textura
        }
        if abriendo.insert(nombre).inserted {
            let url = Proyecto.carpetaDeMedios.appending(path: nombre)
            let gpu = Enviable(valor: gpu)
            Task { [self] in
                let t = await Task.detached(priority: .userInitiated) { Self.abrir(url, gpu: gpu) }.value
                abriendo.remove(nombre)
                imagenes[nombre] = (revision, h, t.valor)
            }
        }
        return hay?.textura
    }

    /// Las imágenes de las demás escenas, abiertas desde antes: al ponerlas al aire salen en ese cuadro.
    func precargar(_ nombres: Set<String>, revision: Int) {
        guard conPrecarga else { return }
        var bytes = imagenes.values.reduce(0) { $0 + ($1.textura?.allocatedSize ?? 0) }
        for n in nombres where imagenes[n] == nil && !abriendo.contains(n) {
            guard bytes < 500 << 20 else { return }
            _ = textura(imagen: n, revision: revision)
            bytes += 16 << 20
        }
    }

    /// Una foto del teléfono trae 12 megapixeles o más: el proyector no los enseña. Se abre a lo más de 2560 por
    /// lado. Con transparencia se abre tal cual, porque achicarla cambiaría cómo viene el alfa.
    private nonisolated static func abrir(_ url: URL, gpu: Enviable<any MTLDevice>) -> Enviable<(any MTLTexture)?> {
        let cargador = MTKTextureLoader(device: gpu.valor)
        let opciones: [MTKTextureLoader.Option: Any] = [.SRGB: false, .origin: MTKTextureLoader.Origin.topLeft]
        if let f = CGImageSourceCreateWithURL(url as CFURL, nil),
           let p = CGImageSourceCopyPropertiesAtIndex(f, 0, nil) as? [CFString: Any],
           let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int,
           max(w, h) > 2560, p[kCGImagePropertyHasAlpha] as? Bool != true,
           let chica = CGImageSourceCreateThumbnailAtIndex(f, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                  kCGImageSourceThumbnailMaxPixelSize: 2560] as CFDictionary),
           let t = try? cargador.newTexture(cgImage: chica, options: opciones) {
            return Enviable(valor: t)
        }
        do {
            return Enviable(valor: try cargador.newTexture(URL: url, options: opciones))
        } catch {
            registro.error("no se pudo abrir \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return Enviable(valor: nil)
        }
    }

    /// El cuadro del video de una superficie. `nombre` es el video con el que empieza; lo que suena puede ser
    /// otro de su playlist.
    /// `rapidez` multiplica la velocidad de los ajustes (la de Video Look); negativa, va hacia atrás.
    func textura(video nombre: String, llave: String, ajustes: AjustesDeVideo, rapidez extra: Double = 1, revision: Int,
                 hora: CFTimeInterval) -> MTLTexture? {
        revisionDeVideos = revision
        if let v = videos[llave], v.clave != "\(v.archivo)#\(huella(v.archivo, revision))" {
            abrirVideo(v.archivo, llave: llave, revision: revision)
        } else if videos[llave] == nil {
            abrirVideo(nombre, llave: llave, revision: revision)
        }
        guard let v = videos[llave] else { return nil }
        v.ajustes = ajustes
        v.dela = nombre
        pedidos[llave] = hora
        var r = min(max(ajustes.velocidad, AjustesDeVideo.velocidades.lowerBound), AjustesDeVideo.velocidades.upperBound) * extra
        // De a décimas: con la música cambia en cada cuadro, y cambiarle la velocidad al reproductor cuesta.
        r = (r * 10).rounded() / 10
        // Un video que no se puede tocar hacia atrás se queda quieto en vez de ir hacia adelante.
        if r < 0, v.reproductor.currentItem?.canPlayReverse != true { r = 0 }
        let rapidez = Float(r)
        if v.enPausa || v.detenido {
            if v.reproductor.rate != 0 { v.reproductor.pause() }
        } else if v.reproductor.rate != rapidez {
            if rapidez > 0 { v.reproductor.defaultRate = rapidez }
            v.reproductor.rate = rapidez
        }
        // Hacia atrás: al llegar al principio es como acabarse (se repite desde el final, o sigue la playlist).
        if rapidez > 0 {
            v.desdeElFinal = false
        } else if rapidez < 0, !v.enPausa, !v.detenido, !v.buscando, v.reproductor.currentTime().seconds < 0.05 {
            if v.desdeElFinal { alFinal(v) } else { termino(llave) }
        }
        let t = v.salida.itemTime(forHostTime: hora)
        if v.salida.hasNewPixelBuffer(forItemTime: t),
           let pb = v.salida.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: nil),
           let cache {
            var cv: CVMetalTexture?
            CVMetalTextureCacheCreateTextureFromImage(kCFAllocatorDefault, cache, pb, nil, Motor.formato,
                                                      CVPixelBufferGetWidth(pb), CVPixelBufferGetHeight(pb), 0, &cv)
            if let cv, let tex = CVMetalTextureGetTexture(cv) {
                v.enUso.append(cv)
                if v.enUso.count > 3 { v.enUso.removeFirst() }
                v.cuadro = tex
            }
        }
        return v.cuadro
    }

    // MARK: Mandar sobre el video

    /// Lo que suena en una superficie, para la interfaz: qué archivo, en qué segundo, cuánto dura y si está en pausa.
    func estado(_ llave: String) -> (archivo: String, segundo: Double, duracion: Double, enPausa: Bool)? {
        guard let v = videos[llave] else { return nil }
        let d = v.reproductor.currentItem?.duration.seconds ?? 0
        return (v.archivo, v.reproductor.currentTime().seconds, d.isFinite ? d : 0, v.enPausa)
    }

    func ordenar(_ o: OrdenDeVideo, _ llave: String) {
        guard let v = videos[llave] else { return }
        let ahora = v.reproductor.currentTime().seconds
        switch o {
        case .siguiente:
            cambiar(v, a: v.ajustes.vecino(de: v.archivo, paso: 1, dela: v.dela), llave: llave)
        case .anterior:
            // Como en cualquier reproductor: ya avanzado, primero vuelve al principio.
            if ahora > 3 {
                reiniciar(v)
            } else {
                cambiar(v, a: v.ajustes.vecino(de: v.archivo, paso: -1, dela: v.dela), llave: llave)
            }
        case .reiniciar:
            reiniciar(v)
        case .adelantar, .atrasar:
            let d = v.reproductor.currentItem?.duration.seconds ?? 0
            let t = ahora + (o == .adelantar ? 10 : -10)
            v.detenido = false
            v.reproductor.seek(to: CMTime(seconds: d.isFinite && d > 0 ? min(max(t, 0), d - 0.1) : max(t, 0), preferredTimescale: 600))
        case .pausa:
            v.enPausa.toggle()
            v.detenido = false
        }
    }

    /// Salta a un video de la playlist.
    func irA(_ archivo: String, _ llave: String) {
        guard let v = videos[llave] else { return }
        cambiar(v, a: archivo, llave: llave)
    }

    /// La posición con una perilla o un deslizador: 0 el principio, 1 el final. Mientras una búsqueda va en
    /// camino, solo se guarda la última que se pidió.
    func buscar(_ fraccion: Double, _ llave: String) {
        guard let v = videos[llave] else { return }
        v.pendiente = min(max(fraccion, 0), 1)
        v.detenido = false
        seguirBuscando(v)
    }

    private func seguirBuscando(_ v: Video) {
        guard !v.buscando, let f = v.pendiente, let d = v.reproductor.currentItem?.duration.seconds, d.isFinite, d > 0 else { return }
        v.pendiente = nil
        v.buscando = true
        let margen = CMTime(seconds: 0.1, preferredTimescale: 600)
        v.reproductor.seek(to: CMTime(seconds: f * (d - 0.05), preferredTimescale: 600), toleranceBefore: margen, toleranceAfter: margen) { [weak self, weak v] _ in
            Task { @MainActor in
                guard let v else { return }
                v.buscando = false
                self?.seguirBuscando(v)
            }
        }
    }

    private func reiniciar(_ v: Video) {
        v.detenido = false
        v.reproductor.seek(to: .zero)
    }

    private func cambiar(_ v: Video, a archivo: String, llave: String) {
        guard archivo != v.archivo else {
            reiniciar(v)
            return
        }
        let (ajustes, dela, enPausa) = (v.ajustes, v.dela, v.enPausa)
        abrirVideo(archivo, llave: llave, revision: revisionDeVideos)
        if let n = videos[llave] {
            (n.ajustes, n.dela, n.enPausa) = (ajustes, dela, enPausa)
            Bitacora.compartido.anotar("Video: \(archivo).")
        }
    }

    /// Con poca memoria: se sueltan las imágenes y los videos que no están en `nombres`.
    func liberar(dejando nombres: Set<String>) {
        conPrecarga = false
        imagenes = imagenes.filter { nombres.contains($0.key) }
        for (n, v) in videos where !nombres.contains(v.archivo) {
            v.reproductor.pause()
            if let o = v.alTerminar { NotificationCenter.default.removeObserver(o) }
            videos[n] = nil
        }
        if let cache { CVMetalTextureCacheFlush(cache, 0) }
    }

    /// Los videos que ninguna salida pidió en medio segundo se pausan, para no gastar batería decodificándolos.
    /// Por tiempo: el proyector y la vista previa pueden estar dibujando escenas distintas.
    func pausarVideos(hora: CFTimeInterval) {
        for (nombre, v) in videos where (pedidos[nombre] ?? 0) < hora - 0.5 && v.reproductor.rate != 0 {
            v.reproductor.pause()
        }
    }

    private func abrirVideo(_ nombre: String, llave: String, revision: Int) {
        if let viejo = videos[llave] {
            viejo.reproductor.pause()
            if let o = viejo.alTerminar { NotificationCenter.default.removeObserver(o) }
        }
        let item = AVPlayerItem(url: Proyecto.carpetaDeMedios.appending(path: nombre))
        let salida = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ])
        item.add(salida)
        let reproductor = AVPlayer(playerItem: item)
        // Sin sonido por ahora: el audio del show llega en la Fase 5.
        reproductor.isMuted = true
        reproductor.actionAtItemEnd = .none
        let v = Video(clave: "\(nombre)#\(huella(nombre, revision))", archivo: nombre, reproductor: reproductor, salida: salida)
        v.alTerminar = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.termino(llave) }
        }
        // Mientras llega su primer cuadro se queda el último del anterior: entre dos de la playlist no se ve negro.
        if let viejo = videos[llave], huella(nombre, revision) != 0 { (v.cuadro, v.enUso) = (viejo.cuadro, viejo.enUso) }
        videos[llave] = v
        reproductor.play()
    }

    /// Se acabó el video de `llave`: se repite, pasa a otro de la playlist o se queda quieto.
    private func termino(_ llave: String) {
        guard let v = videos[llave] else { return }
        let ahora = CACurrentMediaTime()
        guard ahora - v.termino > 0.5 else { return }
        v.termino = ahora
        if v.ajustes.alTerminar == .detener {
            v.detenido = true
            v.reproductor.pause()
        } else if let otro = v.ajustes.alAcabar(v.archivo, dela: v.dela, azar: Double.random(in: 0..<1)), otro != v.archivo {
            cambiar(v, a: otro, llave: llave)
        } else if v.reproductor.rate < 0 {
            alFinal(v)
        } else {
            v.reproductor.seek(to: .zero)
        }
    }

    /// Al último cuadro, para ir hacia atrás desde ahí. Sin la duración todavía, se intenta en el siguiente cuadro.
    private func alFinal(_ v: Video) {
        guard let d = v.reproductor.currentItem?.duration.seconds, d.isFinite, d > 0.1 else { return }
        v.desdeElFinal = false
        v.reproductor.seek(to: CMTime(seconds: d - 0.05, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }
}
