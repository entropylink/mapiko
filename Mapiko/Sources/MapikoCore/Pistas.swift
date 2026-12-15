// Una señal por instrumento (kick, snare, hats, bajo, melodía) sacada en vivo de lo que se oye, para que cada
// una mueva su parte de un shader. Es la receta de tools/pistas.py del proyecto de shaders de Entropy, pero
// sin ver el futuro: los percentiles de toda la canción se vuelven seguidores que se adaptan solos al volumen.
//   kick    : golpes (subidas de energía) en 35-110 Hz.
//   snare   : golpes a la vez en el cuerpo (150-450 Hz) y en el ruido (1.8-6 kHz), menos el kick.
//   hats    : golpes en 7.5-16 kHz, menos lo que ya es snare o kick.
//   bajo    : nivel sostenido de 40-220 Hz, agachado mientras suena el kick.
//   melodía : nivel de lo que dura (la parte armónica, por mediana en el tiempo) en 250 Hz-4 kHz.
//   nivel   : qué tan fuerte suena todo.
// Cada una sale de 0 a 1 con ataque y caída: sube en milisegundos y baja despacio, sin escalones.
import Foundation

public enum Senal: String, CaseIterable, Sendable, Codable {
    case kick, snare, hats, bajo, melodia, nivel
    /// Un enlace apagado a mano: la entrada no se mueve con el audio aunque se llame como una señal.
    case ninguna
}

/// La señal que mueve sola una entrada de shader por su nombre: kick, snare, hats, bass o bajo, melody o
/// melodia, level o nivel, con o sin el "mat_" de los Materials. `mat_r_kick` (la respuesta) no cuenta.
public func senalAutomatica(paraEntrada nombre: String) -> Senal? {
    var n = EfectoDeCapa.partir(nombre).nombre.lowercased()
    if n.hasPrefix("mat_") { n.removeFirst(4) }
    switch n {
    case "kick": return .kick
    case "snare": return .snare
    case "hats", "hat", "hihat", "hihats", "hi_hat", "hi_hats": return .hats
    case "bajo", "bass": return .bajo
    case "melodia", "melody": return .melodia
    case "nivel", "level", "volume": return .nivel
    default: return nil
    }
}

/// Un valor modulado por una señal: en reposo vale `base` y con la señal a tope llega a `maximo`.
public func modular(base: Double, maximo: Double, senal: Double) -> Double {
    base + min(max(senal, 0), 1) * (maximo - base)
}

/// La señal que mueve una entrada de shader: la que se le puso a mano o, si no hay, la de su nombre. Se mueven
/// los float y los colores; un color solo con un enlace puesto a mano.
public func senal(de ent: EntradaISF, enlaces: [String: Senal]) -> Senal? {
    let s: Senal?
    switch ent.tipo {
    case .float: s = enlaces[ent.nombre] ?? senalAutomatica(paraEntrada: ent.nombre)
    case .color: s = enlaces[ent.nombre]
    default: s = nil
    }
    return s == .ninguna ? nil : s
}

/// Cómo sigue un deslizador a su valor (lo que pone la mano y lo que suma el audio): cuántos segundos tarda en
/// subir y cuántos en bajar. En 0 llega de golpe; los dos lentos lo suavizan y le quitan el ataque.
/// `profundidad`: cuánto del camino hasta el máximo puede llevarlo la música (1 todo, 0.3 un tercio).
public struct Respuesta: Codable, Equatable, Sendable {
    public var subida: Double
    public var bajada: Double
    public var profundidad: Double
    public init(subida: Double = 0, bajada: Double = 0, profundidad: Double = 1) {
        (self.subida, self.bajada, self.profundidad) = (subida, bajada, profundidad)
    }

    private enum CodingKeys: String, CodingKey { case subida, bajada, profundidad }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        subida = try c.decodeIfPresent(Double.self, forKey: .subida) ?? 0
        bajada = try c.decodeIfPresent(Double.self, forKey: .bajada) ?? 0
        profundidad = try c.decodeIfPresent(Double.self, forKey: .profundidad) ?? 1
    }
}

/// Un paso de `dt` segundos de `actual` hacia `objetivo`, con el tiempo de subida o de bajada según hacia dónde
/// va. Exponencial: en ese tiempo recorre 63 % del camino, sin importar cuántos cuadros por segundo haya.
public func seguir(_ actual: Double, hacia objetivo: Double, dt: Double, _ r: Respuesta) -> Double {
    let tau = objetivo > actual ? r.subida : r.bajada
    guard tau > 0 else { return objetivo }
    return actual + (objetivo - actual) * (1 - exp(-max(dt, 0) / tau))
}

