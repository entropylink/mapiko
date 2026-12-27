// El mapeo completo: varias superficies en orden, con su contenido, y las reglas del editor
// (qué toca un dedo, cómo se arrastra una esquina soldada, deshacer). Es el port de prototipo/app.js,
// sin nada de interfaz, para probarlo en Windows.

/// Lo que lleva una superficie. Los archivos se nombran por su nombre dentro de la carpeta de medios.
public enum Contenido: Equatable, Hashable, Sendable, Codable {
    /// Nada: la superficie no dibuja (se ve lo de abajo). Así salen las nuevas, para agregarlas en pleno show.
    case nada
    case alineacion
    case blanco
    case imagen(String)
    case video(String)
    /// Contenido que se dibuja solo, sin importar nada.
    case generador(Generador)
    /// Un shader ISF o un Material de MadMapper: la ruta de su .fs dentro de la carpeta de medios.
    case shader(String)
    /// Una pintura de Live Paint: su nombre en la carpeta de pinturas.
    case pintura(String)
}

/// Los generadores incluidos. Cada uno es un shader que solo depende de la posición en la superficie y del tiempo.
public enum Generador: String, Equatable, Hashable, Sendable, Codable, CaseIterable {
    case ondas, franjas, arcoiris, ruido, anillos, respiracion
}

/// Heat Saver: el shader de una superficie (y sus efectos) se dibuja más chico y menos veces por segundo; MetalFX
/// lo agranda y la proyección sigue a su frecuencia. El trabajo es escala² · cuadros / 60: Light 1/8, Strong 1/27,
/// Max 1/64 del de siempre.
public enum Ahorro: String, Equatable, Hashable, Sendable, Codable, CaseIterable {
    case ligero, fuerte, maximo

    /// A qué fracción del tamaño (por lado) se dibuja.
    public var escala: Double {
        switch self {
        case .ligero: 1.0 / 2
        case .fuerte: 1.0 / 3
        case .maximo: 1.0 / 4
        }
    }

    /// Cuántas veces por segundo se dibuja, a lo más.
    public var cuadros: Int {
        switch self {
        case .ligero: 30
        case .fuerte: 20
        case .maximo: 15
        }
    }

    /// Qué fracción del trabajo de siempre (tamaño completo a 60 cuadros) queda.
    public var trabajo: Double { escala * escala * Double(cuadros) / 60 }
}

/// Cómo se junta una superficie con lo que tiene abajo.
public enum Mezcla: String, Equatable, Hashable, Sendable, Codable, CaseIterable {
    /// Tapa lo de abajo.
    case normal
    /// Suma la luz: lo negro no cambia nada y lo claro aclara.
    case suma
    /// Como la suma, pero sin quemar los claros.
    case pantalla
    /// Oscurece: lo blanco no cambia nada y lo negro tapa.
    case multiplicar
    /// Máscara: el contenido se vuelve gris y tapa lo de abajo donde es negro y lo deja pasar donde es blanco.
    /// Fuera de la superficie, o donde el contenido es transparente, no tapa nada. Con `invertida`, al revés.
    case mascara
    /// Máscara con el contenido como está: cada color deja pasar ese color de lo de abajo (lo rojo, solo lo rojo).
    case mascaraDeColor

    public var esMascara: Bool { self == .mascara || self == .mascaraDeColor }
}

