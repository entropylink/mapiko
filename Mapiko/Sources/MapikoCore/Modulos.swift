// Los módulos de la Fase 8: el tempo (a mano, con tap o con el reloj MIDI) y los osciladores, que mueven solos
// cualquier cosa que se pueda manejar con una perilla MIDI. Un oscilador es una perilla virtual: da un valor de
// 0 a 1 que la app reparte en el rango de su destino, igual que una perilla de verdad.
import Foundation

public enum FormaDeOnda: String, CaseIterable, Sendable, Codable {
    case seno, triangulo, sierra, cuadrada
    /// Sierra al revés: baja y vuelve a empezar arriba.
    case bajada
    /// Un valor al azar por vuelta, con paso suave de uno al siguiente.
    case azar
}

public struct Oscilador: Identifiable, Equatable, Sendable, Codable {
    public var id: Int
    public var nombre: String
    /// Lo que mueve: una acción continua de MIDI (una opacidad o una entrada de shader).
    public var destino: AccionMIDI?
    public var forma = FormaDeOnda.seno
    /// Cuánto dura una vuelta: en tiempos del tempo si `alTempo`; si no, en segundos.
    public var periodo = 4.0
    public var alTempo = true
    /// Dónde empieza la vuelta, de 0 a 1. Dos osciladores iguales con fases distintas se persiguen.
    public var fase = 0.0
    /// Entre qué partes del rango del destino va, de 0 a 1.
    public var desde = 0.0
    public var hasta = 1.0
    public var encendido = true

    public init(id: Int, nombre: String) {
        (self.id, self.nombre) = (id, nombre)
    }

    /// El valor de 0 a 1 (dentro de `desde`…`hasta`) cuando el tempo va en `pulso` tiempos y el reloj en
    /// `segundos`.
    public func valor(pulso: Double, segundos: Double) -> Double {
        let vueltas = (alTempo ? pulso : segundos) / max(periodo, 0.001) + fase
        let base = vueltas.rounded(.down)
        let f = vueltas - base
        let y: Double = switch forma {
        case .seno: 0.5 - 0.5 * cos(2 * Double.pi * f)
        case .triangulo: f < 0.5 ? 2 * f : 2 - 2 * f
        case .sierra: f
        case .bajada: 1 - f
        case .cuadrada: f < 0.5 ? 1 : 0
        case .azar: Self.azar(Int(base)) + (Self.azar(Int(base) + 1) - Self.azar(Int(base))) * f * f * (3 - 2 * f)
        }
        return desde + (hasta - desde) * y
    }

    /// Las vueltas al tempo que se pueden elegir: de un cuarto de tiempo a 64 tiempos.
    public static let vueltasAlTempo: [Double] = [0.25, 0.5, 1, 2, 4, 8, 16, 32, 64]

    /// La velocidad con una perilla, de 0 (lo más lento) a 1 (lo más rápido). Al tempo, salta entre las vueltas
    /// que se pueden elegir; en segundos va de 60 s a 0.5 s por vuelta, más fino en lo rápido.
    public mutating func ponerVelocidad(_ x: Double) {
        let x = min(max(x, 0), 1)
        if alTempo {
            let v = Self.vueltasAlTempo
            periodo = v[v.count - 1 - Int((x * Double(v.count - 1)).rounded())]
        } else {
            periodo = (60 * pow(0.5 / 60, x) * 10).rounded() / 10
        }
    }

    /// Un número de 0 a 1 que siempre es el mismo para el mismo `n` (splitmix64).
    static func azar(_ n: Int) -> Double {
        var z = UInt64(bitPattern: Int64(n)) &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / Double(1 << 53)
    }
}

/// Tap tempo: el tempo de los últimos golpes. Una pausa de más de 2 segundos empieza a contar de nuevo.
public struct TapTempo: Sendable {
    private var golpes: [Double] = []

    public init() {}

    /// Un golpe a los `t` segundos; desde el segundo golpe da el tempo, de 20 a 300.
    public mutating func golpe(_ t: Double) -> Double? {
        if let ultimo = golpes.last, t - ultimo > 2 || t <= ultimo { golpes = [] }
        golpes = Array((golpes + [t]).suffix(5))
        guard let primero = golpes.first, golpes.count >= 2 else { return nil }
        let intervalo = (t - primero) / Double(golpes.count - 1)
        return min(max((60 / intervalo * 10).rounded() / 10, 20), 300)
    }
}

/// El tempo de un reloj MIDI: 24 pulsos por tiempo. Promedia los últimos dos tiempos; si el reloj se detiene
/// más de medio segundo, empieza de nuevo.
public struct RelojMIDI: Sendable {
    private var pulsos: [Double] = []

    public init() {}

    public mutating func pulso(_ t: Double) -> Double? {
        if let ultimo = pulsos.last, t - ultimo > 0.5 || t <= ultimo { pulsos = [] }
        pulsos = Array((pulsos + [t]).suffix(49))
        guard let primero = pulsos.first, pulsos.count >= 25 else { return nil }
        let porPulso = (t - primero) / Double(pulsos.count - 1)
        return (60 / (porPulso * 24) * 10).rounded() / 10
    }
}

/// Lo que llega del reloj MIDI (mensajes de sistema en tiempo real).
public enum TiempoMIDI: Equatable, Sendable {
    case pulso, inicio, continuar, parar
}

/// Un mensaje de tiempo real dentro de un paquete universal (UMP de 32 bits, tipo 1).
public func tiempoMIDI(ump: UInt32) -> TiempoMIDI? {
    guard ump >> 28 == 1 else { return nil }
    switch (ump >> 16) & 0xFF {
    case 0xF8: return .pulso
    case 0xFA: return .inicio
    case 0xFB: return .continuar
    case 0xFC: return .parar
    default: return nil
    }
}
