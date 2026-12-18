// Presets de movimiento: de un toque, cada slider de un shader recibe con qué sonido se mueve, qué tan rápido
// sube y baja, cuánto lo mueve la música y, si se quiere, un loop. Los de fábrica leen el nombre de cada slider
// (en inglés o en español, con el grupo de su etiqueta: "Vista/Zoom", "Color/Tono") para darle el sonido que
// le queda, y no tocan los controles maestros (intensidad, blackout, piso de negro, las respuestas de audio)
// ni los que cambian de figura a saltos. Son una base: después se ajusta cada slider.
import Foundation

/// Para qué sirve un slider, según su nombre: decide con qué sonido se mueve bien.
public enum Papel: String, CaseIterable, Sendable {
    /// Tamaño, brillo, grosor, zoom: late con el kick.
    case pulso
    /// Detalle fino, chispas, ruido, rayas: tiembla con los hats.
    case detalle
    /// Ondas, torsión, turbulencia: se dobla con el snare.
    case forma
    /// Tono, saturación, arcoíris: va con la melodía, despacio.
    case color
    /// Giro, avance, velocidad: sigue el volumen de todo, muy suave.
    case movimiento
    /// Lo demás: el bajo.
    case otro
    /// La dirección de un video, como un disco de DJ: los golpes lo regresan.
    case scratch
}

private let sinTocar = ["loop_seconds", "beats", "blackout", "floor", "piso", "reaccion", "reaction", "auto", "reposo",
                        "seed", "semilla", "figura", "shape", "lados", "sides", "espejos", "mirrors", "count", "steps",
                        "iter", "quality", "calidad", "mode", "modo", "aspect", "borrar", "clear"]
private let gruposSinTocar = ["master", "audio", "pistas", "tracks", "respuesta", "response", "posicion", "position"]
private let palabras: [(Papel, [String])] = [
    (.scratch, ["scratch"]),
    (.color, ["tono", "hue", "color", "sat", "arcoiris", "rainbow", "tinte", "tint", "variedad", "palette", "paleta"]),
    (.movimiento, ["giro", "girar", "rot", "spin", "angle", "angulo", "speed", "velocidad", "avance", "viaje", "travel",
                   "viento", "wind", "desliza", "slide", "drift", "flow"]),
    (.detalle, ["detalle", "detail", "chispa", "spark", "noise", "grain", "ruido", "irid", "metal", "raya", "stripe",
                "hilo", "thread", "contorno", "edge", "outline", "sharp", "relieve", "relief"]),
    (.forma, ["onda", "wave", "turbul", "torsion", "twist", "warp", "distort", "rama", "branch", "helice", "helix",
              "rizo", "curl", "voluta", "refrac", "bend", "fold", "morph"]),
    (.pulso, ["zoom", "scale", "escala", "size", "tam", "grosor", "thick", "brillo", "bright", "glow", "neon", "destello",
              "flash", "power", "amount", "radius", "radio", "abertura", "open", "punta", "rayo", "ray", "intens"]),
]

/// El papel de un slider, o `nil` si un preset no debe tocarlo (los maestros, los que siguen solos a una señal
/// por su nombre, los que cambian de figura a saltos).
public func papel(de e: EntradaISF) -> Papel? {
    guard e.tipo == .float, !e.oculta, senalAutomatica(paraEntrada: e.nombre) == nil else { return nil }
    var n = EfectoDeCapa.partir(e.nombre).nombre.lowercased()
    if n.hasPrefix("mat_") { n.removeFirst(4) }
    if n.hasPrefix("r_") || n == "x" || n == "y" { return nil }
    let etiqueta = (e.etiqueta ?? "").lowercased().folding(options: .diacriticInsensitive, locale: nil)
    // El grupo va antes de "/" (o de "›", como lo enseña el panel).
    let partes = etiqueta.split(whereSeparator: { $0 == "/" || $0 == "›" }).map { $0.trimmingCharacters(in: .whitespaces) }
    let grupo = partes.count > 1 ? partes[0] : ""
    if gruposSinTocar.contains(where: { grupo.hasPrefix($0) }) { return nil }
    let texto = n + " " + (partes.last ?? "")
    if sinTocar.contains(where: { texto.contains($0) }) { return nil }
    // El nombre manda (el brillo late mejor con el kick aunque esté en el grupo Color); si no dice nada, el grupo.
    let orden: [(Papel, [String])] = palabras.filter { $0.0 != .color } + palabras.filter { $0.0 == .color }
    for (p, ps) in orden where ps.contains(where: { texto.contains($0) }) { return p }
    return grupo.hasPrefix("color") ? .color : .otro
}

/// Un loop guardado en un preset (lo mismo que un oscilador, sin su destino).
public struct LoopDeSlider: Codable, Equatable, Sendable {
    public var forma: FormaDeOnda
    public var periodo: Double
    public var alTempo: Bool
    public var fase: Double
    public var desde: Double
    public var hasta: Double

