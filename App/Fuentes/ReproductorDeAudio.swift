// Las pistas de audio de la timeline. Cada una es un reproductor con su ecualizador de cuatro bandas, mezclado
// a la salida de audio del iPad (el proyector por HDMI, si lo tiene). Sigue a la aguja: se acomoda al reproducir,
// pausar, mover la aguja o saltar con un marcador, y cada 100 ms se corrige si se desfasó. Mientras suena, los
// shaders oyen esto en lugar del micrófono.
import AVFoundation
import MapikoCore
import Observation
import QuartzCore
import os

private let registro = Logger(subsystem: "mx.entropy.mapiko", category: "reproductor")

@Observable
final class ReproductorDeAudio {
    static let compartido = ReproductorDeAudio()

    /// Hay alguna pista sonando (o a punto de empezar).
    private(set) var sonando = false
    /// La forma de onda de cada archivo, 100 picos por segundo, para dibujarla.
    private(set) var ondas: [String: [Float]] = [:]

    @ObservationIgnored private let motor = AVAudioEngine()
    @ObservationIgnored private let anillo = AnilloDeAudio()
    @ObservationIgnored private var voces: [Int: Voz] = [:]
    @ObservationIgnored private var leyendo: Set<String> = []
    @ObservationIgnored private var conTap = false
    /// Los archivos que no se pudieron abrir, y si la salida no arranca, cuándo volver a intentar.
    @ObservationIgnored private var ilegibles: Set<String> = []
    @ObservationIgnored private var siguienteIntento: CFTimeInterval = 0
    @ObservationIgnored private var fallando = false

    private final class Voz {
        let nodo = AVAudioPlayerNode()
        let eq = AVAudioUnitEQ(numberOfBands: 4)
        let archivo: AVAudioFile
        let nombre: String
        /// El segundo del archivo desde el que se programó lo que suena; nada si no hay nada programado.
        var desde: Double?

        init(_ archivo: AVAudioFile, _ nombre: String) {
            (self.archivo, self.nombre) = (archivo, nombre)
            let tipos: [AVAudioUnitEQFilterType] = [.lowShelf, .parametric, .parametric, .highShelf]
            for (i, b) in eq.bands.enumerated() {
                b.filterType = tipos[i]
                b.frequency = Float(PistaDeAudio.bandas[i])
                b.bandwidth = 1
                b.gain = 0
                b.bypass = false
            }
        }
    }

    private init() {}

    /// Lo que suena, para los shaders.
    func cuadro() -> CuadroDeAudio {
        let (m, f) = anillo.leer()
        return CuadroDeAudio(muestras: m, frecuencia: f)
    }

    /// Kick, snare, hats, bajo, melodía y nivel de lo que suena, de 0 a 1.
    func senales() -> [Senal: Double] { anillo.senales() }

    /// Lo que dura un archivo de audio, en segundos.
    static func duracion(_ url: URL) -> Double? {
        guard let f = try? AVAudioFile(forReading: url), f.processingFormat.sampleRate > 0 else { return nil }
        return Double(f.length) / f.processingFormat.sampleRate
    }

    /// Pone a sonar lo que dice la timeline en el segundo `t`, o calla todo.
    func sincronizar(_ tl: Timeline?, en t: Double, reproduciendo: Bool) {
        guard reproduciendo, let tl else {
            callar()
            return
        }
        let pistas = tl.audios.filter { !$0.silenciada }
        for (id, v) in voces where !pistas.contains(where: { $0.id == id && $0.archivo == v.nombre }) {
            quitar(id)
        }
        guard !pistas.isEmpty else {
            callar()
            return
        }
        guard arrancar() else { return }
        var alguna = false
        for p in pistas {
            guard let v = voz(p) else { continue }
            v.nodo.volume = Float(min(max(p.volumen, 0), 1))
            for (i, g) in p.eq.prefix(4).enumerated() { v.eq.bands[i].gain = Float(min(max(g, -12), 12)) }
            if let x = p.enArchivo(t) {
                alguna = true
                if let ahora = posicion(v), abs(ahora - x) < 0.06 { continue }
                programar(v, desde: x, a: nil)
            } else if p.inicio > t, p.inicio - t < 0.2 {
                // Empieza antes de la siguiente vuelta: se programa a su hora exacta.
                alguna = true
                if v.desde != 0 || !v.nodo.isPlaying { programar(v, desde: 0, a: CACurrentMediaTime() + p.inicio - t) }
            } else if v.desde != nil {
                v.nodo.stop()
                v.desde = nil
            }
        }
        sonando = alguna
    }

    private func callar() {
        for v in voces.values {
            v.nodo.stop()
            v.desde = nil
        }
        if motor.isRunning { motor.pause() }
        sonando = false
    }