/// Cuánto gira el tono de un color enlazado con la señal a tope: media vuelta, al color opuesto.
public let giroDeColorConAudio = 0.5

/// Mueve con el audio las entradas enlazadas. En un float, el valor del deslizador es el reposo y la señal lo
/// lleva hasta el máximo de la entrada; en un color, la señal le gira el tono.
public func aplicarAudio(_ valores: inout [String: [Double]], entradas: [EntradaISF], enlaces: [String: Senal],
                         senales: [Senal: Double], respuestas: [String: Respuesta] = [:]) {
    for ent in entradas {
        guard let s = senal(de: ent, enlaces: enlaces) else { continue }
        let x = min(max(senales[s] ?? 0, 0), 1) * min(max(respuestas[ent.nombre]?.profundidad ?? 1, 0), 1)
        if ent.tipo == .color {
            let c = valores[ent.nombre] ?? ent.defecto ?? [1, 1, 1, 1]
            guard c.count >= 3 else { continue }
            valores[ent.nombre] = girarMatiz(Array(c.prefix(3)), x * giroDeColorConAudio) + c.dropFirst(3)
        } else {
            let base = valores[ent.nombre]?.first ?? ent.defecto?.first ?? 0
            valores[ent.nombre] = [modular(base: base, maximo: ent.maximo?.first ?? 1, senal: x)]
        }
    }
}

/// Cuánto deja pasar una superficie con mezcla de máscara de lo que tiene abajo, por canal (0 tapa, 1 deja pasar),
/// según el color de su contenido (r, g, b de 0 a 1). En gris, todos los canales con el brillo. Lo casi negro y lo
/// casi blanco (un video comprimido no da 0 ni 1 exactos) cuentan como negro y blanco del todo, para que lo tapado
/// no deje un fantasma en el proyector. Es la misma cuenta que `pasoDeMascara` en Render.metal.
public func pasoDeMascara(_ c: [Double], deColor: Bool, invertida: Bool) -> [Double] {
    guard c.count >= 3 else { return c }
    let brillo = 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    return (0..<3).map {
        let v = min(max(((deColor ? c[$0] : brillo) - 0.02) / 0.96, 0), 1)
        return invertida ? 1 - v : v
    }
}

/// Tiñe un color: lo lleva hacia su brillo multiplicado por `tinte` (r, g, b), `cuanto` de 0 a 1. Así lo blanco
/// queda del color del tinte y lo negro sigue negro. Es la misma cuenta que `tenir` en Render.metal.
public func tenir(_ c: [Double], _ tinte: [Double], _ cuanto: Double) -> [Double] {
    guard c.count >= 3, tinte.count >= 3 else { return c }
    let brillo = 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    let k = min(max(cuanto, 0), 1)
    return (0..<3).map { c[$0] + (brillo * tinte[$0] - c[$0]) * k }
}

/// Gira el tono de un color (r, g, b de 0 a 1) tantas vueltas: alrededor del eje de los grises, así que el gris no
/// cambia y una vuelta entera lo deja igual. Es la misma cuenta que `girarMatiz` en Render.metal.
public func girarMatiz(_ c: [Double], _ vueltas: Double) -> [Double] {
    guard c.count >= 3 else { return c }
    let a = vueltas * 2 * Double.pi
    let k = 1 / 3.0.squareRoot()
    let (cs, sn) = (cos(a), sin(a))
    let punto = k * (c[0] + c[1] + c[2])
    // Rodrigues: c·cos + (k × c)·sen + k(k·c)(1 - cos), con k = (1, 1, 1)/√3.
    let cruz = [k * (c[2] - c[1]), k * (c[0] - c[2]), k * (c[1] - c[0])]
    return (0..<3).map { min(max(c[$0] * cs + cruz[$0] * sn + k * punto * (1 - cs), 0), 1) }
}

public struct AnalizadorDePistas: Sendable {
    public static let ventana = 2048
    public static let salto = 512
    private static let tiempos: [Senal: (ataque: Double, caida: Double)] = [
        .kick: (0.030, 0.20), .snare: (0.030, 0.24), .hats: (0.018, 0.10),
        .bajo: (0.050, 0.22), .melodia: (0.080, 0.45), .nivel: (0.040, 0.30),
    ]

    private var frecuencia = 48000.0
    private var pendientes: [Float] = []
    private var ultimas = [Float](repeating: 0, count: AnalizadorDePistas.ventana)
    private let fft = FFT(AnalizadorDePistas.ventana)

