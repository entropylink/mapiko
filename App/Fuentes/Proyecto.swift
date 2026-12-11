// El estado de la app: el mapeo (varias superficies, ver MapikoCore/Mapeo.swift), qué está elegido,
// qué sale por el proyector, y deshacer. Todo vive en la carpeta Documentos/Proyecto.mapiko, que se ve en
// la app Archivos como un solo archivo: mapeo.json (escritura atómica con cada cambio), medios/ con los
// archivos importados, la foto de fondo y versiones/ con el mapeo como estaba antes. Esa misma carpeta es el
// paquete de show que se copia al SSD o a otro iPad.
import AVFoundation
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
        case .generador(let g): g.nombre
        case .imagen(let a), .video(let a): a
        }
    }
}

extension Generador {
    var nombre: String {
        switch self {
        case .ondas: "Ondas de color"
        case .franjas: "Franjas"
        case .arcoiris: "Arcoíris"
        case .ruido: "Ruido"
        case .anillos: "Anillos"
        case .respiracion: "Respiración"
        }
    }
}

extension Mezcla {
    var nombre: String {
        switch self {
        case .normal: "Normal"
        case .suma: "Suma"
        case .pantalla: "Pantalla"
        case .multiplicar: "Multiplicar"
        }
    }
}

extension UTType {
    /// La carpeta del proyecto, que Archivos enseña como un solo archivo. Se declara en project.yml.
    static let showDeMapiko = UTType(exportedAs: "mx.entropy.mapiko.show")
}

/// Un video recién importado que el iPad no va a reproducir con soltura, y por qué.
struct VideoConAvisos: Equatable {
    let nombre: String
    let avisos: [AvisoDeVideo]

    var convertible: Bool { avisos.contains { $0.seArreglaConvirtiendo } }
}

