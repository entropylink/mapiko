// El estado de la app: el mapeo (varias superficies, ver MapikoCore/Mapeo.swift), qué está elegido,
// qué sale por el proyector, y deshacer. Todo vive en la carpeta Documentos/Proyecto.mapiko, que se ve en
// la app Archivos como un solo archivo: mapeo.json (escritura atómica con cada cambio), medios/ con los
// archivos importados, la foto de fondo y versiones/ con el mapeo como estaba antes. Esa misma carpeta es el
// paquete de show que se copia al SSD o a otro iPad.
import AVFoundation
import Compression
import CryptoKit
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
        case .patron: "Test pattern"
        case .mapeo: "Mapping"
        }
    }
}

extension Contenido {
    var nombre: String {
        switch self {
        case .nada: "Empty"
        case .alineacion: "Alignment grid"
        case .blanco: "White"
        case .generador(let g): g.nombre
        case .imagen(let a), .video(let a): a
        case .shader(let ruta): nombreDeShader(ruta)
        case .pintura(let n): n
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
        case .ondas: "Color waves"
        case .franjas: "Stripes"
        case .arcoiris: "Rainbow"
        case .ruido: "Noise"
        case .anillos: "Rings"
        case .respiracion: "Breathing"
        }
    }
}

extension URL {
    /// Donde vive todo lo de Mapiko: Documentos en el iPad (lo que se ve en Archivos); en la Mac, Documentos/Mapiko,
    /// para no regar sus carpetas entre los documentos de la persona.
    static var documentosDeMapiko: URL {
        #if targetEnvironment(macCatalyst)
        URL.documentsDirectory.appending(path: "Mapiko", directoryHint: .isDirectory)
        #else
        URL.documentsDirectory
        #endif
    }
}

extension Ahorro {
    var nombre: String {
        switch self {
        case .ligero: "Light"
        case .fuerte: "Strong"
        case .maximo: "Max"
        }
    }

    /// Lo que hace, para el menú: "½ size · 30 fps".
    var detalle: String {
        let tamano = switch self {
        case .ligero: "½"
        case .fuerte: "⅓"
        case .maximo: "¼"
        }
        return "\(tamano) size · \(cuadros) fps"
    }
}

