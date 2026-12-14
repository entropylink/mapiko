// Cómo se reproduce el video de una superficie: su playlist, qué pasa al terminar cada video y la velocidad.
// Lo que va sonando (qué video, en qué segundo) no se guarda: vive en el reproductor mientras corre el show.
import Foundation

/// Qué hace la superficie cuando se acaba un video.
public enum AlTerminarVideo: String, CaseIterable, Sendable, Codable {
    /// Lo vuelve a empezar.
    case repetir
    /// Pasa al siguiente de la playlist (después del último, el primero).
    case siguiente
    /// Pasa a otro de la playlist, al azar.
    case alAzar
    /// Se queda en el último cuadro.
    case detener
}

public struct AjustesDeVideo: Equatable, Hashable, Sendable, Codable {
    /// Los videos en orden. Vacía, la playlist es solo el video de la superficie.
    public var lista: [String] = []
    public var alTerminar = AlTerminarVideo.repetir
    /// 1 es normal; de ¼ a 4.
    public var velocidad = 1.0

    public init(lista: [String] = [], alTerminar: AlTerminarVideo = .repetir, velocidad: Double = 1) {
        (self.lista, self.alTerminar, self.velocidad) = (lista, alTerminar, velocidad)
    }

    public static let velocidades = 0.25...4.0

    /// La playlist de verdad: la lista o, si está vacía, el video de la superficie.
    public func videos(_ dela: String) -> [String] {
        lista.isEmpty ? [dela] : lista
    }

    /// El video que va `paso` lugares después de `actual` (-1 el anterior), dando la vuelta. Si `actual` ya no
    /// está en la playlist, el primero.
    public func vecino(de actual: String, paso: Int, dela: String) -> String {
        let v = videos(dela)
        guard let i = v.firstIndex(of: actual) else { return v[0] }
        let n = v.count
        return v[((i + paso) % n + n) % n]
    }

    /// Otro video de la playlist, al azar (`azar` de 0 a 1). Con uno solo, ese mismo.
    public func alAzar(de actual: String, dela: String, azar: Double) -> String {
        let otros = videos(dela).filter { $0 != actual }
        guard !otros.isEmpty else { return actual }
        return otros[min(Int(azar * Double(otros.count)), otros.count - 1)]
    }

    /// Qué sigue cuando se acaba `actual`; `nil` si se repite o se queda quieto.
    public func alAcabar(_ actual: String, dela: String, azar: Double) -> String? {
        switch alTerminar {
        case .repetir, .detener: nil
        case .siguiente: vecino(de: actual, paso: 1, dela: dela)
        case .alAzar: alAzar(de: actual, dela: dela, azar: azar)
        }
    }

    /// La velocidad que da una perilla (0 a 1): ¼ abajo, 1 a la mitad, 4 arriba.
    public static func velocidad(perilla x: Double) -> Double {
        pow(4, 2 * min(max(x, 0), 1) - 1)
    }

    /// Al revés: dónde queda la perilla con esa velocidad.
    public static func perilla(velocidad v: Double) -> Double {
        (log(min(max(v, velocidades.lowerBound), velocidades.upperBound)) / log(4) + 1) / 2
    }
}

/// Lo que una perilla (0 a 1) le hace a una superficie. La posición del video no está aquí: la mueve el
/// reproductor.
public func ajustar(_ capa: inout CapaDeMapeo, _ a: AjusteDeCapa, _ x: Double) {
    let x = min(max(x, 0), 1)
    switch a {
    case .velocidadDeVideo:
        var v = capa.video ?? AjustesDeVideo()
        v.velocidad = AjustesDeVideo.velocidad(perilla: x)
        capa.video = v
    case .posicionDeVideo:
        break
    case .matiz:
        capa.matiz = x
    case .tenido:
        capa.tenido = x
    case .zoom:
        var n = capa.acomodo ?? Acomodo()
        n.zoom = pow(4, 2 * x - 1)
        capa.acomodo = n
    }
}
