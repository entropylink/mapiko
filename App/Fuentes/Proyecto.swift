// El estado de la app: el mapeo (varias superficies, ver MapikoCore/Mapeo.swift), qué está elegido,
// qué sale por el proyector, y deshacer. Todo vive en la carpeta Documentos/Proyecto.mapiko, que se ve en
// la app Archivos: mapeo.json (escritura atómica con cada cambio), medios/ con los archivos importados,
// y la foto de fondo.
import CoreGraphics
import Foundation
import MapikoCore
import Observation
import QuartzCore
import UIKit
import UniformTypeIdentifiers
import os

private let registro = Logger(subsystem: "mx.entropy.mapiko", category: "proyecto")

nonisolated enum ModoDeSalida: String, Codable, CaseIterable, Sendable {
    case patron, mapeo

    var nombre: String {
        switch self {
        case .patron: "Patrón de prueba"
        case .mapeo: "Mapeo"
        }
    }
}

extension Contenido {
    var nombre: String {
        switch self {
        case .alineacion: "Rejilla de alineación"
        case .blanco: "Blanco"
        case .imagen(let a), .video(let a): a
        }
    }
}

@Observable
final class Proyecto {
    static let compartido = Proyecto()

    private(set) var mapeo: Mapeo
    var salida = ModoDeSalida.mapeo
    /// La superficie elegida y, si hay, su punto elegido (para las flechas).
    var seleccion: Toque?
    /// El contenido se dibuja también en el editor del iPad, para mapear sin proyector.
    var vistaPrevia = true
    /// Sube con cada importación, para que el motor recargue aunque el archivo nuevo se llame igual.
    private(set) var revision = 0
    /// Archivos de la carpeta de medios, para elegirlos como contenido.
    private(set) var medios: [Contenido] = []
    /// Foto del lugar tomada desde el proyector, para trazar encima. Solo se ve en el iPad.
    private(set) var fondo: UIImage?
    var fondoOpacidad = 0.6

    @ObservationIgnored private var historial = Historial<Mapeo>()
    private(set) var puedeDeshacer = false
    private(set) var puedeRehacer = false
    @ObservationIgnored private var grupo: (clave: String, hora: CFTimeInterval)?

    /// Lo que se escribe en mapeo.json. `formato` sube si algún día cambia de forma incompatible.
    private nonisolated struct Guardado: Codable, Sendable {
        var formato: Int?
        var mapeo: Mapeo
        var salida: ModoDeSalida
        var fondoOpacidad: Double?
    }

    static var carpeta: URL { URL.documentsDirectory.appending(path: "Proyecto.mapiko", directoryHint: .isDirectory) }
    static var archivo: URL { carpeta.appending(path: "mapeo.json") }
    static var carpetaDeMedios: URL { carpeta.appending(path: "medios", directoryHint: .isDirectory) }
    static var archivoDeFondo: URL { carpeta.appending(path: "fondo.jpg") }

    private init() {
        var m = Mapeo(lienzo: Punto(1920, 1080))
        m.nueva(.cuadro)
        mapeo = m
        Self.mudarDeLaVersionAnterior()
        if let datos = try? Data(contentsOf: Self.archivo) {
            do {
                let g = try JSONDecoder().decode(Guardado.self, from: datos)
                mapeo = g.mapeo
                salida = g.salida
                fondoOpacidad = g.fondoOpacidad ?? fondoOpacidad
            } catch {
                registro.error("mapeo.json ilegible, se empieza de cero: \(error.localizedDescription, privacy: .public)")
            }
        }
        seleccion = mapeo.capas.last.map { Toque($0.id) }
        fondo = UIImage(contentsOfFile: Self.archivoDeFondo.path(percentEncoded: false))
        leerMedios()
    }