    private var kick = Golpes(), cuerpo = Golpes(), ruido = Golpes(), agudos = Golpes()
    private var nivelBajo = Nivel(), nivelMelodia = Nivel(), nivelTodo = Nivel()
    private var picosKick = Pico(4), picosSnare = Pico(4), picoCortoKick = Pico(2), picoCortoSnare = Pico(2), picoCortoHats = Pico(2)
    private var agacheDelBajo = Seguidor()
    private var historia: [[Float]] = []
    private var seguidores: [Senal: Seguidor] = [:]
    private var topes: [Senal: Double] = [:]
    public private(set) var valores: [Senal: Double] = [:]

    public init() {}

    /// Lo que va llegando, en mono. Analiza cada `salto` muestras con la ventana de las últimas `ventana`.
    public mutating func procesar(_ muestras: [Float], frecuencia f: Double) {
        if f > 0, f != frecuencia {
            self = AnalizadorDePistas()
            frecuencia = f
        }
        pendientes += muestras
        while pendientes.count >= Self.salto {
            ultimas.removeFirst(Self.salto)
            ultimas += pendientes.prefix(Self.salto)
            pendientes.removeFirst(Self.salto)
            paso()
        }
    }

    public func valor(_ s: Senal) -> Double { valores[s] ?? 0 }

    private mutating func paso() {
        let dt = Double(Self.salto) / frecuencia
        let mag = fft.magnitudes(ultimas)
        let ancho = frecuencia / Double(Self.ventana)
        func banda(_ m: [Float], _ lo: Double, _ hi: Double) -> Double {
            let i0 = max(Int((lo / ancho).rounded(.up)), 1), i1 = min(Int((hi / ancho).rounded(.up)), m.count)
            guard i1 > i0 else { return 0 }
            var s = 0.0
            for i in i0..<i1 { s += Double(m[i]) * Double(m[i]) }
            return (s / Double(i1 - i0)).squareRoot()
        }
        let k = kick.paso(banda(mag, 35, 110), dt: dt)
        let pk = picosKick.paso(k)
        let s = (cuerpo.paso(banda(mag, 150, 450), dt: dt) * ruido.paso(banda(mag, 1800, 6000), dt: dt)).squareRoot() * (1 - pk)
        let ps = picosSnare.paso(s)
        let h = agudos.paso(banda(mag, 7500, 16000), dt: dt) * (1 - ps) * (1 - 0.6 * pk)
        let kickCorto = picoCortoKick.paso(k)
        let agache = agacheDelBajo.paso(kickCorto, ataque: 0.005, caida: 0.09, dt: dt)
        let bajo = nivelBajo.paso(banda(mag, 40, 220), dt: dt) * (1 - 0.85 * agache)
        // Lo que dura: cada frecuencia contra su mediana de los últimos ~160 ms (los golpes no llegan a la mediana).
        historia.append(mag)
        if historia.count > 15 { historia.removeFirst() }
        var armonica = mag
        let (i0, i1) = (Int(250 / ancho), min(Int(4000 / ancho) + 1, mag.count))
        if historia.count >= 5, i1 > i0 {
            for i in i0..<i1 {
                let columna = historia.map { $0[i] }.sorted()
                armonica[i] = min(mag[i], columna[columna.count / 2])
            }
        }
        let melodia = nivelMelodia.paso(banda(armonica, 250, 4000), dt: dt)
        let todo = nivelTodo.paso(banda(mag, 30, 16000), dt: dt)
        let crudos: [Senal: Double] = [.kick: kickCorto, .snare: picoCortoSnare.paso(s), .hats: picoCortoHats.paso(h),
                                       .bajo: bajo, .melodia: melodia, .nivel: todo]
        for (senal, x) in crudos {
            let t = Self.tiempos[senal]!
            var seg = seguidores[senal] ?? Seguidor()
            var v = seg.paso(x, ataque: t.ataque, caida: t.caida, dt: dt)
            seguidores[senal] = seg
            if [.kick, .snare, .hats].contains(senal) {
                // Los golpes fuertes llegan a 1: se divide entre un tope que baja despacio (unos 8 s).
                let tope = max(v, (topes[senal] ?? 0) * exp(-dt / 8), 0.15)
                topes[senal] = tope
                v = min(v / tope, 1)
            }
            valores[senal] = v
        }
    }
}