public struct CapaDeMapeo: Identifiable, Equatable, Sendable, Codable {
    public var id: Int
    public var nombre: String
    public var superficie: Superficie
    public var contenido: Contenido
    public var oculta = false
    public var bloqueada = false
    /// Borde difuminado, en fracción del contenido (0 = borde duro, 0.25 = un cuarto hacia adentro).
    /// En una máscara, en fracción del alto del lienzo.
    public var difuminado = 0.0
    /// Las superficies del mismo grupo se mueven juntas cuando se arrastra una entera.
    public var grupo: String?
    /// Qué parte de la imagen o del video se usa; `nil` es todo. Sirve para repartir un video entre superficies.
    public var recorte: Recorte?
    /// One Picture: el contenido se ve como una sola imagen extendida sobre todas las superficies unidas de su
    /// grupo, en el lugar del lienzo donde cae cada una (como si se proyectara de frente sobre todas juntas).
    public var unida = false
    /// Las superficies con el mismo número muestran lo mismo, sincronizadas (ver `Mapeo.vincular`).
    public var vinculo: Int?
    /// Solo las máscaras: tapa lo de afuera en vez de lo de adentro. En una superficie con mezcla de máscara,
    /// tapa donde el contenido es blanco en vez de donde es negro.
    public var invertida = false
    /// De 0 (no se ve) a 1.
    public var opacidad = 1.0
    public var mezcla = Mezcla.normal
    /// Los valores de las entradas del shader (solo las que se cambiaron; las demás llevan su valor por defecto).
    public var parametros: [String: [Double]] = [:]
    /// Surface FX o filtros ISF encima del contenido, en orden: cada uno recibe lo que dejó el anterior.
    public var efectos: [EfectoDeCapa] = []
    /// Los valores de todos los efectos, cada uno con su clave (ver `EfectoDeCapa.clave`).
    public var parametrosDelEfecto: [String: [Double]] = [:]
    /// Qué señal del audio mueve cada entrada del shader (las que no están siguen su nombre: mat_kick…).
    public var enlacesDeAudio: [String: Senal] = [:]
    public var enlacesDeAudioDelEfecto: [String: Senal] = [:]
    /// Qué tan rápido sube y baja cada deslizador del shader (los que no están llegan de golpe).
    public var respuestas: [String: Respuesta] = [:]
    public var respuestasDelEfecto: [String: Respuesta] = [:]
    /// Cuánto se gira el tono de todo lo que muestra la superficie, en vueltas (0 no cambia nada).
    public var matiz = 0.0
    /// La señal del audio que gira el tono además de `matiz`, y cuántas vueltas con la señal a tope.
    public var colorConAudio: Senal?
    public var giroConAudio = 0.5
    /// Tiñe lo que muestra la superficie de `colorDeTinte` (0 nada, 1 todo), para que cambie de color aunque sea
    /// blanco y negro. El giro de tono va después, así que la música también mueve el tinte.
    public var tenido = 0.0
    public var colorDeTinte = [1.0, 0.2, 0.6]
    /// Cómo entra el contenido en la superficie; `nil` estirado, como siempre.
    public var acomodo: Acomodo?
    /// Playlist, qué pasa al acabar y velocidad del video; `nil` es en loop a velocidad normal.
    public var video: AjustesDeVideo?
    /// Cuánto se aligera el shader de la superficie y sus efectos, para que el iPad no se caliente; `nil` es nada.
    public var ahorro: Ahorro?

    public init(id: Int, nombre: String, superficie: Superficie, contenido: Contenido = .alineacion) {
        (self.id, self.nombre, self.superficie, self.contenido) = (id, nombre, superficie, contenido)
    }

    /// Los campos que se agregan con el tiempo pueden faltar en un proyecto guardado antes: toman su valor inicial.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        nombre = try c.decode(String.self, forKey: .nombre)
        superficie = try c.decode(Superficie.self, forKey: .superficie)
        contenido = try c.decode(Contenido.self, forKey: .contenido)
        oculta = try c.decodeIfPresent(Bool.self, forKey: .oculta) ?? false
        bloqueada = try c.decodeIfPresent(Bool.self, forKey: .bloqueada) ?? false
        difuminado = try c.decodeIfPresent(Double.self, forKey: .difuminado) ?? 0
        grupo = try c.decodeIfPresent(String.self, forKey: .grupo)
        recorte = try c.decodeIfPresent(Recorte.self, forKey: .recorte)
        unida = try c.decodeIfPresent(Bool.self, forKey: .unida) ?? false
        vinculo = try c.decodeIfPresent(Int.self, forKey: .vinculo)
        invertida = try c.decodeIfPresent(Bool.self, forKey: .invertida) ?? false
        opacidad = try c.decodeIfPresent(Double.self, forKey: .opacidad) ?? 1
        mezcla = try c.decodeIfPresent(Mezcla.self, forKey: .mezcla) ?? .normal
        parametros = try c.decodeIfPresent([String: [Double]].self, forKey: .parametros) ?? [:]
        efectos = try c.decodeIfPresent([EfectoDeCapa].self, forKey: .efectos)
            ?? EfectoDeCapa.delFormatoViejo(decoder)
        parametrosDelEfecto = try c.decodeIfPresent([String: [Double]].self, forKey: .parametrosDelEfecto) ?? [:]
        enlacesDeAudio = try c.decodeIfPresent([String: Senal].self, forKey: .enlacesDeAudio) ?? [:]
        enlacesDeAudioDelEfecto = try c.decodeIfPresent([String: Senal].self, forKey: .enlacesDeAudioDelEfecto) ?? [:]
        respuestas = try c.decodeIfPresent([String: Respuesta].self, forKey: .respuestas) ?? [:]
        respuestasDelEfecto = try c.decodeIfPresent([String: Respuesta].self, forKey: .respuestasDelEfecto) ?? [:]
        matiz = try c.decodeIfPresent(Double.self, forKey: .matiz) ?? 0
        colorConAudio = try c.decodeIfPresent(Senal.self, forKey: .colorConAudio)
        giroConAudio = try c.decodeIfPresent(Double.self, forKey: .giroConAudio) ?? 0.5
        tenido = try c.decodeIfPresent(Double.self, forKey: .tenido) ?? 0
        colorDeTinte = try c.decodeIfPresent([Double].self, forKey: .colorDeTinte) ?? [1, 0.2, 0.6]
        acomodo = try c.decodeIfPresent(Acomodo.self, forKey: .acomodo)
        video = try c.decodeIfPresent(AjustesDeVideo.self, forKey: .video)
        ahorro = try c.decodeIfPresent(Ahorro.self, forKey: .ahorro)
    }
}

