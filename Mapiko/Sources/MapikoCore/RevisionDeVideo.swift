// La revisión de un video al importarlo: qué tan bien lo va a reproducir el iPad. La app lee del archivo el
// códec, el tamaño y los cuadros por segundo; aquí se decide qué avisar y si convertirlo lo arregla.

/// Algo que estorba para reproducir un video con soltura.
public enum AvisoDeVideo: Equatable, Sendable {
    /// No tiene pista de video, o el iPad no lo sabe leer.
    case noSeAbre
    /// HAP: es el formato de MadMapper en la computadora, pero el iPad no lo decodifica.
    case hap
    /// ProRes: el iPad lo lee, pero sin ayuda del chip y gastando mucho.
    case prores
    /// Otro códec que el iPad no decodifica con el chip.
    case codecRaro(String)
    /// Más pixeles que un 4K.
    case muyGrande(ancho: Int, alto: Int)
    /// Más de 60 cuadros por segundo: el proyector no los enseña y el iPad los decodifica igual.
    case muchosCuadros(Double)

    public var texto: String {
        switch self {
        case .noSeAbre:
            "The iPad can't read this file."
        case .hap:
            "It's HAP, MadMapper's desktop format. The iPad can't play it: convert it to H.264 or HEVC on the computer."
        case .prores:
            "It's ProRes: it looks good, but it's heavy for the iPad and drains the battery."
        case .codecRaro(let c):
            "The iPad can't hardware-decode its codec (\(c)), so playback may stutter."
        case .muyGrande(let w, let h):
            "It's \(w)×\(h), bigger than 4K."
        case .muchosCuadros(let f):
            "It runs at \(Int(f.rounded())) frames per second and the projector shows 60 at most. To lower it, convert it on the computer."
        }
    }

    /// Si convertirlo en el iPad (a HEVC, del tamaño del proyector) lo arregla. Lo que el iPad no lee, tampoco lo
    /// puede convertir; y la conversión del iPad conserva los cuadros por segundo.
    public var seArreglaConvirtiendo: Bool {
        switch self {
        case .noSeAbre, .hap, .muchosCuadros: false
        case .prores, .codecRaro, .muyGrande: true
        }
    }
}

/// `codec` es el FourCC de la pista de video (por ejemplo "avc1" o "hvc1"); `nil` si no tiene pista de video.
/// `legible` es lo que dice AVFoundation de si lo puede reproducir.
public func revisarVideo(codec: String?, ancho: Int, alto: Int, cuadros: Double, legible: Bool = true) -> [AvisoDeVideo] {
    // HAP primero: AVFoundation lo marca como ilegible, pero vale la pena decir qué es y qué hacer.
    guard let codec else { return [.noSeAbre] }
    if codec.hasPrefix("Hap") { return [.hap] }
    guard legible else { return [.noSeAbre] }
    var avisos: [AvisoDeVideo] = []
    // H.264 y HEVC van por el chip. ProRes en todas sus variantes empieza con "ap".
    if codec.hasPrefix("ap") {
        avisos.append(.prores)
    } else if !["avc1", "avc3", "hvc1", "hev1"].contains(codec) {
        avisos.append(.codecRaro(codec))
    }
    if ancho * alto > 3840 * 2160 {
        avisos.append(.muyGrande(ancho: ancho, alto: alto))
    }
    if cuadros > 61 {
        avisos.append(.muchosCuadros(cuadros))
    }
    return avisos
}