/// Subidas de energía de una banda, de 0 a 1 (1 = un golpe de los fuertes de lo que va sonando).
private struct Golpes: Sendable {
    var referencia = 0.0, anterior = 0.0
    var ultimas: [Double] = [0, 0, 0]
    var piso = 0.0, tope = 0.0

    mutating func paso(_ e: Double, dt: Double) -> Double {
        // El volumen de referencia sigue a los picos y baja en unos 4 s: así da igual qué tan fuerte entre.
        referencia = max(e, referencia * exp(-dt / 4))
        guard referencia > 1e-6 else {
            anterior = 0
            return 0
        }
        let db = log1p(e / referencia * 30)
        let d = max(db - anterior, 0)
        anterior = db
        ultimas.removeFirst()
        ultimas.append(d)
        let suave = ultimas.reduce(0, +) / 3
        piso += (suave - piso) * (1 - exp(-dt / 1.5))
        tope = max(suave, tope * exp(-dt / 3), piso * 2 + 1e-3)
        return min(max((suave - piso * 1.5) / max(tope - piso * 1.5, 1e-6), 0), 1)
    }
}

/// Nivel sostenido de una banda, de 0 a 1 entre lo más bajo y lo más alto de los últimos segundos.
private struct Nivel: Sendable {
    var referencia = 0.0, bajo = 1.0, alto = 0.0

    mutating func paso(_ e: Double, dt: Double) -> Double {
        referencia = max(e, referencia * exp(-dt / 6))
        guard referencia > 1e-6 else { return 0 }
        let db = log1p(e / referencia * 30)
        alto = max(db, alto - (alto - db) * (1 - exp(-dt / 6)))
        bajo = min(db, bajo + (db - bajo) * (1 - exp(-dt / 6)))
        let rango = alto - bajo
        guard rango > 0.3 else { return 0 }
        return min(max((db - bajo) / rango, 0), 1)
    }
}

/// El máximo de los últimos `n` pasos: estira cada golpe para que el seguidor alcance a subir.
private struct Pico: Sendable {
    var ultimos: [Double]

    init(_ n: Int) { ultimos = Array(repeating: 0, count: n) }

    mutating func paso(_ x: Double) -> Double {
        ultimos.removeFirst()
        ultimos.append(x)
        return ultimos.max() ?? x
    }
}

/// Seguidor de envolvente: sube con `ataque` y baja con `caida` (segundos).
private struct Seguidor: Sendable {
    var v = 0.0

    mutating func paso(_ x: Double, ataque: Double, caida: Double, dt: Double) -> Double {
        let tau = x > v ? ataque : caida
        v += (x - v) * (1 - exp(-dt / tau))
        return v
    }
}

/// FFT real de base 2 con ventana de Hann, con sus tablas hechas una vez. Magnitud de 0 a n/2.
private struct FFT: Sendable {
    let n: Int
    let hann: [Float]
    let cosenos: [Float], senos: [Float]
    let invertidos: [Int]

    init(_ n: Int) {
        self.n = n
        hann = (0..<n).map { Float(0.5 - 0.5 * cos(2 * Double.pi * Double($0) / Double(n))) }
        cosenos = (0..<n / 2).map { Float(cos(-2 * Double.pi * Double($0) / Double(n))) }
        senos = (0..<n / 2).map { Float(sin(-2 * Double.pi * Double($0) / Double(n))) }
        var bits = 0
        while 1 << bits < n { bits += 1 }
        invertidos = (0..<n).map { i in
            var j = 0, k = i
            for _ in 0..<bits {
                j = (j << 1) | (k & 1)
                k >>= 1
            }
            return j
        }
    }

    func magnitudes(_ x: [Float]) -> [Float] {
        var re = [Float](repeating: 0, count: n), im = [Float](repeating: 0, count: n)
        for i in 0..<n { re[invertidos[i]] = x[i] * hann[i] }
        var largo = 2
        while largo <= n {
            let paso = n / largo
            for inicio in stride(from: 0, to: n, by: largo) {
                for k in 0..<(largo / 2) {
                    let (c, s) = (cosenos[k * paso], senos[k * paso])
                    let (a, b) = (inicio + k, inicio + k + largo / 2)
                    let tr = re[b] * c - im[b] * s, ti = re[b] * s + im[b] * c
                    re[b] = re[a] - tr
                    im[b] = im[a] - ti
                    re[a] += tr
                    im[a] += ti
                }
            }
            largo *= 2
        }
        let escala = 4 / Float(n)
        return (0..<(n / 2)).map { (re[$0] * re[$0] + im[$0] * im[$0]).squareRoot() * escala }
    }
}