/// Un efecto encima del contenido de una superficie. Sus valores, sonidos y respuestas van en los diccionarios
/// "DelEfecto" de la superficie con la clave `clave(nombre)`: el primero (id 0, el que ya existía antes de poder
/// poner varios) con el nombre solo; los demás con "id·nombre". Así los cues, el timeline, los loops y el MIDI
/// sirven igual para todos, y quitar o reordenar uno no cambia las claves de los otros.
public struct EfectoDeCapa: Codable, Hashable, Sendable {
    public var id: Int
    /// La ruta de su .fs dentro de la carpeta de medios.
    public var ruta: String

    public init(id: Int, ruta: String) {
        (self.id, self.ruta) = (id, ruta)
    }

    public func clave(_ nombre: String) -> String {
        id == 0 ? nombre : "\(id)\(Self.separador)\(nombre)"
    }

    static let separador = "·"

    /// De qué efecto es una clave y el nombre de la entrada sin el id.
    public static func partir(_ clave: String) -> (id: Int, nombre: String) {
        guard let r = clave.range(of: separador), let id = Int(clave[..<r.lowerBound]) else { return (0, clave) }
        return (id, String(clave[r.upperBound...]))
    }

    /// Un proyecto o un cue de antes guardaba un solo efecto en "efecto".
    static func delFormatoViejo(_ decoder: any Decoder) throws -> [EfectoDeCapa] {
        let c = try decoder.container(keyedBy: ClaveVieja.self)
        return try c.decodeIfPresent(String.self, forKey: .efecto).map { [EfectoDeCapa(id: 0, ruta: $0)] } ?? []
    }

    private enum ClaveVieja: String, CodingKey { case efecto }
}

extension CapaDeMapeo {
    /// Los valores, sonidos y respuestas de un efecto, con los nombres de sus entradas.
    public func ajustes(de e: EfectoDeCapa) -> (parametros: [String: [Double]], enlaces: [String: Senal], respuestas: [String: Respuesta]) {
        (Self.soloDe(e, parametrosDelEfecto), Self.soloDe(e, enlacesDeAudioDelEfecto), Self.soloDe(e, respuestasDelEfecto))
    }

    private static func soloDe<T>(_ e: EfectoDeCapa, _ d: [String: T]) -> [String: T] {
        var r: [String: T] = [:]
        for (k, v) in d {
            let (id, n) = EfectoDeCapa.partir(k)
            if id == e.id { r[n] = v }
        }
        return r
    }

    /// Agrega un efecto encima de los demás, sin valores movidos.
    @discardableResult
    public mutating func agregarEfecto(_ ruta: String) -> EfectoDeCapa {
        let e = EfectoDeCapa(id: efectos.isEmpty ? 0 : (efectos.map(\.id).max() ?? 0) + 1, ruta: ruta)
        olvidarAjustes(de: e.id)
        efectos.append(e)
        return e
    }

    /// Cambia el shader de un efecto; sus valores vuelven a los de fábrica.
    public mutating func cambiarEfecto(_ id: Int, a ruta: String) {
        guard let i = efectos.firstIndex(where: { $0.id == id }), efectos[i].ruta != ruta else { return }
        efectos[i].ruta = ruta
        olvidarAjustes(de: id)
    }

    public mutating func quitarEfecto(_ id: Int) {
        efectos.removeAll { $0.id == id }
        olvidarAjustes(de: id)
    }

    public mutating func quitarEfectos() {
        efectos = []
        (parametrosDelEfecto, enlacesDeAudioDelEfecto, respuestasDelEfecto) = ([:], [:], [:])
    }

    /// Lo pone hasta abajo de la pila: se aplica antes que los demás.
    public mutating func llevarEfectoAbajo(_ id: Int) {
        guard let i = efectos.firstIndex(where: { $0.id == id }) else { return }
        efectos.insert(efectos.remove(at: i), at: 0)
    }

    /// Lo sube (-1) o lo baja (+1) en el orden: el de abajo se aplica primero.
    public mutating func moverEfecto(_ id: Int, _ paso: Int) {
        guard let i = efectos.firstIndex(where: { $0.id == id }) else { return }
        let j = i + paso
        guard efectos.indices.contains(j) else { return }
        efectos.swapAt(i, j)
    }