extension Mezcla {
    var nombre: String {
        switch self {
        case .normal: "Normal"
        case .suma: "Add"
        case .pantalla: "Screen"
        case .multiplicar: "Multiply"
        case .mascara: "Black & White"
        case .mascaraDeColor: "Color (As Is)"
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

/// Una copia de más que se puede borrar: el archivo (o el .fs del shader), su nombre y dónde está.
nonisolated struct Duplicado: Hashable, Sendable {
    let url: URL
    let nombre: String
    let donde: String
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

    /// El mapeo de la escena que se edita. Las demás escenas viven en `escenas`; la editada se copia ahí al guardar.
    private(set) var mapeo: Mapeo
    /// Todas las escenas, cuál está al aire y cuál se edita.
    private(set) var escenas: Escenas
    /// La transición de escena que está corriendo en el proyector: desde cómo se veía la de antes.
    @ObservationIgnored private var cambioDeEscena: (desde: EscenaADibujar, inicio: CFTimeInterval, transicion: Transicion)?
    /// Los shaders guardados en la app (Documentos/Shaders), para cualquier proyecto, hasta que se borran.
    private(set) var biblioteca: [ShaderIncluido] = []
    var salida = ModoDeSalida.mapeo
    /// La superficie elegida y, si hay, su punto elegido (para las flechas).
    var seleccion: Toque? {
        didSet {
            if !seleccionMultiple {
                if !elegidas.isEmpty { elegidas = [] }
            } else if let antes = oldValue, let s = seleccion, antes.id != s.id, elegidas.contains(s.id) {
                // Tocar otra de las elegidas la hace la principal; la que lo era sigue elegida.
                elegidas.remove(s.id)
                elegidas.insert(antes.id)
            }
        }
    }
    /// Con "Select" encendido, tocar superficies en la tira las suma o las quita de la selección.
    var seleccionMultiple = false {
        didSet { if !seleccionMultiple { elegidas = [] } }
    }
    /// Las demás superficies elegidas junto con `seleccion`.
    var elegidas: Set<Int> = []
    /// El efecto (su id) que la galería de efectos está cambiando en la superficie elegida; `nil` agrega uno nuevo.
    var efectoEnGaleria: Int?
    /// Dónde está la mira del editor (pixeles del proyector), para dibujarla también en la proyección. `nil` sin mira.
    @ObservationIgnored var miraEnProyector: Punto?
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
    /// Cómo pega el proyector en la pared: endereza el contenido con Don't Distort en todo el show.
    var pared = Pared()
    /// Un video recién importado con avisos, para preguntar si se convierte.
    var videoConAvisos: VideoConAvisos?
    /// El video que se está convirtiendo y cuánto lleva (0 a 1).
    private(set) var conversion: (nombre: String, avance: Double)?
    /// Un .zip que se está abriendo (en segundo plano) y cuánto lleva.
    private(set) var descomprimiendo: (nombre: String, avance: Double)?
    /// Lo que se está copiando de Archivos, de Fotos o de un SSD; un video grande tarda.
    private(set) var copiando: String?
    /// Lo que salió mal en algo que corre por su cuenta (una conversión), para avisarlo en el panel.
    var falla: String?
    /// Los presets de movimiento guardados: sirven en cualquier show, en cualquier shader con sliders del mismo nombre.
    private(set) var presets: [PresetDeMovimiento] = Proyecto.leerPresets()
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
    @ObservationIgnored private var showPendiente: Task<Void, Never>?
    /// Cuándo se revisó por última vez si algo pasa solo (`avanzarSolo`), y cuándo se guardó la aguja.
    @ObservationIgnored private var ultimaVuelta = CACurrentMediaTime()
    @ObservationIgnored private var ultimaPosicion = CACurrentMediaTime()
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
        /// El de la escena editada (un proyecto de antes de las escenas solo tiene este).
        var mapeo: Mapeo
        var escenas: Escenas?
        var salida: ModoDeSalida
        var fondoOpacidad: Double?
        var pared: Pared?
    }

    static var carpeta: URL { URL.documentosDeMapiko.appending(path: "Proyecto.mapiko", directoryHint: .isDirectory) }
    static var archivo: URL { carpeta.appending(path: "mapeo.json") }
    static var archivoDelShow: URL { carpeta.appending(path: "show.json") }
    static var carpetaDeMedios: URL { carpeta.appending(path: "medios", directoryHint: .isDirectory) }
    static var carpetaDeShaders: URL { carpetaDeMedios.appending(path: "shaders", directoryHint: .isDirectory) }
    /// La biblioteca de shaders: se ve en Archivos > En mi iPad > Mapiko > Shaders.
    static var carpetaDeBiblioteca: URL { URL.documentosDeMapiko.appending(path: "Shaders", directoryHint: .isDirectory) }
    /// El efecto que trae la app para tocar un video: además de su imagen, su Speed y su Scratch mueven el
    /// reproductor (ver `Motor.rapidezDeVideoLook`).
    static let archivoDeVideoLook = "Video Look.fs"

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
        if let madmapper = Bundle.main.url(forResource: "MadMapper", withExtension: nil, subdirectory: "Shaders") {
            r += carpetasDeShaders(en: madmapper)
        }
        return r
    }

    /// Las subcarpetas con un .fs adentro, si `c` no trae uno propio: una carpeta de Materials. Vacío si `c` es
    /// un solo shader.
    private static func carpetaDeMateriales(_ c: URL) -> [URL] {
        let fm = FileManager.default
        let dentro = ((try? fm.contentsOfDirectory(atPath: c.path(percentEncoded: false))) ?? []).sorted()
        guard !dentro.contains(where: { $0.lowercased().hasSuffix(".fs") }) else { return [] }
        return dentro.filter { !$0.hasPrefix(".") }.map { c.appending(path: $0, directoryHint: .isDirectory) }.filter { sub in
            ((try? fm.contentsOfDirectory(atPath: sub.path(percentEncoded: false))) ?? []).contains { $0.lowercased().hasSuffix(".fs") }
        }
    }

    /// Cada carpeta con un .fs adentro es un shader (un Material de MadMapper, o uno de la biblioteca). Una
    /// carpeta de Materials dejada entera en la biblioteca también cuenta: cada subcarpeta es uno.
    private static func carpetasDeShaders(en raiz: URL) -> [ShaderIncluido] {
        let fm = FileManager.default
        func lista(_ c: URL) -> [String] {
            ((try? fm.contentsOfDirectory(atPath: c.path(percentEncoded: false))) ?? []).sorted()
        }
        var r: [ShaderIncluido] = []
        var carpetas: [URL] = []
        for n in lista(raiz) where !n.hasPrefix(".") {
            let c = raiz.appending(path: n, directoryHint: .isDirectory)
            let subcarpetas = carpetaDeMateriales(c)
            carpetas += subcarpetas.isEmpty ? [c] : subcarpetas
        }
        for carpeta in carpetas {
            let n = carpeta.lastPathComponent
            let dentro = lista(carpeta)
            // El .fs que se llama como la carpeta, o el primero.
            guard let fs = dentro.first(where: { $0.lowercased() == n.lowercased() + ".fs" })
                    ?? dentro.first(where: { $0.lowercased().hasSuffix(".fs") }) else { continue }
            let url = carpeta.appending(path: fs)
            let efecto = (try? analizarISF(MotorISF.leer(url)))?.entradaDeEfecto != nil
            r.append(ShaderIncluido(nombre: n, fs: url, carpeta: carpeta, efecto: efecto))
        }
        return r
    }
    static var archivoDeFondo: URL { carpeta.appending(path: "fondo.jpg") }
    static var carpetaDeVersiones: URL { carpeta.appending(path: "versiones", directoryHint: .isDirectory) }
    /// Al abrir otro show, el de ahora se pasa aquí entero, para no perder nada.
    static var carpetaDeAnteriores: URL { URL.documentosDeMapiko.appending(path: "Anteriores", directoryHint: .isDirectory) }

    private init() {
        var m = Mapeo(lienzo: Punto(1920, 1080))
        // El primer show sale con la rejilla, para ver de entrada que el proyector responde.
        m.nueva(.cuadro, contenido: .alineacion)
        mapeo = m
        escenas = Escenas(primera: m)
        Self.mudarDeLaVersionAnterior()
        cargar()
        llenarBiblioteca()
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
                escenas = g.escenas ?? Escenas(primera: g.mapeo)
                salida = g.salida
                fondoOpacidad = g.fondoOpacidad ?? 0.6
                pared = g.pared ?? Pared()
            } catch {
                registro.error("mapeo.json ilegible, se empieza de cero: \(error.localizedDescription, privacy: .public)")
                apartarIlegible(Self.archivo)
            }
        }
        // El mapeo ya quedó como el último cue: el show se reanuda donde iba, en modo show si estaba en él.
        show = Show()
        if let datos = try? Data(contentsOf: Self.archivoDelShow) {
            do {
                show = try JSONDecoder().decode(Show.self, from: datos)
            } catch {
                registro.error("show.json ilegible, se empieza sin cues: \(error.localizedDescription, privacy: .public)")
                apartarIlegible(Self.archivoDelShow)
            }
        }
        // En modo show, los cues y la timeline mueven la escena editada: tiene que ser la que está al aire.
        escenas.guardar(mapeo, en: escenas.editada)
        if show.modoShow { escenas.editada = escenas.alAire }
        mapeo = escenas.paraEditar(escenas.editada) ?? mapeo
        transicion = nil
        cambioDeEscena = nil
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
        if actualizarIncluidos() { revision += 1 }
        leerMedios()
        leerVersiones()
    }

    /// Lo que no se entiende se guarda aparte antes de que el siguiente guardado lo pise, y se avisa.
    private func apartarIlegible(_ url: URL) {
        let copia = "\(url.deletingPathExtension().lastPathComponent) unreadable \(Self.formatoDeFecha.string(from: .now)).json"
        try? FileManager.default.copyItem(at: url, to: url.deletingLastPathComponent().appending(path: copia))
        Task { falla = "Couldn't read \(url.lastPathComponent) of this show. A copy stays inside the show as \(copia)." }
    }

    /// Los shaders de la app que el show trae copiados se ponen al día con los de esta versión, para que un slider
    /// nuevo (el Scratch de Video Look) o un arreglo (la transparencia de los de cámara) llegue también a los shows
    /// de antes. Solo los de Mapiko ("CREDIT": "Mapiko"): uno ajeno que se llame igual no se toca. Los valores que
    /// se habían movido se quedan. Dice si cambió alguno.
    private func actualizarIncluidos() -> Bool {
        let fm = FileManager.default
        var deLaApp: [String: URL] = [:]
        for s in Self.incluidos where s.carpeta == nil { deLaApp[s.fs.lastPathComponent] = s.fs }
        var cambio = false
        for carpeta in (try? fm.contentsOfDirectory(atPath: Self.carpetaDeShaders.path(percentEncoded: false))) ?? [] {
            let dir = Self.carpetaDeShaders.appending(path: carpeta, directoryHint: .isDirectory)
            for fs in (try? fm.contentsOfDirectory(atPath: dir.path(percentEncoded: false))) ?? [] {
                guard let nuevo = deLaApp[fs] else { continue }
                let url = dir.appending(path: fs)
                guard let viejo = try? String(contentsOf: url, encoding: .utf8), viejo.contains("\"CREDIT\": \"Mapiko\""),
                      let actual = try? String(contentsOf: nuevo, encoding: .utf8), actual != viejo,
                      (try? actual.write(to: url, atomically: true, encoding: .utf8)) != nil
                else { continue }
                Miniaturas.compartido.olvidar(url)
                registro.info("Shader de la app puesto al día en el show: \(fs, privacy: .public)")
                cambio = true
            }
        }
        return cambio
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
            let viejo = URL.documentosDeMapiko.appending(path: nombre)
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

    /// Todas las elegidas (la principal y las demás), de abajo hacia arriba.
    var idsElegidos: [Int] {
        mapeo.capas.map(\.id).filter { $0 == seleccion?.id || elegidas.contains($0) }
    }

    /// Suma o quita una superficie de la selección. La que se suma pasa a ser la principal (la del panel).
    func alternarEnSeleccion(_ id: Int) {
        if idsElegidos.contains(id) {
            elegidas.remove(id)
            if seleccion?.id == id {
                let otra = idsElegidos.last { $0 != id }
                if let otra { elegidas.remove(otra) }
                seleccion = otra.map { Toque($0) }
            }
        } else {
            if let s = seleccion { elegidas.insert(s.id) }
            seleccion = Toque(id)
        }
    }

    /// A dónde va algo que tarda en llegar (una copia, un shader de Claude): las superficies elegidas al pedirlo.
    struct ParaDonde {
        let escena: Int
        let ids: [Int]
    }

    var paraDonde: ParaDonde { ParaDonde(escena: escenas.editada, ids: idsElegidos) }

    /// Las que siguen ahí cuando llega. `nil` si ya se está en otra escena o en modo show: entonces no se pone nada.
    private func siguen(_ d: ParaDonde) -> Set<Int>? {
        guard d.escena == escenas.editada, !show.modoShow else { return nil }
        let ids = Set(d.ids.filter { mapeo.capa($0) != nil })
        return ids.isEmpty ? nil : ids
    }

    /// El mismo cambio en todas las superficies elegidas (las máscaras no, si `conContenido`), en un paso de deshacer.
    /// Con `en`, en esas en lugar de las elegidas.
    func cambiarElegidas(clave: String? = nil, conContenido: Bool = true, en otras: Set<Int>? = nil,
                         _ cambio: (inout CapaDeMapeo) -> Void) {
        let ids = otras ?? Set(idsElegidos)
        cambiar(clave: clave) { m in
            for i in m.capas.indices where ids.contains(m.capas[i].id) && (!conContenido || m.capas[i].superficie.forma != .mascara) {
                cambio(&m.capas[i])
            }
        }
    }

    /// Vincula varias superficies con `fuente` (ver `Mapeo.vincular`). Los loops que movían lo que mostraban antes las
    /// otras se quitan: con lo nuevo, se pelearían con los de `fuente`.
    func vincular(_ ids: Set<Int>, con fuente: Int, unida: Bool) {
        let yaEstaban = Set(mapeo.vinculadas(fuente))
        cambiar { $0.vincular(ids, con: fuente, unida: unida) }
        let nuevas = Set(mapeo.vinculadas(fuente)).subtracting(yaEstaban)
        let sobran = Set(show.osciladores.filter { o in
            guard case .parametro(let id, _, _, _) = o.destino else { return false }
            return nuevas.contains(id)
        }.map(\.id))
        if !sobran.isEmpty { cambiarShow { $0.quitarOsciladores(sobran) } }
        Bitacora.compartido.anotar("Linked \(mapeo.vinculadas(fuente).count) surfaces\(unida ? " as one picture" : "").")
    }

    /// Link directo: vincula las elegidas sin preguntar, con lo que muestra la principal (o, si está vacía, la de más
    /// arriba que muestre algo). Las que ya estaban vinculadas con ella siguen.
    func vincularElegidas() {
        let sirven = mapeo.capas.reversed().filter { idsElegidos.contains($0.id) && $0.superficie.forma != .mascara }
        let conAlgo = sirven.filter { $0.contenido != .nada }
        guard sirven.count > 1, let f = conAlgo.first(where: { $0.id == seleccion?.id }) ?? conAlgo.first ?? sirven.first else { return }
        vincular(Set(sirven.map(\.id) + mapeo.vinculadas(f.id)), con: f.id, unida: f.unida)
    }

    /// Si todas las elegidas ya van vinculadas entre ellas (con una sola, si va vinculada con otras).
    var elegidasVinculadas: Bool {
        guard let c = elegida, c.vinculo != nil else { return false }
        return Set(idsElegidos).isSubset(of: mapeo.vinculadas(c.id))
    }

    /// Para las capturas de la nube: tres cuadros separados con el mismo shader, vinculados.
    func ejemploDeVinculos(unida: Bool) {
        var ids: [Int] = []
        cambiar { m in
            m.capas = []
            for x in [-500.0, 0, 500] {
                ids.append(m.nueva(.cuadro))
                let centro = m.capas[m.capas.count - 1].superficie.pts.reduce(Punto(0, 0), +) / 4
                m.capas[m.capas.count - 1].superficie = m.capas[m.capas.count - 1].superficie
                    .desplazada(m.lienzo / 2 + Punto(x, x / 4) - centro)
            }
        }
        seleccion = Toque(ids[0])
        if let s = Self.incluidos.first(where: { $0.fs.lastPathComponent == "ondas.fs" }) { try? ponerIncluido(s) }
        vincular(Set(ids), con: ids[0], unida: unida)
    }

    /// Para las capturas de la nube: el mismo cuadro chueco dos veces, el de la izquierda estirado y el de la derecha con
    /// Don't Distort, y uno más con candado.
    func ejemploSinDeformar() {
        var ids: [Int] = []
        cambiar { m in
            m.capas = []
            for (x, ajuste) in [(140.0, Ajuste.estirar), (1010, .plano)] {
                ids.append(m.nueva(.cuadro, contenido: .generador(.anillos)))
                let i = m.capas.count - 1
                m.capas[i].superficie.pts = [Punto(0, 0), Punto(770, 130), Punto(690, 560), Punto(60, 700)].map { $0 + Punto(x, 90) }
                m.capas[i].acomodo = Acomodo(ajuste: ajuste)
            }
            ids.append(m.nueva(.cuadro, contenido: .generador(.ondas)))
            m.capas[2].superficie.pts = [Punto(300, 840), Punto(1620, 840), Punto(1620, 1040), Punto(300, 1040)]
            m.capas[2].bloqueada = true
        }
        seleccion = Toque(ids[1])
    }

    /// El loop de un control, esté en esta superficie o en una vinculada con ella.
    func destinoDeLoop(_ id: Int, efecto: Bool, _ nombre: String) -> AccionMIDI {
        let opciones = ([id] + mapeo.vinculadas(id)).map { AccionMIDI.parametro(capa: $0, efecto: efecto, nombre: nombre, componente: 0) }
        return opciones.first { d in show.osciladores.contains { $0.destino == d } } ?? opciones[0]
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
            cambiarElegidas(clave: "opacidad \(id)") { $0.opacidad = o }
        }
    }

    func guardar() {
        guardadoPendiente?.cancel()
        guardadoPendiente = nil
        escenas.guardar(mapeo, en: escenas.editada)
        escribir(Guardado(formato: 1, mapeo: mapeo, escenas: escenas, salida: salida, fondoOpacidad: fondoOpacidad, pared: pared), en: Self.archivo)
    }

    /// Escribe el mapeo y el show y espera a que estén en el disco: al irse la app al fondo, o antes de copiar o
    /// cambiar la carpeta del show.
    func guardarTodo() {
        if reproduciendo { show.posicion = posicion() }
        guardar()
        guardarShow()
        Self.escritura.sync {}
    }

    private func guardarShow() {
        showPendiente?.cancel()
        showPendiente = nil
        escribir(show, en: Self.archivoDelShow)
    }

    /// Se escribe aparte y en orden: en el hilo principal, un show grande tiraba cuadros del proyector.
    private nonisolated static let escritura = DispatchQueue(label: "mx.entropy.mapiko.guardar", qos: .userInitiated)

    private func escribir<T: Encodable & Sendable>(_ v: T, en url: URL) {
        Self.escritura.async {
            var falla: (any Error)?
            do { try JSONEncoder().encode(v).write(to: url, options: .atomic) } catch { falla = error }
            let resultado = falla
            Task { @MainActor in Proyecto.compartido.seGuardo(resultado) }
        }
    }

    private func seGuardo(_ error: (any Error)?) {
        guard let error else {
            guardadoFallando = false
            return
        }
        registro.error("no se pudo guardar: \(error.localizedDescription, privacy: .public)")
        avisarQueNoGuardo(error)
    }

    /// Una vez por racha: si no se puede guardar (casi siempre, el iPad lleno), se avisa en el panel y en la
    /// bitácora. Lo guardado antes sigue intacto: se escribe aparte y se cambia de un golpe.
    private func avisarQueNoGuardo(_ error: any Error) {
        guard !guardadoFallando else { return }
        guardadoFallando = true
        let libre = Bitacora.espacioLibre().map(Bitacora.megas) ?? "?"
        falla = "Couldn't save (\(libre) free on the iPad). Your latest changes will be lost if the app closes. \(error.localizedDescription)"
        Bitacora.compartido.anotar("Couldn't save: \(error.localizedDescription) Free space: \(libre).")
    }

    // MARK: Cambios con deshacer

    /// Todo cambio al mapeo pasa por aquí: guarda el paso para deshacer y escribe el archivo.
    /// Con `clave`, los toques seguidos sobre lo mismo (empujes con las flechas) cuentan como un solo paso.
    func cambiar(clave: String? = nil, _ cambio: (inout Mapeo) -> Void) {
        let antes = mapeo
        var nuevo = mapeo
        cambio(&nuevo)
        guard nuevo != antes else { return }
        // La timeline graba solo lo que se movió; a las vinculadas les llega también al reproducirla.
        let pedido = nuevo
        nuevo.igualarVinculadas(desde: antes)
        let ahora = CACurrentMediaTime()
        if let clave, let g = grupo, g.clave == clave, ahora - g.hora < 1 {
            grupo = (clave, ahora)
        } else {
            historial.registrar(antes)
            grupo = clave.map { (clave: $0, hora: ahora) }
        }
        mapeo = nuevo
        grabar(antes, pedido)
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
        grupo = nil
        mapeo = m
        terminarCambio()
    }

    func rehacer() {
        guard let m = historial.rehacer(mapeo) else { return }
        grupo = nil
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
        if elegidas.contains(where: { mapeo.capa($0) == nil }) { elegidas = elegidas.filter { mapeo.capa($0) != nil } }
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
        guard nuevo != mapeo.lienzo || escenas.lista.contains(where: { $0.mapeo.lienzo != nuevo }) else { return }
        mapeo.escalar(a: nuevo)
        escenas.escalar(a: nuevo)
        guardar()
    }

    /// Copia `origen` junto a `destino` y al final lo cambia de un golpe: si la copia falla (sin espacio, se
    /// desconectó el SSD), lo que había se queda. Copiarlo sobre sí mismo no hace nada.
    private nonisolated static func reemplazar(_ destino: URL, con origen: URL) throws {
        let fm = FileManager.default
        guard origen.resolvingSymlinksInPath().path != destino.resolvingSymlinksInPath().path else { return }
        let temporal = destino.deletingLastPathComponent().appending(path: ".entrando-\(UUID().uuidString)")
        do {
            try fm.copyItem(at: origen, to: temporal)
            if fm.fileExists(atPath: destino.path(percentEncoded: false)) { try fm.removeItem(at: destino) }
            try fm.moveItem(at: temporal, to: destino)
        } catch {
            try? fm.removeItem(at: temporal)
            throw error
        }
    }

    /// Copia el archivo elegido a Documentos/medios y lo pone como contenido de la superficie elegida al pedirlo.
    /// La copia va aparte: un video de varios GB desde un SSD no detiene el proyector.
    func importar(_ url: URL, poner: Bool = true, a donde: ParaDonde) async throws {
        try FileManager.default.createDirectory(at: Self.carpetaDeMedios, withIntermediateDirectories: true)
        let destino = Self.carpetaDeMedios.appending(path: url.lastPathComponent)
        copiando = url.lastPathComponent
        defer { copiando = nil }
        try await Task.detached(priority: .userInitiated) {
            let acceso = url.startAccessingSecurityScopedResource()
            defer { if acceso { url.stopAccessingSecurityScopedResource() } }
            try Self.reemplazar(destino, con: url)
        }.value
        Miniaturas.compartido.olvidar(destino)
        ReproductorDeAudio.compartido.olvidar(destino.lastPathComponent)
        revision += 1
        leerMedios()
        // Un audio no es contenido de una superficie: va a las pistas de audio de la timeline.
        guard !Self.esAudio(destino.lastPathComponent) else { return }
        let contenido = Self.contenido(de: destino.lastPathComponent)
        // En la principal si sigue elegida; si no, en la primera de las que estaban.
        if poner, let ids = siguen(donde), let id = seleccion.map(\.id).flatMap({ ids.contains($0) ? $0 : nil }) ?? ids.first {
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
        let base = (nombre as NSString).deletingPathExtension + " HEVC"
        var nuevo = base + ".mp4"
        var otro = 2
        while FileManager.default.fileExists(atPath: Self.carpetaDeMedios.appending(path: nuevo).path(percentEncoded: false)) {
            nuevo = "\(base) \(otro).mp4"
            otro += 1
        }
        let final = nuevo
        let destino = Self.carpetaDeMedios.appending(path: final)
        let preset = mapeo.lienzo.x * mapeo.lienzo.y <= 1920 * 1080
            ? AVAssetExportPresetHEVC1920x1080 : AVAssetExportPresetHEVC3840x2160
        conversion = (nombre, 0)
        Task {
            defer { conversion = nil }
            do {
                guard let sesion = AVAssetExportSession(asset: AVURLAsset(url: origen), presetName: preset) else {
                    throw Falla("This iPad can't convert it.")
                }
                let vigia = Task { @MainActor in
                    for await estado in sesion.states(updateInterval: 0.5) {
                        if case .exporting(let p) = estado { conversion?.avance = p.fractionCompleted }
                    }
                }
                defer { vigia.cancel() }
                try await sesion.export(to: destino, as: .mp4)
                // En todas las escenas, los cues, las playlists y lo que se puede deshacer: el original se borra.
                cambiarReferencias(de: nombre, a: final, favorito: ("medio:" + nombre, "medio:" + final))
                try? FileManager.default.removeItem(at: origen)
                Miniaturas.compartido.olvidar(origen)
                revision += 1
                leerMedios()
            } catch {
                try? FileManager.default.removeItem(at: destino)
                falla = "Couldn't convert \(nombre): \(error.localizedDescription)"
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
            falla = "Couldn't read that version."
            return
        }
        v.escalar(a: mapeo.lienzo)
        v.numerar(desde: mapeo.proximoId)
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
    func abrirShow(_ url: URL) async throws {
        let acceso = url.startAccessingSecurityScopedResource()
        defer { if acceso { url.stopAccessingSecurityScopedResource() } }
        guard url.standardizedFileURL != Self.carpeta.standardizedFileURL else { return }
        // Primero se revisa que se entienda y se copia entero; hasta entonces el de ahora no se toca.
        guard let datos = try? Data(contentsOf: url.appending(path: "mapeo.json")),
              (try? JSONDecoder().decode(Guardado.self, from: datos)) != nil
        else { throw Falla("That isn't a Mapiko show, or it's from a newer version of the app.") }
        let fm = FileManager.default
        let entrando = URL.documentosDeMapiko.appending(path: ".entrando.mapiko", directoryHint: .isDirectory)
        copiando = url.lastPathComponent
        defer { copiando = nil }
        try await Task.detached(priority: .userInitiated) {
            try? FileManager.default.removeItem(at: entrando)
            try FileManager.default.copyItem(at: url, to: entrando)
        }.value
        guardarTodo()
        await Pinturas.compartido.terminarDeGuardar()
        ReproductorDeAudio.compartido.olvidar(nil)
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
        Pinturas.compartido.recargar()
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
    /// Un .zip se abre en segundo plano (puede medir cientos de MB) y lo de adentro se importa como si se hubiera
    /// elegido la carpeta: una carpeta de Materials va a My Shaders.
    func importarDeArchivos(_ urls: [URL]) {
        let zips = urls.filter { $0.pathExtension.lowercased() == "zip" }
        let resto = urls.filter { $0.pathExtension.lowercased() != "zip" }
        let donde = paraDonde
        Task {
            if !resto.isEmpty {
                do {
                    try await importar(resto, a: donde)
                } catch {
                    falla = "Couldn't import: \(error.localizedDescription)"
                    Bitacora.compartido.anotar("Couldn't import: \(error.localizedDescription)")
                }
            }
            for z in zips { await abrirZip(z, a: donde) }
        }
    }

    private func abrirZip(_ url: URL, a donde: ParaDonde) async {
        let nombre = url.deletingPathExtension().lastPathComponent
        descomprimiendo = (nombre, 0)
        defer { descomprimiendo = nil }
        let fm = FileManager.default
        let destino = URL.cachesDirectory.appending(path: "Descomprimiendo/\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: destino) }
        do {
            try await Task.detached(priority: .userInitiated) {
                let acceso = url.startAccessingSecurityScopedResource()
                defer { if acceso { url.stopAccessingSecurityScopedResource() } }
                let datos = try Data(contentsOf: url, options: .alwaysMapped)
                try extraerZip(datos, en: destino, inflar: Proyecto.inflar) { hechos, total in
                    Task { @MainActor in Proyecto.compartido.descomprimiendo = (nombre, Double(hechos) / Double(max(total, 1))) }
                }
            }.value
            // Un zip de una carpeta trae esa carpeta adentro: se importa ella.
            let dentro = ((try? fm.contentsOfDirectory(atPath: destino.path(percentEncoded: false))) ?? []).filter { !$0.hasPrefix(".") }
            // Un zip de un solo archivo (un .fs) se importa como ese archivo.
            try await importar([dentro.count == 1 ? destino.appending(path: dentro[0]) : destino], a: donde)
            Bitacora.compartido.anotar("Opened \(url.lastPathComponent).")
        } catch {
            falla = "Couldn't open \(url.lastPathComponent): \(error)"
            Bitacora.compartido.anotar("Couldn't open \(url.lastPathComponent): \(error)")
        }
    }

    /// DEFLATE crudo, como viene en un .zip: el COMPRESSION_ZLIB de Apple es justo eso, sin encabezado.
    private nonisolated static func inflar(_ datos: Data, _ tamano: Int) throws -> Data {
        guard tamano > 0 else { return Data() }
        guard !datos.isEmpty else { throw Falla("A file inside the .zip is empty but shouldn't be.") }
        var salida = Data(count: tamano)
        let n = salida.withUnsafeMutableBytes { o in
            datos.withUnsafeBytes { i in
                compression_decode_buffer(o.bindMemory(to: UInt8.self).baseAddress!, tamano,
                                          i.bindMemory(to: UInt8.self).baseAddress!, datos.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard n == tamano else { throw Falla("A file inside the .zip didn't decompress: it may be damaged.") }
        return salida
    }

    /// Lo que llega de Archivos o de un .zip, a cualquier profundidad: cada .fs es un shader y los videos e
    /// imágenes de las carpetas sin .fs son medios. Cada shader va a My Shaders por el nombre de su .fs, en lugar
    /// de la versión que ya hubiera; si el show ya lo usa, su copia del show también se actualiza, en el mismo
    /// lugar, para que lo que la usaba siga apuntándole. Un video o una imagen reemplaza al del mismo nombre.
    /// Un solo shader se pone también en la superficie elegida, como un solo video. Dice si puso un shader.
    @discardableResult
    func importar(_ urls: [URL], a donde: ParaDonde) async throws -> Bool {
        let fm = FileManager.default
        let accesos = urls.map { $0.startAccessingSecurityScopedResource() }
        defer { for (u, a) in zip(urls, accesos) where a { u.stopAccessingSecurityScopedResource() } }
        var llegan: [String: ShaderQueLlega] = [:]
        var medios: [URL] = []
        let carpetas = urls.filter(Self.esCarpeta)
        Self.recorrer(urls.filter { !Self.esCarpeta($0) }, en: nil, &llegan, &medios)
        for c in carpetas { Self.recorrer(carpeta: c, &llegan, &medios) }
        guard !llegan.isEmpty || !medios.isEmpty else {
            throw Falla("There's no shader (.fs), video or image in \(urls.map(\.lastPathComponent).joined(separator: ", ")).")
        }
        for m in medios { try await importar(m, poner: medios.count == 1 && llegan.isEmpty, a: donde) }
        guard !llegan.isEmpty else { return false }
        try fm.createDirectory(at: Self.carpetaDeBiblioteca, withIntermediateDirectories: true)
        try fm.createDirectory(at: Self.carpetaDeShaders, withIntermediateDirectories: true)
        var enElShow: [String] = []
        for s in llegan.values.sorted(by: { $0.nombre < $1.nombre }) {
            await Task.yield()
            let r = try Self.instalarEnBiblioteca(s)
            // De aquí en adelante, la copia de My Shaders: lo que llegó puede haber sido ella misma.
            let archivos = s.archivos.map { Self.carpetaDeBiblioteca.appending(path: s.nombre).appending(path: $0.lastPathComponent) }
            Miniaturas.compartido.olvidar(Self.carpetaDeBiblioteca.appending(path: r))
            if let viejo = shaders.first(where: { $0.nombre.lowercased() == s.nombre.lowercased() }) {
                let carpeta = Self.carpetaDeMedios.appending(path: (viejo.ruta as NSString).deletingLastPathComponent, directoryHint: .isDirectory)
                try Self.copiar(archivos, a: carpeta)
                let ruta = ((viejo.ruta as NSString).deletingLastPathComponent as NSString).appendingPathComponent(s.fs.lastPathComponent)
                Miniaturas.compartido.olvidar(Self.carpetaDeMedios.appending(path: ruta))
                enElShow.append(ruta)
            } else if llegan.count == 1 {
                let carpeta = Self.carpetaDeShaders.appending(path: s.nombre, directoryHint: .isDirectory)
                if fm.fileExists(atPath: carpeta.path(percentEncoded: false)) { try fm.removeItem(at: carpeta) }
                try Self.copiar(archivos, a: carpeta)
                enElShow.append("shaders/\(s.nombre)/\(s.fs.lastPathComponent)")
            }
        }
        leerBiblioteca()
        revision += 1
        leerMedios()
        let actualizados = llegan.count > 1 ? enElShow.count : 0
        Bitacora.compartido.anotar("Imported \(llegan.count) shader\(llegan.count == 1 ? "" : "s") to My Shaders"
                                   + (actualizados > 0 ? ", \(actualizados) updated in this show." : "."))
        guard llegan.count == 1, let r = enElShow.first, let ids = siguen(donde) else { return false }
        ponerShader(r, en: ids)
        return true
    }

    /// Un shader que llega: su .fs y lo que se copia con él a su carpeta.
    private struct ShaderQueLlega {
        let nombre: String
        let fs: URL
        /// El .fs y lo demás que estaba junto a él (imágenes, el .vs, subcarpetas).
        let archivos: [URL]
        /// Viene en una carpeta de su mismo nombre, como un Material: gana si el mismo shader llega dos veces
        /// (el .zip de Entropy Tubos trae la versión ISF y la de MadMapper).
        let material: Bool
    }

    private static func esCarpeta(_ u: URL) -> Bool {
        var c: ObjCBool = false
        return FileManager.default.fileExists(atPath: u.path(percentEncoded: false), isDirectory: &c) && c.boolValue
    }

    private static func esMedio(_ u: URL) -> Bool {
        guard let t = UTType(filenameExtension: u.pathExtension) else { return false }
        return t.conforms(to: .audiovisualContent) || t.conforms(to: .image)
    }

    private static func recorrer(carpeta c: URL, _ llegan: inout [String: ShaderQueLlega], _ medios: inout [URL]) {
        let dentro = ((try? FileManager.default.contentsOfDirectory(atPath: c.path(percentEncoded: false))) ?? [])
            .filter { !$0.hasPrefix(".") }.sorted().map { c.appending(path: $0) }
        if dentro.contains(where: { $0.pathExtension.lowercased() == "fs" && !esCarpeta($0) }) {
            recorrer(dentro, en: c, &llegan, &medios)
            return
        }
        medios += dentro.filter { !esCarpeta($0) && esMedio($0) }
        for d in dentro where esCarpeta(d) { recorrer(carpeta: d, &llegan, &medios) }
    }

    /// Unos archivos juntos (los de una carpeta, o los elegidos en Archivos): si hay .fs, cada uno es un shader
    /// y lo demás va con él; si no, los videos e imágenes son medios.
    private static func recorrer(_ archivos: [URL], en carpeta: URL?, _ llegan: inout [String: ShaderQueLlega], _ medios: inout [URL]) {
        let fs = archivos.filter { $0.pathExtension.lowercased() == "fs" && !esCarpeta($0) }
        guard !fs.isEmpty else {
            medios += archivos.filter { !esCarpeta($0) && esMedio($0) }
            return
        }
        let resto = archivos.filter { !fs.contains($0) }
        for f in fs {
            let nombre = f.deletingPathExtension().lastPathComponent
            let material = carpeta?.lastPathComponent.lowercased() == nombre.lowercased()
            if llegan[nombre.lowercased()]?.material != true || material {
                llegan[nombre.lowercased()] = ShaderQueLlega(nombre: nombre, fs: f, archivos: [f] + resto, material: material)
            }
        }
    }

    /// Copia los archivos a la carpeta (la crea si hace falta), reemplazando los que se llamen igual.
    private static func copiar(_ archivos: [URL], a carpeta: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: carpeta, withIntermediateDirectories: true)
        for a in archivos {
            try reemplazar(carpeta.appending(path: a.lastPathComponent), con: a)
        }
    }

    /// Pone el shader en My Shaders/<nombre>/ y quita las versiones que ya estaban con ese nombre, en cualquier
    /// carpeta (de una carpeta con otros shaders se quita solo su .fs). Devuelve la ruta de su .fs ahí.
    private static func instalarEnBiblioteca(_ s: ShaderQueLlega) throws -> String {
        let fm = FileManager.default
        let raiz = carpetaDeBiblioteca
        // Primero la copia completa, aparte: lo que llega puede ser justo una de las versiones que se quitan.
        let temporal = raiz.appending(path: ".entrando-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: temporal) }
        try copiar(s.archivos, a: temporal)
        let iguales = (fm.enumerator(at: raiz, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? [])
            .filter { $0.lastPathComponent.lowercased() == s.nombre.lowercased() + ".fs" && !$0.path.contains("/.entrando-") }
        for viejo in iguales {
            let carpeta = viejo.deletingLastPathComponent()
            let hermanos = ((try? fm.contentsOfDirectory(atPath: carpeta.path(percentEncoded: false))) ?? [])
                .filter { $0.lowercased().hasSuffix(".fs") }
            try? fm.removeItem(at: hermanos.count == 1 && carpeta.resolvingSymlinksInPath() != raiz.resolvingSymlinksInPath() ? carpeta : viejo)
        }
        let carpeta = raiz.appending(path: s.nombre, directoryHint: .isDirectory)
        if fm.fileExists(atPath: carpeta.path(percentEncoded: false)) { try fm.removeItem(at: carpeta) }
        try fm.moveItem(at: temporal, to: carpeta)
        return "\(s.nombre)/\(s.fs.lastPathComponent)"
    }

    /// Copia un shader de los que trae la app al proyecto, para que viaje con el show, y lo pone.
    func ponerIncluido(_ s: ShaderIncluido) throws {
        // Si el show ya trae uno con ese nombre (otra versión), se reemplaza en su lugar en vez de duplicarse.
        let nombre = s.fs.deletingPathExtension().lastPathComponent.lowercased()
        if let viejo = shaders.first(where: { $0.nombre.lowercased() == nombre }) {
            let carpeta = (viejo.ruta as NSString).deletingLastPathComponent
            let archivos = s.carpeta.map { c in
                ((try? FileManager.default.contentsOfDirectory(atPath: c.path(percentEncoded: false))) ?? [])
                    .filter { !$0.hasPrefix(".") }.map { c.appending(path: $0) }
            } ?? [s.fs]
            try Self.copiar(archivos, a: Self.carpetaDeMedios.appending(path: carpeta, directoryHint: .isDirectory))
            let ruta = (carpeta as NSString).appendingPathComponent(s.fs.lastPathComponent)
            Miniaturas.compartido.olvidar(Self.carpetaDeMedios.appending(path: ruta))
            revision += 1
            leerMedios()
            ponerShader(ruta)
            return
        }
        let rutas = try copiarShader(nombre: s.nombre, archivos: [s.carpeta ?? s.fs], carpetaEntera: s.carpeta != nil)
        revision += 1
        leerMedios()
        if let r = rutas.first(where: { ($0 as NSString).lastPathComponent == s.fs.lastPathComponent }) ?? rutas.first {
            ponerShader(r)
        }
    }

    /// Pone Video Look en las superficies elegidas, hasta abajo de sus efectos (se aplica antes que los demás).
    func ponerVideoLook() throws {
        guard let s = Self.incluidos.first(where: { $0.fs.lastPathComponent == Self.archivoDeVideoLook }) else { return }
        efectoEnGaleria = nil
        try ponerIncluido(s)
        cambiarElegidas { c in
            if let e = c.efectos.last(where: { ($0.ruta as NSString).lastPathComponent == Self.archivoDeVideoLook }) {
                c.llevarEfectoAbajo(e.id)
            }
        }
    }

    /// Pone un shader en la superficie elegida: como contenido, o como efecto si es un Surface FX o un filtro.
    /// Con otro shader, los valores que se habían movido vuelven a su valor por defecto.
    /// Un efecto va en lugar del que se está cambiando en la galería (`efectoEnGaleria`) o, si no hay, encima
    /// de los demás; desde ahí, los que se toquen en la galería reemplazan al recién puesto.
    func ponerShader(_ ruta: String, en otras: Set<Int>? = nil) {
        let efecto = shaders.first { $0.ruta == ruta }?.efecto ?? false
        let principal = elegida?.id
        // Los ids de los efectos son de cada superficie: en las demás se cambia el que tenga el mismo shader.
        let cambiando = efectoEnGaleria.flatMap { k in elegida?.efectos.first { $0.id == k } }
        var nuevo: Int?
        // En todas las superficies elegidas.
        cambiarElegidas(en: otras) { c in
            if efecto {
                if let k = cambiando, let e = c.efectos.last(where: { c.id == principal ? $0.id == k.id : $0.ruta == k.ruta }) {
                    c.cambiarEfecto(e.id, a: ruta)
                } else {
                    let e = c.agregarEfecto(ruta)
                    if c.id == principal { nuevo = e.id }
                }
            } else {
                if c.contenido != .shader(ruta) { (c.parametros, c.enlacesDeAudio, c.respuestas) = ([:], [:], [:]) }
                c.contenido = .shader(ruta)
            }
        }
        if let nuevo { efectoEnGaleria = nuevo }
    }

    /// Cambia el valor de una entrada del shader (o del efecto) de una superficie. Arrastrar un control es un
    /// solo paso de deshacer. Con One Picture, el shader que comparten cambia en todas.
    func cambiarParametro(_ id: Int, efecto: Bool, _ nombre: String, _ valor: [Double]) {
        cambiar(clave: "parametro \(id) \(efecto) \(nombre)") { m in
            for otra in m.unidasCon(id) {
                guard let i = m.indice(otra) else { continue }
                if efecto { m.capas[i].parametrosDelEfecto[nombre] = valor } else { m.capas[i].parametros[nombre] = valor }
            }
        }
    }

    /// Qué señal del audio mueve una entrada del shader (o del efecto). `nil` vuelve a lo que diga su nombre.
    func enlazarAudio(_ id: Int, efecto: Bool, _ nombre: String, _ s: Senal?) {
        cambiar { m in
            guard let i = m.indice(id) else { return }
            if efecto { m.capas[i].enlacesDeAudioDelEfecto[nombre] = s } else { m.capas[i].enlacesDeAudio[nombre] = s }
        }
    }

    // MARK: Presets de movimiento

    private static var archivoDePresets: URL { URL.documentosDeMapiko.appending(path: "Motion Presets.json") }

    private static func leerPresets() -> [PresetDeMovimiento] {
        guard let d = try? Data(contentsOf: archivoDePresets) else { return [] }
        return (try? JSONDecoder().decode([PresetDeMovimiento].self, from: d)) ?? []
    }

    private func escribirPresets() {
        do {
            try JSONEncoder().encode(presets).write(to: Self.archivoDePresets, options: .atomic)
        } catch {
            falla = "Couldn't save the presets: \(error.localizedDescription)"
        }
    }

    /// Guarda un preset; uno con el mismo nombre se reemplaza.
    func guardarPreset(_ nombre: String, _ ajustes: [String: AjusteDeSlider]) {
        presets.removeAll { $0.nombre == nombre }
        presets.append(PresetDeMovimiento(nombre: nombre, ajustes: ajustes))
        escribirPresets()
    }

    func borrarPreset(_ id: UUID) {
        presets.removeAll { $0.id == id }
        escribirPresets()
    }

    /// Cómo están ahora los sliders de un shader: su sonido elegido, su subida y bajada y su loop.
    func ajustesActuales(_ c: CapaDeMapeo, efecto: Bool, entradas: [EntradaISF]) -> [String: AjusteDeSlider] {
        let enlaces = efecto ? c.enlacesDeAudioDelEfecto : c.enlacesDeAudio
        let respuestas = efecto ? c.respuestasDelEfecto : c.respuestas
        var r: [String: AjusteDeSlider] = [:]
        for e in entradas where e.tipo == .float && !e.oculta && senalAutomatica(paraEntrada: e.nombre) == nil {
            let destino = destinoDeLoop(c.id, efecto: efecto, e.nombre)
            r[e.nombre] = AjusteDeSlider(senal: enlaces[e.nombre].flatMap { $0 == .ninguna ? nil : $0 },
                                         respuesta: respuestas[e.nombre],
                                         loop: show.osciladores.first { $0.destino == destino }.map(LoopDeSlider.init))
        }
        return r
    }

    /// Pone un preset en los sliders de un shader: el sonido y la respuesta en la superficie, el loop como un
    /// oscilador del show. Lo que el preset no trae se queda como estaba.
    func aplicar(_ ajustes: [String: AjusteDeSlider], capa id: Int, efecto: Bool, etiquetas: [String: String]) {
        cambiar { m in
            guard let i = m.indice(id) else { return }
            for (n, a) in ajustes {
                let r = a.respuesta == Respuesta() ? nil : a.respuesta
                if efecto {
                    m.capas[i].enlacesDeAudioDelEfecto[n] = a.senal
                    m.capas[i].respuestasDelEfecto[n] = r
                } else {
                    m.capas[i].enlacesDeAudio[n] = a.senal
                    m.capas[i].respuestas[n] = r
                }
            }
        }
        let destinos = Dictionary(uniqueKeysWithValues: ajustes.keys.map { ($0, destinoDeLoop(id, efecto: efecto, $0)) })
        cambiarShow { s in
            for (n, a) in ajustes {
                guard let destino = destinos[n] else { continue }
                if let l = a.loop {
                    let o = s.oscilador(para: destino, nombre: "Loop · \(etiquetas[n] ?? n)")
                    if let k = s.osciladores.firstIndex(where: { $0.id == o }) { l.poner(en: &s.osciladores[k]) }
                } else {
                    let quitados = Set(s.osciladores.filter { $0.destino == destino }.map(\.id))
                    guard !quitados.isEmpty else { continue }
                    s.quitarOsciladores(quitados)
                }
            }
        }
    }

    /// Qué tan rápido sube y baja un deslizador del shader. `nil` (o los dos en 0) lo deja llegar de golpe.
    func cambiarRespuesta(_ id: Int, efecto: Bool, _ nombre: String, _ r: Respuesta?) {
        let r = r == Respuesta() ? nil : r
        cambiar { m in
            guard let i = m.indice(id) else { return }
            if efecto { m.capas[i].respuestasDelEfecto[nombre] = r } else { m.capas[i].respuestas[nombre] = r }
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
            throw Falla("There's no .fs file in \(nombre): an ISF shader or a MadMapper Material always has one.")
        }
        return fs.map { "shaders/\(nombre)/\($0)" }
    }

    // MARK: Cues y modo show

    /// Todo cambio a los cues pasa por aquí, y se escribe show.json. Al arrastrar algo de la timeline se
    /// escribe solo al soltar (`guardar: false` mientras tanto).
    func cambiarShow(guardar: Bool = true, _ cambio: (inout Show) -> Void) {
        let enShow = show.modoShow
        cambio(&show)
        if show.modoShow != enShow { cambioDeModo() }
        guard guardar else { return }
        // Como `guardarPronto`: una perilla que se mueve seguido se escribe una vez.
        showPendiente?.cancel()
        showPendiente = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            self?.guardarShow()
        }
    }

    /// Al entrar al modo show, el tiempo del cue empieza de nuevo y se abre la escena que está al aire: es la que
    /// mueven los cues y la timeline.
    private func cambioDeModo() {
        UIApplication.shared.isIdleTimerDisabled = show.modoShow || EstadoSalida.compartido.info != nil
        guard show.modoShow else { return }
        entradaAlCue = CACurrentMediaTime()
        editar(escenas.alAire)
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

    /// Lo que va al proyector: la escena al aire y, si está entrando, la de antes con su transición. Los cues
    /// mueven la escena editada, así que solo se ven si la editada es la que está al aire; la timeline, siempre.
    func alAire(_ hora: CFTimeInterval) -> (escena: EscenaADibujar, desde: (escena: EscenaADibujar, tipo: TipoDeTransicion, avance: Double)?) {
        let id = escenas.alAire
        let escena: EscenaADibujar
        if id == escenas.editada {
            escena = EscenaADibujar(mapeo: mapeoEnPantalla(hora), id: id)
        } else {
            var m = escenas.escena(id)?.mapeo ?? mapeo
            if apagon { m.capas = [] }
            if let tl = timeline, !apagon { m = tl.aplicar(a: m, en: posicion(hora), cues: show.cues) }
            aplicarOsciladores(&m, hora)
            escena = EscenaADibujar(mapeo: m, id: id)
        }
        // Blackout también a la mitad de una transición.
        if apagon { return (escena, nil) }
        guard let c = cambioDeEscena else { return (escena, nil) }
        guard let k = c.transicion.avance(hora - c.inicio) else {
            cambioDeEscena = nil
            return (escena, nil)
        }
        return (escena, (c.desde, c.transicion.tipo, k))
    }

    /// Lo que se ve en la vista previa del editor: si se edita la escena al aire, lo mismo que el proyector; si
    /// no, la escena editada tal cual, sin que llegue al proyector.
    func enEdicion(_ hora: CFTimeInterval) -> (escena: EscenaADibujar, desde: (escena: EscenaADibujar, tipo: TipoDeTransicion, avance: Double)?) {
        if escenas.editada == escenas.alAire { return alAire(hora) }
        var m = mapeo
        aplicarOsciladores(&m, hora)
        return (EscenaADibujar(mapeo: m, id: escenas.editada), nil)
    }

    /// Lo que se ve en la escena editada: en vivo si es la que está al aire.
    var editandoAlAire: Bool { escenas.editada == escenas.alAire }

    /// Los mapeos que hay que conservar con poca memoria: el que se edita y el que está al aire.
    var mapeosEnUso: [Mapeo] {
        [mapeo] + (escenas.escena(escenas.alAire).map { [$0.mapeo] } ?? [])
    }

    /// Las imágenes de todas las escenas y cues, para tenerlas abiertas antes de que salgan al aire.
    var imagenesDelShow: Set<String> {
        var r = Set<String>()
        func anotar(_ c: Contenido) { if case .imagen(let n) = c { r.insert(n) } }
        for c in mapeo.capas { anotar(c.contenido) }
        for e in escenas.lista { for c in e.mapeo.capas { anotar(c.contenido) } }
        for q in show.cues { for e in q.capas.values { anotar(e.contenido) } }
        return r
    }

    /// Un número que cambia si el archivo cambia (su tamaño o su fecha); 0 si no está. Con esto, importar o elegir
    /// algo no vuelve a abrir los demás videos, imágenes y shaders del show.
    static func huellaDeArchivo(_ url: URL) -> Int {
        guard let a = try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false)) else { return 0 }
        var h = Hasher()
        h.combine(a[.size] as? Int)
        h.combine(a[.modificationDate] as? Date)
        return h.finalize()
    }

    // MARK: Escenas

    /// Abre otra escena en el editor. El proyector no cambia: la escena al aire sigue al aire.
    func editar(_ id: Int) {
        guard id != escenas.editada, escenas.escena(id) != nil else { return }
        escenas.guardar(mapeo, en: escenas.editada)
        escenas.editada = id
        if let m = escenas.paraEditar(id) { abrirEnEditor(m) }
        guardar()
    }

    /// Manda una escena al proyector con su transición. Si en el editor estaba la que se va, el editor se va con
    /// la nueva: así lo que se mueve en vivo (perillas, sliders, videos) le toca a lo que está saliendo. Si se
    /// estaba preparando otra escena aparte, esa se queda abierta.
    func ponerAlAire(_ id: Int) {
        guard id != escenas.alAire, let e = escenas.escena(id) else { return }
        let ahora = CACurrentMediaTime()
        let seguia = editandoAlAire
        // La de antes sale como se estaba viendo; si ya iba a la mitad de otra transición, esa se termina de golpe.
        let antes = alAire(ahora).escena
        escenas.guardar(mapeo, en: escenas.editada)
        escenas.alAire = id
        cambioDeEscena = e.transicion.avance(0) != nil ? (antes, ahora, e.transicion) : nil
        Bitacora.compartido.anotar("On air: \(e.nombre).")
        if seguia {
            // La superficie elegida sigue elegida si la nueva escena también la tiene (las copias de una escena sí).
            let elegida = seleccion?.id
            editar(id)
            if let elegida, mapeo.capa(elegida) != nil { seleccion = Toque(elegida) }
        }
        guardar()
    }

    /// Una escena nueva y vacía, después de la editada, y se abre en el editor.
    func agregarEscena() {
        escenas.guardar(mapeo, en: escenas.editada)
        editar(escenas.agregar(lienzo: mapeo.lienzo, despues: escenas.editada))
    }

    /// Una copia de la escena, que se abre en el editor para cambiarla sin tocar la original.
    func clonarEscena(_ id: Int) {
        escenas.guardar(mapeo, en: escenas.editada)
        if let nueva = escenas.clonar(id) { editar(nueva) }
    }

    func borrarEscena(_ id: Int) {
        escenas.guardar(mapeo, en: escenas.editada)
        let editada = escenas.editada
        escenas.borrar(id)
        if escenas.editada != editada, let m = escenas.paraEditar(escenas.editada) { abrirEnEditor(m) }
        guardar()
    }

    func renombrarEscena(_ id: Int, _ nombre: String) {
        escenas.renombrar(id, nombre)
        guardar()
    }

    func moverEscena(_ id: Int, _ dir: Int) {
        escenas.mover(id, dir)
        guardar()
    }

    func cambiarTransicion(_ id: Int, _ t: Transicion) {
        escenas.cambiarTransicion(id, t)
        guardar()
    }

    /// Lo que se deshacía era de la otra escena: el historial empieza de nuevo.
    private func abrirEnEditor(_ m: Mapeo) {
        mapeo = m
        historial = Historial()
        grupo = nil
        puedeDeshacer = false
        puedeRehacer = false
        transicion = nil
        seleccionMultiple = false
        seleccion = m.capas.last.map { Toque($0.id) }
    }

    // MARK: Biblioteca de shaders

    /// La primera vez, los shaders que ya estaban en el proyecto pasan a la biblioteca.
    private func llenarBiblioteca() {
        let fm = FileManager.default
        if !fm.fileExists(atPath: Self.carpetaDeBiblioteca.path(percentEncoded: false)) {
            try? fm.createDirectory(at: Self.carpetaDeBiblioteca, withIntermediateDirectories: true)
            let enProyecto = (try? fm.contentsOfDirectory(atPath: Self.carpetaDeShaders.path(percentEncoded: false))) ?? []
            for n in enProyecto where !n.hasPrefix(".") { guardarEnBiblioteca(n) }
        }
        leerBiblioteca()
    }

    private func leerBiblioteca() {
        biblioteca = Self.carpetasDeShaders(en: Self.carpetaDeBiblioteca)
    }

    /// Copia medios/shaders/<carpeta> del proyecto a la biblioteca, reemplazando la que había con ese nombre.
    private func guardarEnBiblioteca(_ carpeta: String) {
        let fm = FileManager.default
        let origen = Self.carpetaDeShaders.appending(path: carpeta, directoryHint: .isDirectory)
        let destino = Self.carpetaDeBiblioteca.appending(path: carpeta, directoryHint: .isDirectory)
        do {
            try fm.createDirectory(at: Self.carpetaDeBiblioteca, withIntermediateDirectories: true)
            try Self.reemplazar(destino, con: origen)
        } catch {
            registro.error("no se pudo guardar \(carpeta, privacy: .public) en la biblioteca: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Quita un shader de la biblioteca. Los proyectos que ya lo usan conservan su copia.
    func borrarDeBiblioteca(_ s: ShaderIncluido) {
        guard let carpeta = s.carpeta else { return }
        do {
            try FileManager.default.removeItem(at: carpeta)
            Bitacora.compartido.anotar("Removed from the shader library: \(s.nombre).")
        } catch {
            falla = "Couldn't remove \(s.nombre): \(error.localizedDescription)"
        }
        leerBiblioteca()
    }

    /// Borra un video o una imagen del show. Las superficies que lo mostraban se quedan en negro.
    func borrarMedio(_ nombre: String) {
        borrar(Self.carpetaDeMedios.appending(path: nombre), nombre)
    }

    /// Borra un shader del show (su carpeta en medios/shaders). Si está en My Shaders, ahí se queda.
    func borrarShaderDelProyecto(_ ruta: String) {
        borrar(Self.carpetaDeMedios.appending(path: (ruta as NSString).deletingLastPathComponent, directoryHint: .isDirectory),
               nombreDeShader(ruta))
    }

    private func borrar(_ url: URL, _ nombre: String) {
        do {
            try FileManager.default.removeItem(at: url)
            Bitacora.compartido.anotar("Deleted from the show: \(nombre).")
        } catch {
            falla = "Couldn't delete \(nombre): \(error.localizedDescription)"
        }
        Miniaturas.compartido.olvidar(url)
        ReproductorDeAudio.compartido.olvidar(url.lastPathComponent)
        revision += 1
        leerMedios()
    }

    // MARK: Renombrar

    /// Renombra un video, una imagen o un audio del show. `nuevo` va sin extensión: se queda la del archivo.
    /// Devuelve por qué no se pudo, para enseñarlo.
    func renombrarMedio(_ viejo: String, a nuevo: String) -> String? {
        let ext = (viejo as NSString).pathExtension
        guard let limpio = Self.nombreLimpio(nuevo) else { return "That name can't be used." }
        let final = ext.isEmpty ? limpio : "\(limpio).\(ext)"
        guard final != viejo else { return nil }
        let carpeta = Self.carpetaDeMedios
        if let error = Self.mover(carpeta.appending(path: viejo), a: carpeta.appending(path: final)) { return error }
        Miniaturas.compartido.olvidar(carpeta.appending(path: viejo))
        cambiarReferencias(de: viejo, a: final, favorito: ("medio:" + viejo, "medio:" + final))
        leerMedios()
        return nil
    }

    /// Renombra el .fs de un shader del show; su carpeta se queda.
    func renombrarShaderDelProyecto(_ ruta: String, a nuevo: String) -> String? {
        guard let limpio = Self.nombreLimpio(nuevo) else { return "That name can't be used." }
        let carpetaDelShader = (ruta as NSString).deletingLastPathComponent
        let nuevaRuta = carpetaDelShader.isEmpty ? limpio + ".fs" : carpetaDelShader + "/" + limpio + ".fs"
        guard nuevaRuta != ruta else { return nil }
        let carpeta = Self.carpetaDeMedios
        if let error = Self.mover(carpeta.appending(path: ruta), a: carpeta.appending(path: nuevaRuta)) { return error }
        Miniaturas.compartido.olvidar(carpeta.appending(path: ruta))
        cambiarReferencias(de: ruta, a: nuevaRuta, favorito: ("shader:" + nombreDeShader(ruta), "shader:" + limpio))
        leerMedios()
        return nil
    }

    /// Renombra un shader de My Shaders: su nombre es el de su carpeta. Los shows que ya lo usan tienen su propia
    /// copia: no cambian.
    func renombrarEnBiblioteca(_ s: ShaderIncluido, a nuevo: String) -> String? {
        guard let carpeta = s.carpeta else { return nil }
        guard let limpio = Self.nombreLimpio(nuevo) else { return "That name can't be used." }
        guard limpio != s.nombre else { return nil }
        let destino = carpeta.deletingLastPathComponent().appending(path: limpio, directoryHint: .isDirectory)
        if let error = Self.mover(carpeta, a: destino) { return error }
        // El .fs que se llamaba como la carpeta se llama como la nueva, para que se siga escogiendo ese.
        if s.fs.deletingPathExtension().lastPathComponent.lowercased() == s.nombre.lowercased() {
            _ = Self.mover(destino.appending(path: s.fs.lastPathComponent), a: destino.appending(path: limpio + ".fs"))
        }
        Miniaturas.compartido.olvidar(s.fs)
        cambiarFavorito("shader:" + s.nombre, "shader:" + limpio)
        Bitacora.compartido.anotar("Renamed in My Shaders: \(s.nombre) → \(limpio).")
        leerBiblioteca()
        return nil
    }

    /// Cambia el nombre de un archivo en todo lo que lo nombra: la escena que se edita, las demás, los cues, las
    /// playlists, la timeline y lo que se puede deshacer. Lo usan también las pinturas.
    func cambiarReferencias(de viejo: String, a nuevo: String, favorito: (String, String)) {
        escenas.guardar(mapeo, en: escenas.editada)
        mapeo = renombrarArchivo(mapeo, de: viejo, a: nuevo)
        escenas = renombrarArchivo(escenas, de: viejo, a: nuevo)
        historial.cambiarTodos { renombrarArchivo($0, de: viejo, a: nuevo) }
        cambiarShow { $0 = renombrarArchivo($0, de: viejo, a: nuevo) }
        cambiarFavorito(favorito.0, favorito.1)
        guardar()
        Bitacora.compartido.anotar("Renamed: \(viejo) → \(nuevo).")
    }

    private func cambiarFavorito(_ viejo: String, _ nuevo: String) {
        guard favoritos.remove(viejo) != nil else { return }
        favoritos.insert(nuevo)
        UserDefaults.standard.set(favoritos.sorted(), forKey: "favoritos")
    }

    /// El nombre sin espacios de más, o `nil` si no sirve para un archivo.
    static func nombreLimpio(_ n: String) -> String? {
        let limpio = n.trimmingCharacters(in: .whitespacesAndNewlines)
        return nombreDeArchivoValido(limpio) ? limpio : nil
    }

    /// Mueve un archivo a otro nombre. Si solo cambian mayúsculas (el iPad no distingue), pasa por un nombre
    /// temporal. Devuelve por qué no se pudo.
    nonisolated static func mover(_ de: URL, a: URL) -> String? {
        let fm = FileManager.default
        let soloMayusculas = de.path(percentEncoded: false).lowercased() == a.path(percentEncoded: false).lowercased()
        if !soloMayusculas, fm.fileExists(atPath: a.path(percentEncoded: false)) {
            return "There's already one called \(a.lastPathComponent)."
        }
        do {
            if soloMayusculas {
                let temporal = de.deletingLastPathComponent().appending(path: ".renombrando-\(UUID().uuidString)")
                try fm.moveItem(at: de, to: temporal)
                try fm.moveItem(at: temporal, to: a)
            } else {
                try fm.moveItem(at: de, to: a)
            }
            return nil
        } catch {
            return "Couldn't rename it: \(error.localizedDescription)"
        }
    }

    // MARK: Duplicados

    /// Busca copias de más: el mismo shader (por el nombre de su .fs) varias veces en My Shaders o en el show,
    /// y videos o imágenes del show idénticos byte por byte aunque se llamen distinto. De cada grupo se queda el
    /// que usa el show (en cualquier escena, cue o timeline) o, si ninguno, el más nuevo. Lo que el show usa no
    /// se toca nunca.
    func buscarDuplicados() async -> [Duplicado] {
        let fm = FileManager.default
        let usados = textoDelShow()
        func enUso(_ s: String) -> Bool { usados.contains("\"\(s)\"") }
        func fecha(_ u: URL) -> Date {
            ((try? fm.attributesOfItem(atPath: u.path(percentEncoded: false)))?[.modificationDate] as? Date) ?? .distantPast
        }
        var r: [Duplicado] = []
        // My Shaders: el más nuevo de cada nombre.
        let enBiblioteca = (fm.enumerator(at: Self.carpetaDeBiblioteca, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? [])
            .filter { $0.pathExtension.lowercased() == "fs" }
        for grupo in Dictionary(grouping: enBiblioteca, by: { $0.deletingPathExtension().lastPathComponent.lowercased() }).values where grupo.count > 1 {
            for u in grupo.sorted(by: { fecha($0) > fecha($1) }).dropFirst() {
                r.append(Duplicado(url: u, nombre: u.deletingPathExtension().lastPathComponent, donde: "My Shaders"))
            }
        }
        // Los shaders del show: se queda el que se usa (o el más nuevo); los demás que se usen también se quedan.
        for grupo in Dictionary(grouping: shaders, by: { $0.nombre.lowercased() }).values where grupo.count > 1 {
            let urls = grupo.map { (s: $0, u: Self.carpetaDeMedios.appending(path: $0.ruta)) }
            let queda = urls.first { enUso($0.s.ruta) } ?? urls.max { fecha($0.u) < fecha($1.u) }
            for x in urls where x.s.ruta != queda?.s.ruta && !enUso(x.s.ruta) {
                r.append(Duplicado(url: x.u, nombre: x.s.nombre, donde: "This Show"))
            }
        }
        // Videos e imágenes: solo se compara el contenido de los que miden lo mismo.
        let nombres = medios.compactMap { m -> String? in
            switch m {
            case .video(let n), .imagen(let n): n
            default: nil
            }
        } + audios
        let porTamano = Dictionary(grouping: nombres) { n in
            ((try? fm.attributesOfItem(atPath: Self.carpetaDeMedios.appending(path: n).path(percentEncoded: false)))?[.size] as? Int) ?? -1
        }
        for grupo in porTamano.values where grupo.count > 1 {
            let urls = grupo.map { Self.carpetaDeMedios.appending(path: $0) }
            let huellas = await Task.detached(priority: .userInitiated) { urls.map(Proyecto.huella) }.value
            let iguales = Dictionary(grouping: zip(grupo, huellas).filter { $0.1 != nil }, by: { $0.1 ?? "" }).values
            for g in iguales where g.count > 1 {
                let nombresDelGrupo = g.map { $0.0 }
                let queda = nombresDelGrupo.first(where: enUso) ?? nombresDelGrupo.min { $0.count < $1.count }
                for n in nombresDelGrupo where n != queda && !enUso(n) {
                    r.append(Duplicado(url: Self.carpetaDeMedios.appending(path: n), nombre: n, donde: "This Show"))
                }
            }
        }
        return r
    }

    /// Borra lo que encontró `buscarDuplicados`. De una carpeta con otros shaders se quita solo el .fs.
    func borrarDuplicados(_ lista: [Duplicado]) {
        let fm = FileManager.default
        let raices = [Self.carpetaDeBiblioteca, Self.carpetaDeShaders].map { $0.resolvingSymlinksInPath() }
        for d in lista {
            var quitar = d.url
            if d.url.pathExtension.lowercased() == "fs" {
                let carpeta = d.url.deletingLastPathComponent()
                let fs = ((try? fm.contentsOfDirectory(atPath: carpeta.path(percentEncoded: false))) ?? []).filter { $0.lowercased().hasSuffix(".fs") }
                if fs.count == 1, !raices.contains(carpeta.resolvingSymlinksInPath()) { quitar = carpeta }
            }
            try? fm.removeItem(at: quitar)
            Miniaturas.compartido.olvidar(d.url)
        }
        Bitacora.compartido.anotar("Deleted \(lista.count) duplicates: \(lista.map(\.nombre).joined(separator: ", ")).")
        leerBiblioteca()
        revision += 1
        leerMedios()
    }

    /// Todo lo que el show nombra (escenas, la editada, cues, timelines), para saber qué archivos usa.
    private func textoDelShow() -> String {
        let e = JSONEncoder()
        e.outputFormatting = .withoutEscapingSlashes
        let partes = [try? e.encode(mapeo), try? e.encode(escenas), try? e.encode(show)]
        return partes.compactMap { $0.map { String(decoding: $0, as: UTF8.self) } }.joined()
    }

    private nonisolated static func huella(_ url: URL) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        var s = SHA256()
        while let d = try? h.read(upToCount: 1 << 20), !d.isEmpty { s.update(data: d) }
        return s.finalize().description
    }

    /// Los favoritos de la galería, para cualquier show: "shader:<nombre>" o "medio:<archivo>".
    private(set) var favoritos = Set(UserDefaults.standard.stringArray(forKey: "favoritos") ?? [])

    func alternarFavorito(_ clave: String) {
        if favoritos.remove(clave) == nil { favoritos.insert(clave) }
        UserDefaults.standard.set(favoritos.sorted(), forKey: "favoritos")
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
            // Congelado se quedaría el negro: al quitar el blackout, el proyector vuelve a lo de ahora.
            if !apagon { congelado = false }
            Bitacora.compartido.anotar(apagon ? "Blackout." : "Blackout off.")
        case .congelar:
            congelado.toggle()
            Bitacora.compartido.anotar(congelado ? "Frozen." : "Unfrozen.")
        case .cue(let id):
            irA(id)
        case .opacidad(let id):
            cambiar(clave: "opacidad \(id)") { m in
                if let i = m.indice(id) { m.capas[i].opacidad = min(max(valor, 0), 1) }
            }
        case .parametro(let id, let efecto, let nombre, let k):
            guard let c = mapeo.capa(id), let r = Self.ruta(c, efecto: efecto, nombre),
                  case .success(let isf) = Motor.compartido?.isf.encabezado(r.ruta, revision: revision),
                  let e = isf.entradas.first(where: { $0.nombre == r.nombre }),
                  let v = valorMIDI(valor, para: e, componente: k, actual: (efecto ? c.parametrosDelEfecto : c.parametros)[nombre] ?? [])
            else { return }
            cambiarParametro(id, efecto: efecto, nombre, v)
        case .disparo(let id, let efecto, let nombre):
            guard let c = mapeo.capa(id), let r = Self.ruta(c, efecto: efecto, nombre) else { return }
            if efecto, let fx = c.efectos.first(where: { $0.id == EfectoDeCapa.partir(nombre).id }) {
                Motor.compartido?.isf.disparar(MotorISF.claveDeEfecto(c, escena: escenas.editada, fx), r.nombre)
            } else {
                Motor.compartido?.isf.disparar(MotorISF.clave(c, escena: escenas.editada, efecto: efecto, ruta: r.ruta), r.nombre)
            }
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
        case .velocidad(let id):
            cambiarShow { s in
                if let i = s.osciladores.firstIndex(where: { $0.id == id }) { s.osciladores[i].ponerVelocidad(valor) }
            }
        case .escena(let id):
            ponerAlAire(id)
        case .escenaSiguiente:
            ponerAlAire(escenas.vecinaDelAire(1))
        case .escenaAnterior:
            ponerAlAire(escenas.vecinaDelAire(-1))
        case .ordenDeVideo(let id, let o):
            if let llave = llaveDeVideo(id) { Motor.compartido?.medios.ordenar(o, llave) }
        case .ajusteDeCapa(let id, .posicionDeVideo):
            if let llave = llaveDeVideo(id) { Motor.compartido?.medios.buscar(valor, llave) }
        case .ajusteDeCapa(let id, let a):
            cambiar(clave: "\(a.rawValue) \(id)") { m in
                if let i = m.indice(id) { ajustar(&m.capas[i], a, valor) }
            }
        case .mostrar(let id):
            cambiar { m in
                if let i = m.indice(id) { m.capas[i].oculta.toggle() }
            }
        case .modoFrio:
            Vigilante.compartido.modoFrio.toggle()
        case .vistaPrevia:
            vistaPrevia.toggle()
        }
    }

    /// El reproductor del video de una superficie de la escena editada.
    func llaveDeVideo(_ id: Int) -> String? {
        guard let c = mapeo.capa(id), case .video(let nombre) = c.contenido else { return nil }
        return Medios.llave(escena: escenas.editada, video: nombre)
    }

    /// El shader del contenido de la superficie, o el del efecto de esa clave, y el nombre de la entrada.
    private static func ruta(_ c: CapaDeMapeo, efecto: Bool, _ clave: String) -> (ruta: String, nombre: String)? {
        if efecto {
            let (id, n) = EfectoDeCapa.partir(clave)
            return c.efectos.first { $0.id == id }.map { ($0.ruta, n) }
        }
        if case .shader(let r) = c.contenido { return (r, clave) }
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
        if case .velocidad = accion { return }
        if case .ajusteDeCapa(_, let a) = accion, !a.conOscilador { return }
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
            let de = aparato ?? "a controller"
            if relojDe != de { relojDe = de }
            ultimoPulso = hora
            pulsosDelReloj += 1
            // El reloj tiembla unas décimas: solo cuenta un cambio de verdad.
            if let b = reloj.pulso(hora), abs(b - show.tempo) >= 0.3 { cambiarShow(guardar: false) { $0.tempo = b } }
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
            s.midi.removeAll { $0.accion == .oscilador(id) || $0.accion == .velocidad(id) }
        }
    }

    /// Cada oscilador encendido pone su valor en su destino, como una perilla, sin tocar el mapeo guardado.
    private func aplicarOsciladores(_ m: inout Mapeo, _ hora: CFTimeInterval) {
        guard !show.osciladores.isEmpty else { return }
        let antes = m
        defer { m.igualarVinculadas(desde: antes) }
        let p = pulso(hora)
        for o in show.osciladores where o.encendido {
            let v = o.valor(pulso: p, segundos: hora)
            switch o.destino {
            case .opacidad(let id):
                if let i = m.indice(id) { m.capas[i].opacidad = v }
            case .parametro(let id, let efecto, let nombre, let k):
                guard let i = m.indice(id), let r = Self.ruta(m.capas[i], efecto: efecto, nombre),
                      case .success(let isf) = Motor.compartido?.isf.encabezado(r.ruta, revision: revision),
                      let e = isf.entradas.first(where: { $0.nombre == r.nombre }) else { continue }
                let actual = (efecto ? m.capas[i].parametrosDelEfecto : m.capas[i].parametros)[nombre] ?? []
                guard let nuevo = valorMIDI(v, para: e, componente: k, actual: actual) else { continue }
                if efecto { m.capas[i].parametrosDelEfecto[nombre] = nuevo } else { m.capas[i].parametros[nombre] = nuevo }
            case .ajusteDeCapa(let id, let a) where a.conOscilador:
                if let i = m.indice(id) { ajustar(&m.capas[i], a, v) }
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
        let paso = ahora - ultimaVuelta
        ultimaVuelta = ahora
        // Con la app dormida en segundo plano, ni la timeline ni el cue corrieron: siguen donde iban.
        if paso > 5, reproduciendo { ancla.hora += paso }
        if paso > 5 || congelado { entradaAlCue += paso }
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
            if let m = r.marcador { Bitacora.compartido.anotar("Timeline \(tl.nombre), marker \(m.nombre).") }
            if !r.sigue {
                cambiarShow { $0.posicion = r.t }
                Bitacora.compartido.anotar("Timeline \(tl.nombre) stopped at \(Self.tiempo(r.t)).")
            } else if ahora - ultimaPosicion > 10 {
                // Por si la app se cierra a medio show: se reabre donde iba.
                ultimaPosicion = ahora
                cambiarShow { $0.posicion = r.t }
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
        Bitacora.compartido.anotar("Timeline \(tl.nombre) playing from \(Self.tiempo(t)).")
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
            falla = "Couldn't read the audio file \(nombre)."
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