    /// Hasta la Fase 3, el mapeo y los medios estaban sueltos en Documentos: se pasan a la carpeta del proyecto.
    private static func mudarDeLaVersionAnterior() {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: carpeta, withIntermediateDirectories: true)
        } catch {
            registro.error("no se pudo crear la carpeta del proyecto: \(error.localizedDescription, privacy: .public)")
        }
        for nombre in ["mapeo.json", "medios"] {
            let viejo = URL.documentsDirectory.appending(path: nombre)
            let nuevo = carpeta.appending(path: nombre)
            guard fm.fileExists(atPath: viejo.path(percentEncoded: false)),
                  !fm.fileExists(atPath: nuevo.path(percentEncoded: false)) else { continue }
            do {
                try fm.moveItem(at: viejo, to: nuevo)
            } catch {
                registro.error("no se pudo mudar \(nombre, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Para el interruptor del panel: cambiarlo es un paso de deshacer como cualquier otro.
    var soldar: Bool {
        get { mapeo.soldar }
        set { cambiar { $0.soldar = newValue } }
    }

    var elegida: CapaDeMapeo? {
        seleccion.flatMap { mapeo.capa($0.id) }
    }

    /// Para los deslizadores del panel: el recorte de la superficie elegida. Arrastrar uno es un solo paso de deshacer.
    var recorteElegido: Recorte {
        get { elegida?.recorte ?? .completo }
        set {
            guard let id = seleccion?.id else { return }
            let r = newValue.limitado()
            cambiar(clave: "recorte \(id)") { m in
                if let i = m.indice(id) { m.capas[i].recorte = r == .completo ? nil : r }
            }
        }
    }

    func guardar() {
        do {
            let g = Guardado(formato: 1, mapeo: mapeo, salida: salida, fondoOpacidad: fondoOpacidad)
            try JSONEncoder().encode(g).write(to: Self.archivo, options: .atomic)
        } catch {
            registro.error("no se pudo guardar: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: Cambios con deshacer

    /// Todo cambio al mapeo pasa por aquí: guarda el paso para deshacer y escribe el archivo.
    /// Con `clave`, los toques seguidos sobre lo mismo (empujes con las flechas) cuentan como un solo paso.
    func cambiar(clave: String? = nil, _ cambio: (inout Mapeo) -> Void) {
        let antes = mapeo
        var nuevo = mapeo
        cambio(&nuevo)
        guard nuevo != antes else { return }
        let ahora = CACurrentMediaTime()
        if let clave, let g = grupo, g.clave == clave, ahora - g.hora < 1 {
            grupo = (clave, ahora)
        } else {
            historial.registrar(antes)
            grupo = clave.map { (clave: $0, hora: ahora) }
        }
        mapeo = nuevo
        terminarCambio()
    }

    /// Para arrastres: el mapeo se mueve en vivo con `mover` y el paso se guarda una vez al soltar.
    func mover(_ cambio: (inout Mapeo) -> Void) {
        cambio(&mapeo)
    }

    func soltar(antes: Mapeo) {
        guard antes != mapeo else { return }
        historial.registrar(antes)
        grupo = nil
        terminarCambio()
    }

    func deshacer() {
        guard let m = historial.deshacer(mapeo) else { return }
        mapeo = m
        terminarCambio()
    }

    func rehacer() {
        guard let m = historial.rehacer(mapeo) else { return }
        mapeo = m
        terminarCambio()
    }

    private func terminarCambio() {
        puedeDeshacer = historial.puedeDeshacer
        puedeRehacer = historial.puedeRehacer
        // La selección no debe apuntar a algo que ya no existe (por ejemplo, después de deshacer).
        if let s = seleccion {
            if let c = mapeo.capa(s.id) {
                switch s.punto {
                case .esquina(let k) where !c.superficie.pts.indices.contains(k):
                    seleccion = Toque(s.id)
                case .malla(let i, let j) where !(c.superficie.malla.map { i < $0.nx && j < $0.ny } ?? false):
                    seleccion = Toque(s.id)
                default:
                    break
                }
            } else {
                seleccion = nil
            }
        }
        guardar()
    }

    // MARK: Proyector y medios

    /// Al conectar un proyector de otra resolución, todo se escala para quedar en el mismo lugar.
    /// No es un paso de deshacer: no lo hizo la persona.
    func ajustarLienzo(_ pixeles: CGSize) {
        let nuevo = Punto(Double(pixeles.width), Double(pixeles.height))
        guard nuevo != mapeo.lienzo else { return }
        mapeo.escalar(a: nuevo)
        guardar()
    }

    /// Copia el archivo elegido a Documentos/medios y lo pone como contenido de la superficie elegida.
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
        revision += 1
        leerMedios()
        let contenido = Self.contenido(de: destino.lastPathComponent)
        if let id = seleccion?.id {
            cambiar { m in
                if let i = m.indice(id) { m.capas[i].contenido = contenido }
            }
        }
    }

    /// La foto se guarda reducida (a lo más 2560 pixeles por lado): es para trazar encima, no para proyectar.
    func ponerFondo(_ datos: Data) throws {
        guard let imagen = UIImage(data: datos) else { throw CocoaError(.fileReadCorruptFile) }
        let f = min(1, 2560 / max(imagen.size.width, imagen.size.height))
        let chica = imagen.preparingThumbnail(of: CGSize(width: imagen.size.width * f, height: imagen.size.height * f)) ?? imagen
        guard let jpg = chica.jpegData(compressionQuality: 0.85) else { throw CocoaError(.fileWriteUnknown) }
        try jpg.write(to: Self.archivoDeFondo, options: .atomic)
        fondo = chica
    }

    func quitarFondo() {
        try? FileManager.default.removeItem(at: Self.archivoDeFondo)
        fondo = nil
    }

    private func leerMedios() {
        let nombres = (try? FileManager.default.contentsOfDirectory(atPath: Self.carpetaDeMedios.path(percentEncoded: false))) ?? []
        medios = nombres.filter { !$0.hasPrefix(".") }.sorted().map(Self.contenido(de:))
    }

    private static func contenido(de nombre: String) -> Contenido {
        let ext = (nombre as NSString).pathExtension
        return UTType(filenameExtension: ext)?.conforms(to: .audiovisualContent) == true ? .video(nombre) : .imagen(nombre)
    }
}