    private mutating func olvidarAjustes(de id: Int) {
        let mio = { (k: String) in EfectoDeCapa.partir(k).id == id }
        parametrosDelEfecto = parametrosDelEfecto.filter { !mio($0.key) }
        enlacesDeAudioDelEfecto = enlacesDeAudioDelEfecto.filter { !mio($0.key) }
        respuestasDelEfecto = respuestasDelEfecto.filter { !mio($0.key) }
    }

    /// Cuántas vueltas se gira el tono ahora, con las señales del audio de este momento.
    public func giroDeTono(_ senales: [Senal: Double]) -> Double {
        let s = colorConAudio.flatMap { $0 == .ninguna ? nil : senales[$0] } ?? 0
        return matiz + min(max(s, 0), 1) * giroConAudio
    }
}

/// Un rectángulo dentro de la imagen, en fracciones de su ancho y su alto (0 a 1), desde arriba a la izquierda.
public struct Recorte: Equatable, Hashable, Sendable, Codable {
    public var x, y, ancho, alto: Double

    public init(x: Double, y: Double, ancho: Double, alto: Double) {
        (self.x, self.y, self.ancho, self.alto) = (x, y, ancho, alto)
    }

    public static let completo = Recorte(x: 0, y: 0, ancho: 1, alto: 1)

    /// Dentro de la imagen y de al menos 1 % por lado. Si no cabe, se recorre hacia adentro.
    public func limitado() -> Recorte {
        let w = min(max(ancho, 0.01), 1), h = min(max(alto, 0.01), 1)
        return Recorte(x: min(max(x, 0), 1 - w), y: min(max(y, 0), 1 - h), ancho: w, alto: h)
    }
}

/// Un punto que se puede arrastrar: una esquina, un punto (i, j) de la malla de ajuste, un punto agregado en un
/// lado (lado, índice) o un asa (la de salida o la de entrada). `agregar` es el + a la mitad de un tramo (lado,
/// tramo): no se arrastra, el editor pone ahí un punto nuevo y arrastra ese. `girar` y `escalar` son las manijas
/// que giran o agrandan la superficie entera sin deformarla.
public enum PuntoDeControl: Equatable, Hashable, Sendable, Codable {
    case esquina(Int)
    case malla(Int, Int)
    case nodo(Int, Int)
    case asa(Ancla, salida: Bool)
    case agregar(Int, Int)
    case girar
    case escalar

    /// Las manijas mueven la superficie entera (con su grupo), como tocarla sin punto.
    public var esManija: Bool { self == .girar || self == .escalar }
}

/// A cuántos radios de dedo de la superficie quedan sus manijas de girar y escalar.
public let separacionDeManijas = 1.7

/// Lo que tocó el dedo: una superficie y, si cayó sobre uno, un punto suyo. Sin punto, se mueve entera.
public struct Toque: Equatable, Hashable, Sendable, Codable {
    public var id: Int
    public var punto: PuntoDeControl?

    public init(_ id: Int, _ punto: PuntoDeControl? = nil) {
        (self.id, self.punto) = (id, punto)
    }
}

public struct Esquina: Equatable, Hashable, Sendable, Codable {
    public var id: Int
    public var k: Int

    public init(_ id: Int, _ k: Int) {
        (self.id, self.k) = (id, k)
    }
}

/// Tamaños de malla que ofrece el editor (0 = sin malla), los mismos del prototipo.
public let tamanosDeMalla = [0, 3, 4, 5, 6, 8]

public struct Mapeo: Equatable, Sendable, Codable {
    /// Tamaño en pixeles del proyector al que se refieren las coordenadas.
    public private(set) var lienzo: Punto
    /// De abajo hacia arriba: la última se dibuja encima.
    public var capas: [CapaDeMapeo] = []
    /// Esquinas que caen juntas se mueven juntas, y al soltar una cerca de otra se pega.
    public var soldar = true
    private var siguiente = 1

    public init(lienzo: Punto) {
        self.lienzo = lienzo
    }

    /// El id que le toca a la siguiente superficie.
    public var proximoId: Int { siguiente }

    /// Las superficies que se agreguen llevan un id de `n` en adelante.
    public mutating func numerar(desde n: Int) {
        siguiente = max(siguiente, n)
    }

    /// Un número que no lleva ninguna superficie ni otro vínculo, ni siquiera uno que ya no existe (un cue lo recuerda).
    mutating func nuevoVinculo() -> Int {
        defer { siguiente += 1 }
        return siguiente
    }

    public func indice(_ id: Int) -> Int? {
        capas.firstIndex { $0.id == id }
    }

    public func capa(_ id: Int) -> CapaDeMapeo? {
        indice(id).map { capas[$0] }
    }

