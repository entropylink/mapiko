// Lo que se está mapeando: la superficie, qué contenido lleva y qué sale por el proyector.
// Se guarda en Documentos/mapeo.json (escritura atómica) cada vez que se suelta una esquina o se cambia algo,
// y los archivos importados se copian a Documentos/medios.
import CoreGraphics
import Foundation
import MapikoCore
import Observation
import UniformTypeIdentifiers
import os

private let registro = Logger(subsystem: "mx.entropy.mapiko", category: "proyecto")

nonisolated enum Contenido: String, Codable, CaseIterable, Sendable {
    case alineacion, blanco, imagen, video

    var nombre: String {
        switch self {
        case .alineacion: "Rejilla de alineación"
        case .blanco: "Blanco"
        case .imagen: "Imagen"
        case .video: "Video en bucle"
        }
    }
}

nonisolated enum ModoDeSalida: String, Codable, CaseIterable, Sendable {
    case patron, mapeo

    var nombre: String {
        switch self {
        case .patron: "Patrón de prueba"
        case .mapeo: "Mapeo"
        }
    }
}

@Observable
final class Proyecto {
    static let compartido = Proyecto()

    /// Tamaño en pixeles del proyector al que se refieren las esquinas.
    private(set) var lienzo = Punto(1920, 1080)
    var superficie = Proyecto.superficieInicial(Punto(1920, 1080))
    var contenido = Contenido.alineacion
    var salida = ModoDeSalida.mapeo
    private(set) var archivoImagen: String?
    private(set) var archivoVideo: String?
    /// Sube con cada importación, para que el motor recargue aunque el archivo nuevo se llame igual.
    private(set) var revision = 0

    private nonisolated struct Guardado: Codable, Sendable {
        var lienzo: Punto
        var superficie: Superficie
        var contenido: Contenido
        var salida: ModoDeSalida
        var archivoImagen: String?
        var archivoVideo: String?
    }

    static var archivo: URL { URL.documentsDirectory.appending(path: "mapeo.json") }
    static var carpetaDeMedios: URL { URL.documentsDirectory.appending(path: "medios", directoryHint: .isDirectory) }

    private init() {
        guard let datos = try? Data(contentsOf: Self.archivo) else { return }
        do {
            let g = try JSONDecoder().decode(Guardado.self, from: datos)
            lienzo = g.lienzo
            superficie = g.superficie
            contenido = g.contenido
            salida = g.salida
            archivoImagen = g.archivoImagen
            archivoVideo = g.archivoVideo
        } catch {
            registro.error("mapeo.json ilegible, se empieza de cero: \(error.localizedDescription, privacy: .public)")
        }
    }

    func guardar() {
        let g = Guardado(lienzo: lienzo, superficie: superficie, contenido: contenido, salida: salida,
                         archivoImagen: archivoImagen, archivoVideo: archivoVideo)
        do {
            try JSONEncoder().encode(g).write(to: Self.archivo, options: .atomic)
        } catch {
            registro.error("no se pudo guardar: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Al conectar un proyector de otra resolución, la superficie se escala para quedar en el mismo lugar.
    func ajustarLienzo(_ pixeles: CGSize) {
        let nuevo = Punto(Double(pixeles.width), Double(pixeles.height))
        guard nuevo.x > 0, nuevo.y > 0, nuevo != lienzo else { return }
        superficie.escalar(nuevo.x / lienzo.x, nuevo.y / lienzo.y)
        lienzo = nuevo
        guardar()
    }

    func restablecer() {
        superficie = Self.superficieInicial(lienzo)
        guardar()
    }

    static func superficieInicial(_ l: Punto) -> Superficie {
        Superficie(forma: .cuadro, pts: [
            Punto(l.x * 0.25, l.y * 0.25), Punto(l.x * 0.75, l.y * 0.25),
            Punto(l.x * 0.75, l.y * 0.75), Punto(l.x * 0.25, l.y * 0.75),
        ])
    }

    /// Copia el archivo elegido a Documentos/medios y lo pone como contenido de la superficie.
    func importar(_ url: URL) throws {
        let acceso = url.startAccessingSecurityScopedResource()
        defer { if acceso { url.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default
        try fm.createDirectory(at: Self.carpetaDeMedios, withIntermediateDirectories: true)
        let destino = Self.carpetaDeMedios.appending(path: url.lastPathComponent)
        if fm.fileExists(atPath: destino.path(percentEncoded: false)) {
            try fm.removeItem(at: destino)
        }
        try fm.copyItem(at: url, to: destino)
        if UTType(filenameExtension: url.pathExtension)?.conforms(to: .audiovisualContent) == true {
            archivoVideo = destino.lastPathComponent
            contenido = .video
        } else {
            archivoImagen = destino.lastPathComponent
            contenido = .imagen
        }
        revision += 1
        guardar()
    }
}