    public init(forma: FormaDeOnda = .seno, periodo: Double = 8, alTempo: Bool = true, fase: Double = 0,
                desde: Double = 0, hasta: Double = 1) {
        (self.forma, self.periodo, self.alTempo, self.fase, self.desde, self.hasta) = (forma, periodo, alTempo, fase, desde, hasta)
    }

    public init(_ o: Oscilador) {
        self.init(forma: o.forma, periodo: o.periodo, alTempo: o.alTempo, fase: o.fase, desde: o.desde, hasta: o.hasta)
    }

    public func poner(en o: inout Oscilador) {
        (o.forma, o.periodo, o.alTempo, o.fase, o.desde, o.hasta) = (forma, periodo, alTempo, fase, desde, hasta)
        o.encendido = true
    }
}

/// Cómo queda un slider: su sonido (`nil` sin música), cómo sube y baja, y su loop.
public struct AjusteDeSlider: Codable, Equatable, Sendable {
    public var senal: Senal?
    public var respuesta: Respuesta?
    public var loop: LoopDeSlider?

    public init(senal: Senal? = nil, respuesta: Respuesta? = nil, loop: LoopDeSlider? = nil) {
        (self.senal, self.respuesta, self.loop) = (senal, respuesta, loop)
    }
}

/// Un preset guardado por quien usa la app: sirve en cualquier shader con sliders del mismo nombre.
public struct PresetDeMovimiento: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var nombre: String
    public var ajustes: [String: AjusteDeSlider]

    public init(id: UUID = UUID(), nombre: String, ajustes: [String: AjusteDeSlider]) {
        (self.id, self.nombre, self.ajustes) = (id, nombre, ajustes)
    }
}

public enum PresetDeFabrica: String, CaseIterable, Sendable {
    case mezcla, suaveAlAzar, golpes, respirar, nada

    public var nombre: String {
        switch self {
        case .mezcla: "Smart Mix"
        case .suaveAlAzar: "Smooth Random"
        case .golpes: "Punchy"
        case .respirar: "Breathe (No Music)"
        case .nada: "Clear All Motion"
        }
    }

    public var descripcion: String {
        switch self {
        case .mezcla: "Each slider gets the sound that suits it: size with the kick, detail with the hats, color with the melody."
        case .suaveAlAzar: "A different sound for each slider, soft and slow. Tap again for another mix."
        case .golpes: "Hits on kick, snare and hats, fast up and quick down. Color and rotation stay still."
        case .respirar: "Slow loops on every slider, each at its own pace, without music."
        case .nada: "No music, no loops, no smoothing on this shader."
        }
    }

    /// Lo que pone en cada slider de `entradas` que le toca. `valores` son los de ahora (para los loops,
    /// que van alrededor de donde está cada slider); `semilla` cambia el reparto de Smooth Random.
    public func ajustes(entradas: [EntradaISF], valores: [String: [Double]], semilla: UInt64 = 0) -> [String: AjusteDeSlider] {
        var r: [String: AjusteDeSlider] = [:]
        var azar = Azar(semilla)
        var k = 0
        for e in entradas {
            guard let p = papel(de: e) else {
                // Limpiar sí llega a todos los float, menos los que siguen solos a una señal por su nombre.
                if self == .nada, e.tipo == .float, !e.oculta, senalAutomatica(paraEntrada: e.nombre) == nil {
                    r[e.nombre] = AjusteDeSlider()
                }
                continue
            }
            switch self {
            case .mezcla:
                r[e.nombre] = Self.mezcla(p)
            case .suaveAlAzar:
                // Los colores, con la melodía o el bajo; lo demás, cualquier sonido. Siempre suave.
                let opciones: [Senal] = p == .color ? [.melodia, .bajo] : p == .scratch ? [.kick, .snare, .bajo] : [.kick, .snare, .hats, .bajo, .melodia]
                let s = opciones[azar.entero(opciones.count)]
                let hondo = p == .scratch ? azar.entre(0.6, 0.9) : p == .color || p == .movimiento ? azar.entre(0.15, 0.25) : azar.entre(0.25, 0.45)
                r[e.nombre] = AjusteDeSlider(senal: s, respuesta: Respuesta(subida: azar.entre(0.2, 0.5), bajada: azar.entre(0.8, 1.6),
                                                                            profundidad: hondo))
            case .golpes:
                switch p {
                case .pulso: r[e.nombre] = AjusteDeSlider(senal: .kick, respuesta: Respuesta(subida: 0, bajada: 0.18, profundidad: 0.6))
                case .forma: r[e.nombre] = AjusteDeSlider(senal: .snare, respuesta: Respuesta(subida: 0, bajada: 0.15, profundidad: 0.5))
                case .detalle: r[e.nombre] = AjusteDeSlider(senal: .hats, respuesta: Respuesta(subida: 0, bajada: 0.08, profundidad: 0.45))
                case .otro: r[e.nombre] = AjusteDeSlider(senal: .bajo, respuesta: Respuesta(subida: 0.02, bajada: 0.25, profundidad: 0.45))
                case .scratch: r[e.nombre] = AjusteDeSlider(senal: .kick, respuesta: Respuesta(subida: 0, bajada: 0.15, profundidad: 1))
                case .color, .movimiento: r[e.nombre] = AjusteDeSlider()
                }
            case .respirar:
                // Alrededor de donde está, cada uno a su paso (8, 16 o 32 tiempos) y desfasados para que no
                // respiren todos juntos.
                let lo = e.minimo?.first ?? 0, hi = e.maximo?.first ?? 1
                let v = valores[e.nombre]?.first ?? e.defecto?.first ?? lo
                let x = hi > lo ? min(max((v - lo) / (hi - lo), 0), 1) : 0.5
                let ancho = p == .color ? 0.08 : p == .movimiento ? 0.1 : 0.15
                // El scratch va y viene entero: hacia adelante, se frena, hacia atrás y de regreso.
                let loop = LoopDeSlider(forma: .seno, periodo: [8.0, 16, 32][k % 3], alTempo: true,
                                        fase: (Double(k) * 0.37).truncatingRemainder(dividingBy: 1),
                                        desde: p == .scratch ? 0 : max(x - ancho, 0), hasta: p == .scratch ? 1 : min(x + ancho, 1))
                r[e.nombre] = AjusteDeSlider(respuesta: nil, loop: loop)
                k += 1
            case .nada:
                r[e.nombre] = AjusteDeSlider()
            }
        }
        return r
    }