    /// Agrega una superficie nueva encima de todas, escalonada para que no caiga sobre la anterior. Sale vacía
    /// (transparente), para poder agregarla en pleno show sin que aparezca nada en la proyección.
    @discardableResult
    public mutating func nueva(_ forma: Forma, contenido: Contenido = .nada) -> Int {
        let (w, h) = (lienzo.x, lienzo.y)
        let n = Double(capas.count % 5)
        let (cx, cy) = (w / 2 + (n - 2) * 50 * w / 1920, h / 2 + (n - 2) * 40 * h / 1080)
        let b = h * 0.18
        let a = forma == .circulo ? b : w * 0.14
        let s: Superficie
        switch forma {
        case .triangulo:
            s = Superficie(forma: forma, pts: [Punto(cx, cy - b), Punto(cx + a, cy + b), Punto(cx - a, cy + b)])
        case .linea:
            s = Superficie(forma: forma, pts: [Punto(cx - a, cy), Punto(cx + a, cy)], grosor: (h * 0.02).rounded())
        case .mascara:
            // Cuatro puntos que hacen curva: una mancha redonda, lista para moldear.
            s = Superficie(forma: forma, pts: [Punto(cx, cy - b), Punto(cx + a, cy), Punto(cx, cy + b), Punto(cx - a, cy)],
                           picos: [false, false, false, false])
        case .cuadro, .circulo:
            s = Superficie(forma: forma, pts: [Punto(cx - a, cy - b), Punto(cx + a, cy - b),
                                               Punto(cx + a, cy + b), Punto(cx - a, cy + b)])
        }
        let nombres: [Forma: String] = [.cuadro: "Quad", .triangulo: "Triangle", .circulo: "Circle",
                                        .linea: "Line", .mascara: "Mask"]
        let id = siguiente
        siguiente += 1
        capas.append(CapaDeMapeo(id: id, nombre: "\(nombres[forma] ?? "Surface") \(id)", superficie: s, contenido: contenido))
        return id
    }

    /// Copia justo encima de la original, desplazada 40 pixeles y sin candado.
    @discardableResult
    public mutating func duplicar(_ id: Int) -> Int? {
        guard let i = indice(id) else { return nil }
        var c = capas[i]
        c.id = siguiente
        siguiente += 1
        c.nombre += " copy"
        c.bloqueada = false
        c.superficie = c.superficie.desplazada(Punto(40, 40))
        capas.insert(c, at: i + 1)
        return c.id
    }

    public mutating func borrar(_ id: Int) {
        capas.removeAll { $0.id == id }
        soltarSolas()
    }

    /// Sube (+1) o baja (-1) varias superficies juntas un lugar, sin cambiar su orden entre ellas. La que ya
    /// está hasta arriba (o hasta abajo) se queda, y las demás se juntan con ella.
    public mutating func mover(_ ids: Set<Int>, _ dir: Int) {
        let orden = dir > 0 ? Array(capas.indices.reversed()) : Array(capas.indices)
        var tope = dir > 0 ? capas.count : -1
        for i in orden where ids.contains(capas[i].id) {
            let j = i + (dir > 0 ? 1 : -1)
            if j != tope, capas.indices.contains(j) {
                capas.swapAt(i, j)
                tope = j
            } else {
                tope = i
            }
        }
    }

    /// Lleva varias superficies hasta arriba (encima de todas) o hasta abajo, sin cambiar su orden entre ellas.
    public mutating func llevar(_ ids: Set<Int>, arriba: Bool) {
        let elegidas = capas.filter { ids.contains($0.id) }
        let resto = capas.filter { !ids.contains($0.id) }
        capas = arriba ? resto + elegidas : elegidas + resto
    }

