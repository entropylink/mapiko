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
        case .shader(let ruta): nombreDeShader(ruta)
        }
    }
}

/// El nombre de un shader para enseñarlo: el de su .fs, sin la extensión.
func nombreDeShader(_ ruta: String) -> String {
    ((ruta as NSString).lastPathComponent as NSString).deletingPathExtension
}

/// Un shader guardado en la carpeta de medios del proyecto.
struct ShaderDelProyecto: Hashable {
    /// La ruta de su .fs dentro de la carpeta de medios.
    let ruta: String
    /// Es un Surface FX o un filtro ISF: va encima de otro contenido.
    let efecto: Bool

    var nombre: String { nombreDeShader(ruta) }
}

/// Un shader que trae la app: los ejemplos de Mapiko (un .fs suelto) y los Materials de fábrica de MadMapper
/// (una carpeta cada uno).
struct ShaderIncluido: Hashable {
    let nombre: String
    let fs: URL
    /// La carpeta entera, si el shader viene con más archivos.
    let carpeta: URL?
    let efecto: Bool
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
    /// Los archivos de audio de la carpeta de medios, para las pistas de audio de la timeline.
    private(set) var audios: [String] = []
    /// Los shaders del proyecto, en medios/shaders/<nombre>/, cada uno con sus .vs, .glsl e imágenes.
    private(set) var shaders: [ShaderDelProyecto] = []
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
    @ObservationIgnored private var guardadoPendiente: Task<Void, Never>?

    /// Los cues, el MIDI y en qué cue va el show (show.json).
    private(set) var show = Show()
    /// Todo en negro, sin tocar el mapeo.
    var apagon = false
    /// El proyector se queda con el último cuadro.
    var congelado = false
    /// "Aprender MIDI": tocar un control del show lo elige, y el siguiente control MIDI que se mueva queda asignado.
    var aprendiendoMIDI = false
    /// El control del show que espera su control MIDI.
    var porAprender: AccionMIDI?
    /// El oscilador que espera que se toque su destino (una opacidad o un control de shader).
    var destinoDe: Int?
    /// Los controles se vuelven botones para elegirlos: al aprender MIDI o al elegir el destino de un oscilador.
    var eligiendoControl: Bool { aprendiendoMIDI || destinoDe != nil }
    /// El fundido en curso: cómo se veía cada superficie al empezar, cuándo empezó y cuántos segundos dura.
    @ObservationIgnored private var transicion: (desde: [Int: EstadoDeCapa], inicio: CFTimeInterval, duracion: Double)?
    /// Cuándo se entró al cue actual, para pasar solo al siguiente.
    @ObservationIgnored private(set) var entradaAlCue = CACurrentMediaTime()
    @ObservationIgnored private var despachador = DespachadorMIDI()
    @ObservationIgnored private var guardadoFallando = false
    /// La aguja de la timeline abierta: en qué segundo iba a qué hora. Reproduciendo, corre desde ahí.
    private var ancla = (t: 0.0, hora: CACurrentMediaTime())
    private(set) var reproduciendo = false
    /// Con "Grabar", cada cambio de opacidad o de una entrada del shader pone un keyframe en la aguja.
    var grabando = false
    /// En qué tiempo iba el tempo a qué hora; de ahí corre a `show.tempo` tiempos por minuto.
    @ObservationIgnored private var compas = (pulso: 0.0, hora: CACurrentMediaTime())
    @ObservationIgnored private var tap = TapTempo()
    @ObservationIgnored private var reloj = RelojMIDI()
    @ObservationIgnored private var pulsosDelReloj = 0
    @ObservationIgnored private var ultimoPulso = 0.0
    /// El controlador que manda el reloj MIDI, mientras lo manda: el tempo es el suyo.
    private(set) var relojDe: String?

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
    static var archivoDelShow: URL { carpeta.appending(path: "show.json") }
    static var carpetaDeMedios: URL { carpeta.appending(path: "medios", directoryHint: .isDirectory) }
    static var carpetaDeShaders: URL { carpetaDeMedios.appending(path: "shaders", directoryHint: .isDirectory) }
    /// Los shaders que trae la app. Se leen la primera vez que se piden.
    static var incluidos: [ShaderIncluido] {
        if let l = listaDeIncluidos { return l }
        let l = leerIncluidos()
        listaDeIncluidos = l
        return l
    }