    private static func mezcla(_ p: Papel) -> AjusteDeSlider {
        switch p {
        case .pulso: AjusteDeSlider(senal: .kick, respuesta: Respuesta(subida: 0.02, bajada: 0.35, profundidad: 0.45))
        case .detalle: AjusteDeSlider(senal: .hats, respuesta: Respuesta(subida: 0.01, bajada: 0.15, profundidad: 0.35))
        case .forma: AjusteDeSlider(senal: .snare, respuesta: Respuesta(subida: 0.03, bajada: 0.3, profundidad: 0.35))
        case .color: AjusteDeSlider(senal: .melodia, respuesta: Respuesta(subida: 0.4, bajada: 1, profundidad: 0.25))
        case .movimiento: AjusteDeSlider(senal: .nivel, respuesta: Respuesta(subida: 0.6, bajada: 1.5, profundidad: 0.2))
        case .otro: AjusteDeSlider(senal: .bajo, respuesta: Respuesta(subida: 0.1, bajada: 0.5, profundidad: 0.35))
        // Cada kick lo regresa un poco y vuelve a soltarlo, como la mano sobre el disco.
        case .scratch: AjusteDeSlider(senal: .kick, respuesta: Respuesta(subida: 0.02, bajada: 0.3, profundidad: 0.8))
        }
    }
}

/// Valores al azar para un efecto, como base para empezar: cada slider a medio camino entre su valor por defecto
/// y uno al azar, y cada menú en una opción al azar. No toca los maestros (Mix), los que descansan en su mínimo
/// para que la música los suba (un destello, una inversión), ni los menús que recompilan el shader.
public func valoresAlAzar(_ entradas: [EntradaISF], semilla: UInt64) -> [String: [Double]] {
    var azar = Azar(semilla)
    var r: [String: [Double]] = [:]
    for e in entradas where !e.oculta {
        switch e.tipo {
        case .float:
            guard papel(de: e) != nil, let lo = e.minimo?.first, let hi = e.maximo?.first, hi > lo else { continue }
            let d = e.defecto?.first ?? lo
            guard d > lo else { continue }
            r[e.nombre] = [(d + azar.entre(lo, hi)) / 2]
        case .long:
            guard !e.comoDefine, let vs = e.valores, vs.count > 1 else { continue }
            r[e.nombre] = [Double(vs[azar.entero(vs.count)])]
        default:
            continue
        }
    }
    return r
}

/// Números al azar repetibles (splitmix64): la misma semilla da el mismo reparto.
private struct Azar {
    var estado: UInt64
    init(_ semilla: UInt64) { estado = semilla }
    mutating func siguiente() -> UInt64 {
        estado &+= 0x9E37_79B9_7F4A_7C15
        var z = estado
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func entre(_ a: Double, _ b: Double) -> Double {
        a + (b - a) * Double(siguiente() >> 11) / Double(1 << 53)
    }
    mutating func entero(_ n: Int) -> Int { Int(siguiente() % UInt64(max(n, 1))) }
}