    /// Pone las superficies en el orden de `ids` (de abajo hacia arriba), como queda al arrastrarlas en la lista.
    /// Las que no vienen en `ids` se quedan al final, en su orden.
    public mutating func ordenar(_ ids: [Int]) {
        let porId = Dictionary(capas.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let primero = ids.compactMap { porId[$0] }
        let vistos = Set(primero.map(\.id))
        capas = primero + capas.filter { !vistos.contains($0.id) }
    }

    /// Sube (+1) o baja (-1) una superficie en el orden de dibujo.
    public mutating func mover(_ id: Int, _ dir: Int) {
        guard let i = indice(id) else { return }
        let j = i + dir
        guard capas.indices.contains(j) else { return }
        capas.swapAt(i, j)
    }

    /// Cambia la malla de ajuste a n×n (0 la quita). Solo cuadros y círculos llevan malla.
    public mutating func cambiarMalla(_ id: Int, a n: Int) {
        guard let i = indice(id), [.cuadro, .circulo].contains(capas[i].superficie.forma) else { return }
        capas[i].superficie.malla = n >= 2 ? Malla(nx: n, ny: n) : nil
    }

    /// Máscaras: agrega un punto a la mitad del tramo que sale del punto k. Devuelve el índice del punto nuevo.
    @discardableResult
    public mutating func agregarPunto(_ id: Int, despuesDe k: Int) -> Int? {
        guard let i = indice(id), capas[i].superficie.forma == .mascara else { return nil }
        var s = capas[i].superficie
        let tramos = tramosBezier(s.pts, picos: s.picos, asas: s.asas)
        guard tramos.indices.contains(k) else { return nil }
        var picos = s.picosCompletos
        s.pts.insert(tramos[k].punto(0.5), at: k + 1)
        picos.insert(false, at: k + 1)
        s.picos = picos
        if var asas = s.asas, asas.count == s.pts.count - 1 {
            asas.insert(nil, at: k + 1)
            s.asas = asas
        }
        capas[i].superficie = s
        return k + 1
    }

    /// Máscaras: quita el punto k. Una máscara se queda con tres puntos al menos.
    public mutating func quitarPunto(_ id: Int, _ k: Int) {
        guard let i = indice(id), capas[i].superficie.forma == .mascara,
              capas[i].superficie.pts.count > 3, capas[i].superficie.pts.indices.contains(k) else { return }
        var picos = capas[i].superficie.picosCompletos
        picos.remove(at: k)
        if capas[i].superficie.asas?.count == capas[i].superficie.pts.count {
            capas[i].superficie.asas!.remove(at: k)
        }
        capas[i].superficie.pts.remove(at: k)
        capas[i].superficie.picos = picos
    }

    /// Máscaras: el punto k pasa de curva a pico, o al revés.
    public mutating func alternarPico(_ id: Int, _ k: Int) {
        guard let i = indice(id), capas[i].superficie.forma == .mascara,
              capas[i].superficie.pts.indices.contains(k) else { return }
        var picos = capas[i].superficie.picosCompletos
        picos[k].toggle()
        capas[i].superficie.picos = picos
    }

    /// Los grupos que existen, en el orden de abajo hacia arriba.
    public var grupos: [String] {
        var vistos: [String] = []
        for c in capas {
            if let g = c.grupo, !vistos.contains(g) { vistos.append(g) }
        }
        return vistos
    }

    /// One Picture: el rectángulo del lienzo (esquina mínima y máxima) que cubren las superficies unidas de cada
    /// `zonaUnida` (un grupo o unas vinculadas), sin contar las ocultas ni las máscaras. Es donde se extiende la imagen que comparten.
    public func zonasUnidas() -> [String: (min: Punto, max: Punto)] {
        var r: [String: (min: Punto, max: Punto)] = [:]
        for c in capas where c.unida && !c.oculta && c.superficie.forma != .mascara {
            guard let g = c.zonaUnida, !c.superficie.pts.isEmpty else { continue }
            var (a, b) = r[g] ?? (Punto(.infinity, .infinity), Punto(-.infinity, -.infinity))
            for p in c.superficie.pts {
                a = pointwiseMin(a, p)
                b = pointwiseMax(b, p)
            }
            r[g] = (a, b)
        }
        return r.filter { $0.value.max.x > $0.value.min.x && $0.value.max.y > $0.value.min.y }
    }

    /// Las que comparten una sola imagen con esta (unidas, del mismo grupo y con el mismo contenido), con ella.
    /// Mover un control del shader en una lo mueve en todas: el shader se dibuja una vez para todas. Las vinculadas
    /// no: de esas se encarga `igualarVinculadas`.
    public func unidasCon(_ id: Int) -> [Int] {
        guard let c = capa(id), c.vinculo == nil, let g = c.zonaUnida else { return capa(id) == nil ? [] : [id] }
        return capas.filter { $0.zonaUnida == g && $0.contenido == c.contenido }.map(\.id)
    }

    /// Las superficies que se mueven junto con esta: las de su grupo, o solo ella si no tiene grupo.
    public func miembros(_ id: Int) -> [Int] {
        guard let c = capa(id) else { return [] }
        guard let g = c.grupo else { return [id] }
        return capas.filter { $0.grupo == g }.map(\.id)
    }

    /// Scale to Screen: la superficie ocupa todo el lienzo (ver `Superficie.aPantalla`). Una línea o una
    /// superficie bloqueada se quedan como están. Devuelve si cambió.
    @discardableResult
    public mutating func aPantalla(_ id: Int) -> Bool {
        guard let i = indice(id), !capas[i].bloqueada, capas[i].superficie.forma != .linea else { return false }
        let s = capas[i].superficie.aPantalla(lienzo)
        guard s != capas[i].superficie else { return false }
        capas[i].superficie = s
        return true
    }

    /// Al conectar un proyector de otra resolución, todo se escala para quedar en el mismo lugar.
    public mutating func escalar(a nuevo: Punto) {
        guard nuevo.x > 0, nuevo.y > 0, nuevo != lienzo else { return }
        let (fx, fy) = (nuevo.x / lienzo.x, nuevo.y / lienzo.y)
        for i in capas.indices { capas[i].superficie.escalar(fx, fy) }
        lienzo = nuevo
    }

    /// Qué toca un dedo en `p`. Primero lo que se agarra de la superficie elegida (esquinas, puntos agregados,
    /// las asas del punto elegido, los + y la malla: el más cercano), luego las esquinas de las demás de arriba
    /// hacia abajo, y al final el interior de la de más arriba. Los + salen en tramos de al menos 2.5 radios.
    public func tocar(_ p: Punto, radio: Double, elegida: Int? = nil, punto: PuntoDeControl? = nil) -> Toque? {
        let visibles = capas.reversed().filter { !$0.oculta }
        if let id = elegida, let c = visibles.first(where: { $0.id == id }) {
            var candidatos = c.superficie.agarraderas(elegido: punto, minimo: radio * 2.5)
            if !c.bloqueada {
                let m = c.superficie.manijas(separacion: radio * separacionDeManijas)
                candidatos += [(.girar, m.girar), (.escalar, m.escalar)]
            }
            if let n = masCercano(p, candidatos.map(\.1), radio) { return Toque(id, candidatos[n].0) }
        }
        for c in visibles {
            if let k = masCercano(p, c.superficie.pts, radio) { return Toque(c.id, .esquina(k)) }
        }
        for c in visibles where c.superficie.contiene(p, holgura: radio) {
            return Toque(c.id)
        }
        return nil
    }

    /// Esquinas de otras superficies visibles que están en el mismo lugar que esta (soldadas).
    public func socios(_ id: Int, _ k: Int) -> [Esquina] {
        guard let c = capa(id), c.superficie.pts.indices.contains(k) else { return [] }
        let p = c.superficie.pts[k]
        var out: [Esquina] = []
        for o in capas where o.id != id && !o.oculta {
            for (i, q) in o.superficie.pts.enumerated() where ((q - p) * (q - p)).sum() < 0.25 {
                out.append(Esquina(o.id, i))
            }
        }
        return out
    }

    /// Esquinas de las demás superficies visibles, menos las que se mueven junto con esta.
    public func esquinasAjenas(_ id: Int, sin excluir: [Esquina]) -> [Punto] {
        var out: [Punto] = []
        for o in capas where o.id != id && !o.oculta {
            for (i, q) in o.superficie.pts.enumerated() where !excluir.contains(Esquina(o.id, i)) {
                out.append(q)
            }
        }
        return out
    }
}

private func masCercano(_ p: Punto, _ puntos: [Punto], _ radio: Double) -> Int? {
    var mejor: Int?
    var dMejor = radio * radio
    for (i, q) in puntos.enumerated() {
        let d = ((q - p) * (q - p)).sum()
        if d <= dMejor { (dMejor, mejor) = (d, i) }
    }
    return mejor
}

/// Un arrastre en curso. Guarda la superficie como estaba al empezar y aplica el desplazamiento total,
/// así que no acumula error. Una esquina soldada arrastra a sus socias; con imán, se pega a la esquina
/// ajena más cercana. Una superficie entera arrastra a su grupo, menos las que tienen candado.
public struct Arrastre: Sendable {
    public let toque: Toque
    private let original: Superficie
    private let socios: [Esquina]
    private let grupo: [(id: Int, superficie: Superficie)]
    /// Dónde empezó el dedo: las manijas giran o escalan según cómo se mueve respecto al centro.
    private let desde: Punto?
    /// Alrededor de dónde giran y crecen (el centro del grupo entero).
    public let centro: Punto