    private static var listaDeIncluidos: [ShaderIncluido]?

    private static func leerIncluidos() -> [ShaderIncluido] {
        let fm = FileManager.default
        func lista(_ c: URL?) -> [String] {
            (c.flatMap { try? fm.contentsOfDirectory(atPath: $0.path(percentEncoded: false)) } ?? []).sorted()
        }
        func efecto(_ fs: URL) -> Bool {
            (try? analizarISF(MotorISF.leer(fs)))?.entradaDeEfecto != nil
        }
        var r: [ShaderIncluido] = []
        let ejemplos = Bundle.main.url(forResource: "Ejemplos", withExtension: nil, subdirectory: "Shaders")
        for n in lista(ejemplos) where n.hasSuffix(".fs") {
            guard let fs = ejemplos?.appending(path: n) else { continue }
            r.append(ShaderIncluido(nombre: nombreDeShader(n), fs: fs, carpeta: nil, efecto: efecto(fs)))
        }
        let madmapper = Bundle.main.url(forResource: "MadMapper", withExtension: nil, subdirectory: "Shaders")
        for n in lista(madmapper) {
            guard let carpeta = madmapper?.appending(path: n, directoryHint: .isDirectory),
                  let fs = lista(carpeta).first(where: { $0.lowercased().hasSuffix(".fs") }) else { continue }
            r.append(ShaderIncluido(nombre: n, fs: carpeta.appending(path: fs), carpeta: carpeta, efecto: efecto(carpeta.appending(path: fs))))
        }
        return r
    }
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
        // Los cues con duración pasan solos al siguiente.
        Task { [self] in
            while true {
                try? await Task.sleep(for: .milliseconds(100))
                avanzarSolo()
            }
        }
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
        // El mapeo ya quedó como el último cue: el show se reanuda donde iba, en modo show si estaba en él.
        show = Show()
        if let datos = try? Data(contentsOf: Self.archivoDelShow) {
            do {
                show = try JSONDecoder().decode(Show.self, from: datos)
            } catch {
                registro.error("show.json ilegible, se empieza sin cues: \(error.localizedDescription, privacy: .public)")
            }
        }
        transicion = nil
        apagon = false
        congelado = false
        entradaAlCue = CACurrentMediaTime()
        // La timeline abierta vuelve detenida donde iba.
        ancla = (show.posicion, CACurrentMediaTime())
        reproduciendo = false
        grabando = false
        sonar()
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
        guardadoPendiente?.cancel()
        guardadoPendiente = nil
        do {
            let g = Guardado(formato: 1, mapeo: mapeo, salida: salida, fondoOpacidad: fondoOpacidad)
            try JSONEncoder().encode(g).write(to: Self.archivo, options: .atomic)
            guardadoFallando = false
        } catch {
            registro.error("no se pudo guardar: \(error.localizedDescription, privacy: .public)")
            avisarQueNoGuardo(error)
        }
    }

    /// Una vez por racha: si no se puede guardar (casi siempre, el iPad lleno), se avisa en el panel y en la
    /// bitácora. Lo guardado antes sigue intacto: se escribe aparte y se cambia de un golpe.
    private func avisarQueNoGuardo(_ error: any Error) {
        guard !guardadoFallando else { return }
        guardadoFallando = true
        let libre = Bitacora.espacioLibre().map(Bitacora.megas) ?? "?"
        falla = "No se pudo guardar (quedan \(libre) libres en el iPad). Lo último que cambiaste se pierde si la app se cierra. \(error.localizedDescription)"
        Bitacora.compartido.anotar("No se pudo guardar: \(error.localizedDescription) Espacio libre: \(libre).")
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
        grabar(antes, nuevo)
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
                if let p = s.punto, c.superficie.posicion(p) == nil {
                    seleccion = Toque(s.id)
                }
            } else {
                seleccion = nil
            }
        }
        guardarPronto()
    }

    /// Varios cambios seguidos (un deslizador que se arrastra) se guardan una sola vez, un tercio de segundo
    /// después del último: escribir el proyecto en cada movimiento trababa los deslizadores. Al irse la app
    /// al fondo se guarda en ese momento (ver Aplicacion.swift).
    private func guardarPronto() {
        guardadoPendiente?.cancel()
        guardadoPendiente = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            self?.guardar()
        }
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
        // Un audio no es contenido de una superficie: va a las pistas de audio de la timeline.
        guard !Self.esAudio(destino.lastPathComponent) else { return }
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
        let fm = FileManager.default
        let nombres = (try? fm.contentsOfDirectory(atPath: Self.carpetaDeMedios.path(percentEncoded: false))) ?? []
        let archivos = nombres.filter { n in
            var carpeta: ObjCBool = false
            fm.fileExists(atPath: Self.carpetaDeMedios.appending(path: n).path(percentEncoded: false), isDirectory: &carpeta)
            return !n.hasPrefix(".") && !carpeta.boolValue
        }.sorted()
        medios = archivos.filter { !Self.esAudio($0) }.map(Self.contenido(de:))
        audios = archivos.filter(Self.esAudio)
        var lista: [ShaderDelProyecto] = []
        for carpeta in ((try? fm.contentsOfDirectory(atPath: Self.carpetaDeShaders.path(percentEncoded: false))) ?? []).sorted() {
            let dentro = (try? fm.contentsOfDirectory(atPath: Self.carpetaDeShaders.appending(path: carpeta).path(percentEncoded: false))) ?? []
            for fs in dentro.filter({ $0.lowercased().hasSuffix(".fs") }).sorted() {
                let ruta = "shaders/\(carpeta)/\(fs)"
                let isf = try? analizarISF(MotorISF.leer(Self.carpetaDeMedios.appending(path: ruta)))
                lista.append(ShaderDelProyecto(ruta: ruta, efecto: isf?.entradaDeEfecto != nil))
            }
        }
        shaders = lista
    }

    // MARK: Shaders

    /// Importa lo elegido en Archivos. Una carpeta es un shader con todo lo suyo (un Material de MadMapper);
    /// si entre los archivos hay un .fs, todos van juntos a la carpeta de ese shader; si no, cada uno es un medio.
    func importar(_ urls: [URL]) throws {
        let fm = FileManager.default
        var carpetas: [URL] = []
        var archivos: [URL] = []
        for u in urls {
            let acceso = u.startAccessingSecurityScopedResource()
            defer { if acceso { u.stopAccessingSecurityScopedResource() } }
            var esCarpeta: ObjCBool = false
            fm.fileExists(atPath: u.path(percentEncoded: false), isDirectory: &esCarpeta)
            if esCarpeta.boolValue { carpetas.append(u) } else { archivos.append(u) }
        }
        var nuevos: [String] = []
        for c in carpetas {
            nuevos += try copiarShader(nombre: c.lastPathComponent, archivos: [c], carpetaEntera: true)
        }
        if let fs = archivos.first(where: { $0.pathExtension.lowercased() == "fs" }) {
            nuevos += try copiarShader(nombre: fs.deletingPathExtension().lastPathComponent, archivos: archivos, carpetaEntera: false)
        } else {
            for a in archivos { try importar(a) }
        }
        guard let primero = nuevos.first else { return }
        revision += 1
        leerMedios()
        // De una carpeta con varios .fs se pone el que se llama como ella.
        let elegido = nuevos.first { r in
            nombreDeShader(r) == ((r as NSString).deletingLastPathComponent as NSString).lastPathComponent
        } ?? primero
        ponerShader(elegido)
    }

    /// Copia un shader de los que trae la app al proyecto, para que viaje con el show, y lo pone.
    func ponerIncluido(_ s: ShaderIncluido) throws {
        let rutas = try copiarShader(nombre: s.nombre, archivos: [s.carpeta ?? s.fs], carpetaEntera: s.carpeta != nil)
        revision += 1
        leerMedios()
        if let r = rutas.first(where: { ($0 as NSString).lastPathComponent == s.fs.lastPathComponent }) ?? rutas.first {
            ponerShader(r)
        }
    }

    /// Pone un shader en la superficie elegida: como contenido, o como efecto si es un Surface FX o un filtro.
    /// Con otro shader, los valores que se habían movido vuelven a su valor por defecto.
    func ponerShader(_ ruta: String) {
        guard let id = seleccion?.id else { return }
        let efecto = shaders.first { $0.ruta == ruta }?.efecto ?? false
        cambiar { m in
            guard let i = m.indice(id) else { return }
            if efecto {
                if m.capas[i].efecto != ruta { (m.capas[i].parametrosDelEfecto, m.capas[i].enlacesDeAudioDelEfecto) = ([:], [:]) }
                m.capas[i].efecto = ruta
            } else {
                if m.capas[i].contenido != .shader(ruta) { (m.capas[i].parametros, m.capas[i].enlacesDeAudio) = ([:], [:]) }
                m.capas[i].contenido = .shader(ruta)
            }
        }
    }

    /// Cambia el valor de una entrada del shader (o del efecto) de una superficie. Arrastrar un control es un
    /// solo paso de deshacer.
    func cambiarParametro(_ id: Int, efecto: Bool, _ nombre: String, _ valor: [Double]) {
        cambiar(clave: "parametro \(id) \(efecto) \(nombre)") { m in
            guard let i = m.indice(id) else { return }
            if efecto { m.capas[i].parametrosDelEfecto[nombre] = valor } else { m.capas[i].parametros[nombre] = valor }
        }
    }

    /// Qué señal del audio mueve una entrada del shader (o del efecto). `nil` vuelve a lo que diga su nombre.
    func enlazarAudio(_ id: Int, efecto: Bool, _ nombre: String, _ s: Senal?) {
        cambiar { m in
            guard let i = m.indice(id) else { return }
            if efecto { m.capas[i].enlacesDeAudioDelEfecto[nombre] = s } else { m.capas[i].enlacesDeAudio[nombre] = s }
        }
    }

    /// Copia los archivos (o la carpeta entera) a medios/shaders/<nombre>/, reemplazando la que había, y
    /// devuelve las rutas de sus .fs.
    private func copiarShader(nombre: String, archivos: [URL], carpetaEntera: Bool) throws -> [String] {
        let fm = FileManager.default
        let destino = Self.carpetaDeShaders.appending(path: nombre, directoryHint: .isDirectory)
        try fm.createDirectory(at: Self.carpetaDeShaders, withIntermediateDirectories: true)
        if fm.fileExists(atPath: destino.path(percentEncoded: false)) { try fm.removeItem(at: destino) }
        if carpetaEntera, let c = archivos.first {
            let acceso = c.startAccessingSecurityScopedResource()
            defer { if acceso { c.stopAccessingSecurityScopedResource() } }
            try fm.copyItem(at: c, to: destino)
        } else {
            try fm.createDirectory(at: destino, withIntermediateDirectories: true)
            for a in archivos {
                let acceso = a.startAccessingSecurityScopedResource()
                defer { if acceso { a.stopAccessingSecurityScopedResource() } }
                try fm.copyItem(at: a, to: destino.appending(path: a.lastPathComponent))
            }
        }
        let dentro = try fm.contentsOfDirectory(atPath: destino.path(percentEncoded: false))
        let fs = dentro.filter { $0.lowercased().hasSuffix(".fs") }.sorted()
        guard !fs.isEmpty else {
            try? fm.removeItem(at: destino)
            throw Falla("En \(nombre) no hay ningún archivo .fs: un shader ISF o un Material de MadMapper lleva uno.")
        }
        return fs.map { "shaders/\(nombre)/\($0)" }
    }

    // MARK: Cues y modo show

    /// Todo cambio a los cues pasa por aquí, y se escribe show.json. Al arrastrar algo de la timeline se
    /// escribe solo al soltar (`guardar: false` mientras tanto).
    func cambiarShow(guardar: Bool = true, _ cambio: (inout Show) -> Void) {
        cambio(&show)
        guard guardar else { return }
        do {
            try JSONEncoder().encode(show).write(to: Self.archivoDelShow, options: .atomic)
        } catch {
            registro.error("no se pudo guardar el show: \(error.localizedDescription, privacy: .public)")
            avisarQueNoGuardo(error)
        }
    }

    /// Guarda cómo se ve todo ahora en un cue nuevo, después del actual, y lo deja como actual.
    func guardarCue() {
        cambiarShow { s in
            s.actual = s.capturar(mapeo)
        }
        entradaAlCue = CACurrentMediaTime()
    }

    /// Entra a un cue: pone lo suyo en el mapeo (se puede deshacer, como cualquier cambio) y funde desde lo que
    /// se veía. Si estaba a la mitad de otro fundido, ese se termina de golpe.
    func irA(_ id: Int) {
        guard let cue = show.cues.first(where: { $0.id == id }) else { return }
        let ahora = CACurrentMediaTime()
        let desde = Show.estados(mapeo)
        // Entrar a un cue no es un cambio para grabar en la timeline.
        let g = grabando
        grabando = false
        cambiar { cue.aplicar(a: &$0) }
        grabando = g
        cambiarShow { $0.actual = id }
        Bitacora.compartido.anotar("Cue: \(cue.nombre).")
        transicion = cue.fundido > 0 ? (desde, ahora, cue.fundido) : nil
        entradaAlCue = ahora
    }

    /// Lo que va al proyector en este cuadro: negro, a la mitad de un fundido o el mapeo tal cual, y encima
    /// la timeline abierta en su aguja.
    func mapeoEnPantalla(_ hora: CFTimeInterval) -> Mapeo {
        if apagon {
            var m = mapeo
            m.capas = []
            return m
        }
        var m = mapeo
        if let t = transicion {
            let k = (hora - t.inicio) / t.duracion
            if k >= 1 {
                transicion = nil
            } else {
                m = mapeoEnFundido(mapeo, desde: t.desde, k: k)
            }
        }
        if let tl = timeline { m = tl.aplicar(a: m, en: posicion(hora), cues: show.cues) }
        aplicarOsciladores(&m, hora)
        return m
    }

    /// Lo que hace un botón del show, o un control MIDI con su valor (0 a 1).
    func hacer(_ accion: AccionMIDI, _ valor: Double = 1) {
        switch accion {
        case .go:
            // Con una timeline abierta, GO la reproduce (sigue después de una pausa).
            if timeline != nil {
                if !reproduciendo { reproducir() }
            } else if let s = show.siguienteCue {
                irA(s.id)
            }
        case .anterior:
            if let s = show.cueAnterior { irA(s.id) }
        case .apagon:
            apagon.toggle()
            Bitacora.compartido.anotar(apagon ? "Apagón." : "Se quitó el apagón.")
        case .congelar:
            congelado.toggle()
            Bitacora.compartido.anotar(congelado ? "Congelado." : "Se soltó el congelado.")
        case .cue(let id):
            irA(id)
        case .opacidad(let id):
            cambiar(clave: "opacidad \(id)") { m in
                if let i = m.indice(id) { m.capas[i].opacidad = min(max(valor, 0), 1) }
            }
        case .parametro(let id, let efecto, let nombre, let k):
            guard let c = mapeo.capa(id), let ruta = Self.ruta(c, efecto: efecto),
                  case .success(let isf) = Motor.compartido?.isf.encabezado(ruta, revision: revision),
                  let e = isf.entradas.first(where: { $0.nombre == nombre }),
                  let v = valorMIDI(valor, para: e, componente: k, actual: (efecto ? c.parametrosDelEfecto : c.parametros)[nombre] ?? [])
            else { return }
            cambiarParametro(id, efecto: efecto, nombre, v)
        case .disparo(let id, let efecto, let nombre):
            guard let c = mapeo.capa(id), let ruta = Self.ruta(c, efecto: efecto) else { return }
            Motor.compartido?.isf.disparar(MotorISF.clave(id, efecto: efecto, ruta: ruta), nombre)
        case .reproducir:
            if timeline != nil { reproduciendo ? pausar() : reproducir() }
        case .alPrincipio:
            buscar(0)
        case .grabar:
            if timeline != nil { grabando.toggle() }
        case .marcador(let tid, let id):
            if show.abierta != tid { abrirTimeline(tid) }
            if let m = timeline?.marcadores.first(where: { $0.id == id }) { buscar(m.t) }
        case .tap:
            let ahora = CACurrentMediaTime()
            if let b = tap.golpe(ahora) { ponerTempo(b) }
            // El golpe cae en un tiempo: el tempo se acomoda a él.
            compas = (pulso(ahora).rounded(), ahora)
        case .tempo:
            ponerTempo((40 + 160 * valor).rounded())
        case .oscilador(let id):
            cambiarShow { s in
                if let i = s.osciladores.firstIndex(where: { $0.id == id }) { s.osciladores[i].encendido.toggle() }
            }
        }
    }

    /// El shader del contenido de la superficie, o el de su efecto.
    private static func ruta(_ c: CapaDeMapeo, efecto: Bool) -> String? {
        if efecto { return c.efecto }
        if case .shader(let r) = c.contenido { return r }
        return nil
    }

    /// Un control del show tocado en la pantalla: con "Aprender MIDI" se elige para asignarle un control.
    func tocar(_ accion: AccionMIDI) {
        if eligiendoControl {
            elegir(accion)
        } else {
            hacer(accion)
        }
    }

    /// Un control elegido: es el destino del oscilador que lo espera o, al aprender MIDI, el que espera su
    /// control MIDI.
    func elegir(_ accion: AccionMIDI) {
        guard let o = destinoDe else {
            porAprender = accion
            return
        }
        guard !accion.esBoton, accion != .tempo else { return }
        cambiarShow { s in
            if let i = s.osciladores.firstIndex(where: { $0.id == o }) { s.osciladores[i].destino = accion }
        }
        destinoDe = nil
    }

    /// Lo que llega de un controlador MIDI.
    func recibir(_ e: EventoMIDI) {
        if aprendiendoMIDI, let a = porAprender {
            guard DespachadorMIDI.sirveParaAprender(e) else { return }
            let aparato = show.midiPorAparato ? e.aparato : nil
            cambiarShow { $0.asignar(e.mensaje, aparato: aparato, a: a) }
            porAprender = nil
            // Que el despachador sepa dónde quedó el control, para no dispararlo al soltarlo.
            _ = despachador.acciones(e, [])
            return
        }
        for (accion, valor) in despachador.acciones(e, show.midi) {
            hacer(accion, valor)
        }
    }

    /// Lo que llega del reloj MIDI de un controlador, con la hora en que llegó.
    func recibir(_ t: TiempoMIDI, hora: Double, aparato: String?) {
        switch t {
        case .pulso:
            let de = aparato ?? "un controlador"
            if relojDe != de { relojDe = de }
            ultimoPulso = hora
            pulsosDelReloj += 1
            if let b = reloj.pulso(hora), b != show.tempo { cambiarShow(guardar: false) { $0.tempo = b } }
            // 24 pulsos por tiempo: los osciladores al tempo van pegados al reloj.
            compas = (Double(pulsosDelReloj) / 24, hora)
        case .inicio:
            pulsosDelReloj = 0
            compas = (0, hora)
        case .continuar, .parar:
            break
        }
    }

    // MARK: Tempo y osciladores

    /// En qué tiempo va el tempo a esa hora.
    func pulso(_ hora: CFTimeInterval = CACurrentMediaTime()) -> Double {
        compas.pulso + (hora - compas.hora) * show.tempo / 60
    }

    /// Cambia el tempo sin que los osciladores brinquen.
    func ponerTempo(_ bpm: Double) {
        let ahora = CACurrentMediaTime()
        compas = (pulso(ahora), ahora)
        let b = min(max((bpm * 10).rounded() / 10, 20), 300)
        if b != show.tempo { cambiarShow { $0.tempo = b } }
    }

    func borrarOscilador(_ id: Int) {
        if destinoDe == id { destinoDe = nil }
        cambiarShow { s in
            s.osciladores.removeAll { $0.id == id }
            s.midi.removeAll { $0.accion == .oscilador(id) }
        }
    }

    /// Cada oscilador encendido pone su valor en su destino, como una perilla, sin tocar el mapeo guardado.
    private func aplicarOsciladores(_ m: inout Mapeo, _ hora: CFTimeInterval) {
        guard !show.osciladores.isEmpty else { return }
        let p = pulso(hora)
        for o in show.osciladores where o.encendido {
            let v = o.valor(pulso: p, segundos: hora)
            switch o.destino {
            case .opacidad(let id):
                if let i = m.indice(id) { m.capas[i].opacidad = v }
            case .parametro(let id, let efecto, let nombre, let k):
                guard let i = m.indice(id), let ruta = Self.ruta(m.capas[i], efecto: efecto),
                      case .success(let isf) = Motor.compartido?.isf.encabezado(ruta, revision: revision),
                      let e = isf.entradas.first(where: { $0.nombre == nombre }) else { continue }
                let actual = (efecto ? m.capas[i].parametrosDelEfecto : m.capas[i].parametros)[nombre] ?? []
                guard let nuevo = valorMIDI(v, para: e, componente: k, actual: actual) else { continue }
                if efecto { m.capas[i].parametrosDelEfecto[nombre] = nuevo } else { m.capas[i].parametros[nombre] = nuevo }
            default:
                continue
            }
        }
    }

    /// Los segundos que le quedan al cue actual antes de pasar solo al siguiente, si tiene duración.
    func restante(_ hora: CFTimeInterval) -> Double? {
        guard let a = show.actual, let d = show.cues.first(where: { $0.id == a })?.duracion, show.siguienteCue != nil else {
            return nil
        }
        return max(d - (hora - entradaAlCue), 0)
    }

    /// La timeline corre aunque el proyector esté congelado, como en MadMapper. Los cues con duración pasan
    /// solos solo en modo show, y no con el proyector congelado.
    private func avanzarSolo() {
        let ahora = CACurrentMediaTime()
        // Si el reloj MIDI se detiene, el tempo se queda en el último y se guarda.
        if relojDe != nil, ahora - ultimoPulso > 1 {
            relojDe = nil
            cambiarShow { _ in }
        }
        if reproduciendo, let tl = timeline {
            let r = tl.avanzar(desde: ancla.t, ahora - ancla.hora)
            ancla = (r.t, ahora)
            if !r.sigue { reproduciendo = false }
            sonar()
            if let m = r.marcador { Bitacora.compartido.anotar("Timeline \(tl.nombre), marcador \(m.nombre).") }
            if !r.sigue {
                cambiarShow { $0.posicion = r.t }
                Bitacora.compartido.anotar("Timeline \(tl.nombre) detenida en \(Self.tiempo(r.t)).")
            }
        }
        // Con una timeline abierta, ella manda los cues.
        guard show.modoShow, !congelado, timeline == nil, let r = restante(ahora), r <= 0 else { return }
        hacer(.go)
    }

    // MARK: Timeline

    /// La timeline abierta, si hay.
    var timeline: Timeline? {
        show.abierta.flatMap { id in show.timelines.first { $0.id == id } }
    }

    /// El segundo de la timeline abierta a esa hora.
    func posicion(_ hora: CFTimeInterval = CACurrentMediaTime()) -> Double {
        guard reproduciendo, let tl = timeline else { return ancla.t }
        return tl.avanzar(desde: ancla.t, hora - ancla.hora).t
    }

    /// Abre una timeline (o ninguna) detenida al principio. Cerrarla deja el proyector como dicen los cues.
    func abrirTimeline(_ id: Int?) {
        reproduciendo = false
        grabando = false
        ancla = (0, CACurrentMediaTime())
        cambiarShow { s in
            s.abierta = id
            s.posicion = 0
        }
        sonar()
    }

    func nuevaTimeline() {
        var id = 0
        cambiarShow { id = $0.nuevaTimeline() }
        abrirTimeline(id)
    }

    func borrarTimeline(_ id: Int) {
        if show.abierta == id { abrirTimeline(nil) }
        cambiarShow { s in
            s.timelines.removeAll { $0.id == id }
            s.midi.removeAll { a in
                if case .marcador(let t, _) = a.accion { return t == id }
                return false
            }
        }
    }

    /// Cambia la timeline abierta.
    func cambiarTimeline(guardar: Bool = true, _ cambio: (inout Timeline) -> Void) {
        cambiarShow(guardar: guardar) { s in
            if let id = s.abierta, let i = s.indice(timeline: id) { cambio(&s.timelines[i]) }
        }
    }

    /// Al final, vuelve a empezar.
    func reproducir() {
        guard let tl = timeline else { return }
        var t = posicion()
        if t >= tl.duracion { t = 0 }
        ancla = (t, CACurrentMediaTime())
        reproduciendo = true
        sonar()
        Bitacora.compartido.anotar("Timeline \(tl.nombre) reproduce desde \(Self.tiempo(t)).")
    }

    func pausar() {
        ancla = (posicion(), CACurrentMediaTime())
        reproduciendo = false
        sonar()
        cambiarShow { $0.posicion = ancla.t }
    }

    /// Mueve la aguja. Al arrastrarla se guarda la posición solo al soltar.
    func buscar(_ t: Double, guardar: Bool = true) {
        let t = min(max(t, 0), timeline?.duracion ?? 0)
        ancla = (t, CACurrentMediaTime())
        sonar()
        if guardar { cambiarShow { $0.posicion = t } }
    }

    /// El audio de la timeline va con la aguja.
    private func sonar() {
        ReproductorDeAudio.compartido.sincronizar(timeline, en: posicion(), reproduciendo: reproduciendo)
    }

    /// Pone el archivo de audio en la aguja de la timeline abierta.
    func ponerAudio(_ nombre: String) {
        guard let d = ReproductorDeAudio.duracion(Self.carpetaDeMedios.appending(path: nombre)) else {
            falla = "No se pudo leer el audio \(nombre)."
            return
        }
        let t = posicion()
        cambiarTimeline { _ = $0.agregarAudio(nombre, duracion: d, en: t) }
    }

    /// Con "Grabar": lo que cambió de opacidad o de las entradas de los shaders queda como keyframe en la
    /// aguja. Si la pista es nueva y la aguja no está al principio, se pone también el valor de antes en el
    /// segundo 0, para que el cambio empiece ahí y no desde el principio.
    private func grabar(_ antes: Mapeo, _ despues: Mapeo) {
        guard grabando, timeline != nil else { return }
        let t = posicion()
        cambiarTimeline { tl in
            func poner(_ d: Destino, _ previo: Double?, _ v: Double) {
                if t > 0, let previo, !tl.pistas.contains(where: { $0.destino == d }) { tl.grabar(d, previo, en: 0) }
                tl.grabar(d, v, en: t)
            }
            func componentes(_ a: [String: [Double]], _ b: [String: [Double]], _ destino: (String, Int) -> Destino) {
                for (n, v) in b where v != a[n] {
                    for (k, x) in v.enumerated() {
                        let previo = a[n].flatMap { $0.indices.contains(k) ? $0[k] : nil }
                        if previo != x { poner(destino(n, k), previo, x) }
                    }
                }
            }
            for c in despues.capas {
                guard let a = antes.capa(c.id) else { continue }
                if c.opacidad != a.opacidad { poner(.opacidad(capa: c.id), a.opacidad, c.opacidad) }
                componentes(a.parametros, c.parametros) { .parametro(capa: c.id, nombre: $0, componente: $1) }
                componentes(a.parametrosDelEfecto, c.parametrosDelEfecto) { .efecto(capa: c.id, nombre: $0, componente: $1) }
            }
        }
    }

    /// "1:05.3"
    static func tiempo(_ t: Double) -> String {
        let d = Int((max(t, 0) * 10).rounded(.down))
        return "\(d / 600):" + String(format: "%02d.%d", d / 10 % 60, d % 10)
    }

    private static func esAudio(_ nombre: String) -> Bool {
        UTType(filenameExtension: (nombre as NSString).pathExtension)?.conforms(to: .audio) == true
    }

    private static func contenido(de nombre: String) -> Contenido {
        let ext = (nombre as NSString).pathExtension
        return UTType(filenameExtension: ext)?.conforms(to: .audiovisualContent) == true ? .video(nombre) : .imagen(nombre)
    }
}