/// Un error con un texto propio, para enseñarlo tal cual.
nonisolated struct Falla: LocalizedError {
    let errorDescription: String?

    init(_ texto: String) {
        errorDescription = texto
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
    /// Un video recién importado con avisos, para preguntar si se convierte.
    var videoConAvisos: VideoConAvisos?
    /// El video que se está convirtiendo y cuánto lleva (0 a 1).
    private(set) var conversion: (nombre: String, avance: Double)?
    /// Lo que salió mal en algo que corre por su cuenta (una conversión), para avisarlo en el panel.
    var falla: String?
    /// Las versiones guardadas del mapeo, la más nueva primero.
    private(set) var versiones: [URL] = []
    /// La resolución del proyector conectado, para escalar un show que llega de otro lado.
    @ObservationIgnored private var pantalla: CGSize?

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
    static var carpetaDeVersiones: URL { carpeta.appending(path: "versiones", directoryHint: .isDirectory) }
    /// Al abrir otro show, el de ahora se pasa aquí entero, para no perder nada.
    static var carpetaDeAnteriores: URL { URL.documentsDirectory.appending(path: "Anteriores", directoryHint: .isDirectory) }

    private init() {
        var m = Mapeo(lienzo: Punto(1920, 1080))
        m.nueva(.cuadro)
        mapeo = m
        Self.mudarDeLaVersionAnterior()
        cargar()
        // Al abrir la app queda una versión de cómo estaba todo, para poder volver a ella.
        guardarVersion(siCambio: true)
    }

    /// Lee todo de la carpeta del proyecto. Si no hay mapeo.json, o no se entiende, se queda el mapeo de ahora.
    private func cargar() {
        if let datos = try? Data(contentsOf: Self.archivo) {
            do {
                let g = try JSONDecoder().decode(Guardado.self, from: datos)
                mapeo = g.mapeo
                salida = g.salida
                fondoOpacidad = g.fondoOpacidad ?? 0.6
            } catch {
                registro.error("mapeo.json ilegible, se empieza de cero: \(error.localizedDescription, privacy: .public)")
            }
        }
        seleccion = mapeo.capas.last.map { Toque($0.id) }
        fondo = UIImage(contentsOfFile: Self.archivoDeFondo.path(percentEncoded: false))
        leerMedios()
        leerVersiones()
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

    /// Para el deslizador del panel: la opacidad de la superficie elegida, un solo paso de deshacer por arrastre.
    var opacidadElegida: Double {
        get { elegida?.opacidad ?? 1 }
        set {
            guard let id = seleccion?.id else { return }
            let o = min(max(newValue, 0), 1)
            cambiar(clave: "opacidad \(id)") { m in
                if let i = m.indice(id) { m.capas[i].opacidad = o }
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
        pantalla = pixeles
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
        if case .video(let nombre) = contenido {
            Task { await revisar(nombre) }
        }
    }

    // MARK: Revisión y conversión de videos

    /// Si el video tiene algo que estorba para reproducirlo con soltura, se pregunta si se convierte.
    func revisar(_ nombre: String) async {
        let avisos = await Self.avisos(de: Self.carpetaDeMedios.appending(path: nombre))
        if !avisos.isEmpty { videoConAvisos = VideoConAvisos(nombre: nombre, avisos: avisos) }
    }

    /// Lee del archivo el códec, el tamaño y los cuadros por segundo; la regla está en MapikoCore.
    private nonisolated static func avisos(de url: URL) async -> [AvisoDeVideo] {
        let asset = AVURLAsset(url: url)
        do {
            let legible = try await asset.load(.isPlayable)
            guard let pista = try await asset.loadTracks(withMediaType: .video).first else { return [.noSeAbre] }
            let (tam, cuadros, formatos) = try await pista.load(.naturalSize, .nominalFrameRate, .formatDescriptions)
            let codec = formatos.first.map { fourCC(CMFormatDescriptionGetMediaSubType($0)) }
            return revisarVideo(codec: codec, ancho: Int(abs(tam.width)), alto: Int(abs(tam.height)),
                                cuadros: Double(cuadros), legible: legible)
        } catch {
            return [.noSeAbre]
        }
    }

    private nonisolated static func fourCC(_ n: FourCharCode) -> String {
        String(decoding: [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: n >> $0) }, as: UTF8.self)
    }

    /// Convierte el video a HEVC del tamaño del proyector (Full HD, o 4K si el proyector es más grande), y las
    /// superficies que lo usaban pasan al convertido. La copia original dentro del proyecto se borra; el archivo
    /// de donde se importó no se toca.
    func convertir(_ nombre: String) {
        guard conversion == nil else { return }
        let origen = Self.carpetaDeMedios.appending(path: nombre)
        let nuevo = (nombre as NSString).deletingPathExtension + " HEVC.mp4"
        let destino = Self.carpetaDeMedios.appending(path: nuevo)
        let preset = mapeo.lienzo.x * mapeo.lienzo.y <= 1920 * 1080
            ? AVAssetExportPresetHEVC1920x1080 : AVAssetExportPresetHEVC3840x2160
        conversion = (nombre, 0)
        Task {
            defer { conversion = nil }
            do {
                guard let sesion = AVAssetExportSession(asset: AVURLAsset(url: origen), presetName: preset) else {
                    throw Falla("Este iPad no tiene cómo convertirlo.")
                }
                try? FileManager.default.removeItem(at: destino)
                let vigia = Task { @MainActor in
                    for await estado in sesion.states(updateInterval: 0.5) {
                        if case .exporting(let p) = estado { conversion?.avance = p.fractionCompleted }
                    }
                }
                defer { vigia.cancel() }
                try await sesion.export(to: destino, as: .mp4)
                try FileManager.default.removeItem(at: origen)
                revision += 1
                leerMedios()
                // No es un paso de deshacer: deshacerlo apuntaría al archivo que ya no existe.
                mapeo.capas = mapeo.capas.map { c in
                    var c = c
                    if c.contenido == .video(nombre) { c.contenido = .video(nuevo) }
                    return c
                }
                guardar()
            } catch {
                try? FileManager.default.removeItem(at: destino)
                falla = "No se pudo convertir \(nombre): \(error.localizedDescription)"
            }
        }
    }

    // MARK: Versiones

    private static let formatoDeFecha: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        return f
    }()

    /// Guarda el mapeo como está en versiones/, con la fecha de nombre. Con `siCambio`, solo si es distinto de
    /// la última versión. Se quedan las 40 más nuevas.
    func guardarVersion(siCambio: Bool = false) {
        if siCambio, let ultima = versiones.first, Self.leerVersion(ultima) == mapeo { return }
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: Self.carpetaDeVersiones, withIntermediateDirectories: true)
            let g = Guardado(formato: 1, mapeo: mapeo, salida: salida, fondoOpacidad: fondoOpacidad)
            let nombre = Self.formatoDeFecha.string(from: .now) + ".json"
            try JSONEncoder().encode(g).write(to: Self.carpetaDeVersiones.appending(path: nombre), options: .atomic)
        } catch {
            registro.error("no se pudo guardar la versión: \(error.localizedDescription, privacy: .public)")
        }
        leerVersiones()
        guard versiones.count > 40 else { return }
        for vieja in versiones.dropFirst(40) { try? fm.removeItem(at: vieja) }
        leerVersiones()
    }

    /// Vuelve al mapeo de esa versión, escalado al proyector de ahora. Es un paso de deshacer como cualquier otro.
    func volverA(_ version: URL) {
        guard var v = Self.leerVersion(version) else {
            falla = "No se pudo leer esa versión."
            return
        }
        v.escalar(a: mapeo.lienzo)
        cambiar { $0 = v }
    }

    /// Cuándo se guardó una versión, para el menú.
    func fecha(de version: URL) -> String {
        guard let d = Self.formatoDeFecha.date(from: version.deletingPathExtension().lastPathComponent) else {
            return version.lastPathComponent
        }
        return d.formatted(date: .abbreviated, time: .shortened)
    }

    private static func leerVersion(_ url: URL) -> Mapeo? {
        guard let datos = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Guardado.self, from: datos).mapeo
    }

    private func leerVersiones() {
        let urls = (try? FileManager.default.contentsOfDirectory(at: Self.carpetaDeVersiones, includingPropertiesForKeys: nil)) ?? []
        versiones = urls.filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    // MARK: Paquete de show

    /// Abre un show copiado de otro lado (un .mapiko de Archivos o del SSD). El de ahora no se borra: se pasa
    /// entero a Documentos/Anteriores, de donde se recupera con la app Archivos.
    func abrirShow(_ url: URL) throws {
        let acceso = url.startAccessingSecurityScopedResource()
        defer { if acceso { url.stopAccessingSecurityScopedResource() } }
        guard url.standardizedFileURL != Self.carpeta.standardizedFileURL else { return }
        // Primero se revisa que se entienda y se copia entero; hasta entonces el de ahora no se toca.
        guard let datos = try? Data(contentsOf: url.appending(path: "mapeo.json")),
              (try? JSONDecoder().decode(Guardado.self, from: datos)) != nil
        else { throw Falla("Eso no es un show de Mapiko, o es de una versión más nueva de la app.") }
        let fm = FileManager.default
        let entrando = URL.documentsDirectory.appending(path: ".entrando.mapiko", directoryHint: .isDirectory)
        try? fm.removeItem(at: entrando)
        try fm.copyItem(at: url, to: entrando)
        try fm.createDirectory(at: Self.carpetaDeAnteriores, withIntermediateDirectories: true)
        let anterior = Self.carpetaDeAnteriores.appending(path: "Proyecto \(Self.formatoDeFecha.string(from: .now)).mapiko")
        try fm.moveItem(at: Self.carpeta, to: anterior)
        try fm.moveItem(at: entrando, to: Self.carpeta)
        historial = Historial()
        grupo = nil
        puedeDeshacer = false
        puedeRehacer = false
        revision += 1
        cargar()
        if let pantalla { ajustarLienzo(pantalla) }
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