    /// `nil` si la superficie no existe o tiene candado. `desde` es dónde empezó el dedo (para las manijas).
    /// `junto`: otras superficies elegidas a la vez, que se mueven, giran y escalan con ella (con sus grupos).
    public init?(_ mapeo: Mapeo, _ toque: Toque, desde: Punto? = nil, junto: [Int] = []) {
        guard let c = mapeo.capa(toque.id), !c.bloqueada else { return nil }
        self.toque = toque
        original = c.superficie
        if mapeo.soldar, case .esquina(let k) = toque.punto {
            socios = mapeo.socios(toque.id, k)
        } else {
            socios = []
        }
        var ids: [Int] = []
        for id in mapeo.miembros(toque.id) + junto.flatMap(mapeo.miembros) where !ids.contains(id) { ids.append(id) }
        grupo = toque.punto.map { !$0.esManija } ?? false ? [] : ids.compactMap { id in
            guard let c = mapeo.capa(id), !c.bloqueada else { return nil }
            return (id, c.superficie)
        }
        self.desde = desde
        let todos = grupo.flatMap(\.superficie.pts)
        centro = todos.isEmpty ? original.centro : todos.reduce(Punto(0, 0), +) / Double(todos.count)
    }

    /// Gira (radianes, manecillas), escala y mueve la superficie entera con su grupo, desde como estaban al empezar.
    public func transformar(giro: Double, escala: Double, desplazamiento d: Punto = Punto(0, 0), en m: inout Mapeo) {
        for (id, s) in grupo {
            if let j = m.indice(id) { m.capas[j].superficie = s.transformada(giro: giro, escala: escala, centro: centro).desplazada(d) }
        }
    }