    /// Enciende la salida. Si nadie ha abierto el audio, se abre para reproducir; si el micrófono ya lo abrió
    /// para grabar y reproducir, se deja así.
    private func arrancar() -> Bool {
        if motor.isRunning { return true }
        guard CACurrentMediaTime() >= siguienteIntento else { return false }
        let sesion = AVAudioSession.sharedInstance()
        do {
            if sesion.category != .playAndRecord && sesion.category != .playback {
                try sesion.setCategory(.playback, options: [.mixWithOthers])
            }
            try sesion.setActive(true)
            let mezcla = motor.mainMixerNode
            if !conTap {
                mezcla.installTap(onBus: 0, bufferSize: 1024, format: mezcla.outputFormat(forBus: 0), block: Self.alSonar(anillo))
                conTap = true
            }
            try motor.start()
            fallando = false
            return true
        } catch {
            registro.error("no arrancó la salida de audio: \(error.localizedDescription, privacy: .public)")
            // Se pide diez veces por segundo: se intenta cada 2 s y se avisa una vez.
            siguienteIntento = CACurrentMediaTime() + 2
            if !fallando { Bitacora.compartido.anotar("Couldn't play the timeline audio: \(error.localizedDescription)") }
            fallando = true
            return false
        }
    }

    private func voz(_ p: PistaDeAudio) -> Voz? {
        if let v = voces[p.id] { return v }
        guard !ilegibles.contains(p.archivo) else { return nil }
        let url = Proyecto.carpetaDeMedios.appending(path: p.archivo)
        guard let archivo = try? AVAudioFile(forReading: url) else {
            registro.error("no se pudo abrir \(p.archivo, privacy: .public)")
            ilegibles.insert(p.archivo)
            return nil
        }
        let v = Voz(archivo, p.archivo)
        motor.attach(v.nodo)
        motor.attach(v.eq)
        motor.connect(v.nodo, to: v.eq, format: archivo.processingFormat)
        motor.connect(v.eq, to: motor.mainMixerNode, format: archivo.processingFormat)
        voces[p.id] = v
        return v
    }

    /// Un archivo que cambió o se borró (`nil`, todos: se abrió otro show): la próxima vez se lee de nuevo.
    func olvidar(_ nombre: String?) {
        for (id, v) in voces where nombre == nil || v.nombre == nombre { quitar(id) }
        guard let nombre else {
            (ondas, leyendo, ilegibles) = ([:], [], [])
            return
        }
        ondas[nombre] = nil
        leyendo.remove(nombre)
        ilegibles.remove(nombre)
    }

    private func quitar(_ id: Int) {
        guard let v = voces.removeValue(forKey: id) else { return }
        v.nodo.stop()
        motor.detach(v.nodo)
        motor.detach(v.eq)
    }

    /// Desde el segundo `x` del archivo; ya, o a la hora `a` (en el reloj de CACurrentMediaTime).
    private func programar(_ v: Voz, desde x: Double, a hora: CFTimeInterval?) {
        v.nodo.stop()
        let inicio = AVAudioFramePosition(x * v.archivo.processingFormat.sampleRate)
        guard inicio < v.archivo.length else {
            v.desde = nil
            return
        }
        v.nodo.scheduleSegment(v.archivo, startingFrame: inicio, frameCount: AVAudioFrameCount(v.archivo.length - inicio), at: nil)
        v.desde = x
        if let hora {
            v.nodo.play(at: AVAudioTime(hostTime: AVAudioTime.hostTime(forSeconds: hora)))
        } else {
            v.nodo.play()
        }
    }

    /// El segundo del archivo que está sonando.
    private func posicion(_ v: Voz) -> Double? {
        guard let d = v.desde, v.nodo.isPlaying, let nt = v.nodo.lastRenderTime,
              let pt = v.nodo.playerTime(forNodeTime: nt), pt.sampleRate > 0 else { return nil }
        return d + Double(pt.sampleTime) / pt.sampleRate
    }

    /// La forma de onda del archivo. La primera vez se lee aparte y llega después.
    func onda(_ archivo: String) -> [Float]? {
        if let o = ondas[archivo] { return o }
        if !leyendo.contains(archivo) {
            leyendo.insert(archivo)
            let url = Proyecto.carpetaDeMedios.appending(path: archivo)
            Task.detached(priority: .utility) {
                let p = Self.leerPicos(url)
                await MainActor.run { ReproductorDeAudio.compartido.guardarOnda(archivo, p) }
            }
        }
        return nil
    }

    private func guardarOnda(_ archivo: String, _ p: [Float]) {
        ondas[archivo] = p
    }

    /// 100 picos por segundo, leyendo de a un segundo para no cargar la canción entera.
    private nonisolated static func leerPicos(_ url: URL) -> [Float] {
        guard let f = try? AVAudioFile(forReading: url) else { return [] }
        let formato = f.processingFormat
        let bloque = max(Int(formato.sampleRate / 100), 1)
        let capacidad = AVAudioFrameCount(bloque * 100)
        guard let buf = AVAudioPCMBuffer(pcmFormat: formato, frameCapacity: capacidad) else { return [] }
        var r: [Float] = []
        while f.framePosition < f.length {
            do { try f.read(into: buf, frameCount: capacidad) } catch { break }
            let n = Int(buf.frameLength)
            guard n > 0, let canales = buf.floatChannelData else { break }
            var mono = [Float](repeating: 0, count: n)
            for c in 0..<Int(formato.channelCount) {
                for i in 0..<n { mono[i] = max(mono[i], abs(canales[c][i])) }
            }
            r += picos(mono, porBloque: bloque)
        }
        return r
    }

    /// El tap corre en el hilo del audio: se crea fuera del actor principal.
    private nonisolated static func alSonar(_ anillo: AnilloDeAudio) -> AVAudioNodeTapBlock {
        { buffer, _ in anillo.escribir(buffer) }
    }
}