    public func aplicar(_ d: Punto, en m: inout Mapeo, iman: Double = 0) {
        guard let i = m.indice(toque.id) else { return }
        switch toque.punto {
        case nil:
            for (id, s) in grupo {
                if let j = m.indice(id) { m.capas[j].superficie = s.desplazada(d) }
            }
        case .esquina(let k):
            guard original.pts.indices.contains(k) else { return }
            var q = original.pts[k] + d
            if m.soldar, iman > 0, let pegado = imantar(q, m.esquinasAjenas(toque.id, sin: socios), radio: iman) {
                q = pegado
            }
            m.capas[i].superficie.pts[k] = q
            for s in socios {
                if let j = m.indice(s.id) { m.capas[j].superficie.pts[s.k] = q }
            }
        case .malla(let a, let b):
            guard var malla = original.malla, a < malla.nx, b < malla.ny else { return }
            malla.off[b * malla.nx + a] += d
            m.capas[i].superficie.malla = malla
        case .nodo(let l, let k):
            guard original.nodos(lado: l).indices.contains(k) else { return }
            m.capas[i].superficie.nodos![l][k].p = original.nodos![l][k].p + d
        case .asa(let a, let salida):
            // El asa arrastrada sigue al dedo; la otra queda en la dirección opuesta, para que la curva pase suave.
            guard original.posicion(a.punto) != nil else { return }
            let asa = original.asaEfectiva(a) + (salida ? d : -d)
            switch a {
            case .esquina(let k):
                var asas = original.asas?.count == original.pts.count ? original.asas! : Array(repeating: nil, count: original.pts.count)
                asas[k] = asa
                m.capas[i].superficie.asas = asas
            case .nodo(let l, let k):
                m.capas[i].superficie.nodos![l][k].asa = asa
            }
        case .agregar:
            break
        case .girar:
            guard let p = desde else { return }
            let (a, b) = (p - centro, p + d - centro)
            guard (a * a).sum() > 1e-9, (b * b).sum() > 1e-9 else { return }
            transformar(giro: giroDeManija(a, b), escala: 1, en: &m)
        case .escalar:
            guard let p = desde else { return }
            let (a, b) = (p - centro, p + d - centro)
            let la = ((a * a).sum()).squareRoot()
            guard la > 1e-6 else { return }
            transformar(giro: 0, escala: max(((b * b).sum()).squareRoot() / la, 0.05), en: &m)
        }
    }
}

/// Deshacer y rehacer: guarda estados completos (un mapeo pesa unos cuantos KB), hasta 60 pasos.
public struct Historial<Estado: Equatable & Sendable>: Sendable {
    private var pasado: [Estado] = []
    private var futuro: [Estado] = []
    public let limite: Int

    public init(limite: Int = 60) {
        self.limite = limite
    }

    public var puedeDeshacer: Bool { !pasado.isEmpty }
    public var puedeRehacer: Bool { !futuro.isEmpty }

    /// Cambia todo lo guardado, por ejemplo al renombrar un archivo: deshacer no debe regresar al nombre viejo.
    public mutating func cambiarTodos(_ f: (Estado) -> Estado) {
        pasado = pasado.map(f)
        futuro = futuro.map(f)
    }

    /// Guarda cómo estaba todo antes de un cambio. Un cambio nuevo borra lo que se podía rehacer.
    public mutating func registrar(_ antes: Estado) {
        if pasado.last == antes { return }
        pasado.append(antes)
        if pasado.count > limite { pasado.removeFirst() }
        futuro.removeAll()
    }

    public mutating func deshacer(_ actual: Estado) -> Estado? {
        guard let e = pasado.popLast() else { return nil }
        futuro.append(actual)
        return e
    }

    public mutating func rehacer(_ actual: Estado) -> Estado? {
        guard let e = futuro.popLast() else { return nil }
        pasado.append(actual)
        return e
    }
}
