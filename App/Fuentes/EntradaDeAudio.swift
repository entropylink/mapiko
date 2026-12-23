// Lo que oyen los shaders: el micrófono del iPad o, si está conectada, la interfaz de audio USB (iPadOS usa
// la última que se conectó). Se enciende sola la primera vez que un shader pide audio. La onda y el espectro
// los saca MapikoCore (Audio.swift), que se prueba en Windows.
import AVFoundation
import MapikoCore
import Observation
import QuartzCore
import UIKit
import os

private let registro = Logger(subsystem: "mx.entropy.mapiko", category: "audio")

/// Las últimas muestras, en mono, y las señales por instrumento (kick, snare…). Lo escribe el hilo del audio y
/// lo lee el del dibujo.
nonisolated final class AnilloDeAudio: @unchecked Sendable {
    private let cerrojo = NSLock()
    private var muestras: [Float] = []
    private var frecuencia = 48000.0
    private var pistas = AnalizadorDePistas()

    func escribir(_ b: AVAudioPCMBuffer) {
        guard let canales = b.floatChannelData else { return }
        let n = Int(b.frameLength), k = Int(b.format.channelCount)
        guard n > 0, k > 0 else { return }
        var mono = [Float](repeating: 0, count: n)
        for c in 0..<k {
            for i in 0..<n { mono[i] += canales[c][i] }
        }
        if k > 1 { for i in 0..<n { mono[i] /= Float(k) } }
        cerrojo.lock()
        muestras += mono
        if muestras.count > 4096 { muestras.removeFirst(muestras.count - 4096) }
        frecuencia = b.format.sampleRate
        pistas.procesar(mono, frecuencia: frecuencia)
        cerrojo.unlock()
    }

    func senales() -> [Senal: Double] {
        cerrojo.lock()
        defer { cerrojo.unlock() }
        return pistas.valores
    }

    func leer() -> (muestras: [Float], frecuencia: Double) {
        cerrojo.lock()
        defer { cerrojo.unlock() }
        return (muestras, frecuencia)
    }
}

@Observable
final class EntradaDeAudio {
    static let compartido = EntradaDeAudio()

    private(set) var encendida = false
    /// Sin permiso del micrófono: hay que darlo en Ajustes.
    private(set) var sinPermiso = false
    /// De dónde entra: "Micrófono del iPad", el nombre de la interfaz USB…
    private(set) var origen = ""
    private(set) var falla: String?

    @ObservationIgnored private let motor = AVAudioEngine()
    @ObservationIgnored private let anillo = AnilloDeAudio()
    @ObservationIgnored private var avisos: [any NSObjectProtocol] = []
    @ObservationIgnored private var ultimoUso: CFTimeInterval = 0
    /// Si falló, cuándo se vuelve a intentar.
    @ObservationIgnored private var siguienteIntento: CFTimeInterval = 0

    private init() {}

    /// Lo que se oyó, con la ganancia del show.
    func cuadro(ganancia: Double) -> CuadroDeAudio {
        let (m, f) = anillo.leer()
        return CuadroDeAudio(muestras: m, frecuencia: f, ganancia: ganancia)
    }

    /// Kick, snare, hats, bajo, melodía y nivel de lo que se oye, de 0 a 1.
    func senales() -> [Senal: Double] { anillo.senales() }

    /// Lo llama cada shader que oye, en cada cuadro.
    func encender() {
        let ahora = CACurrentMediaTime()
        ultimoUso = ahora
        guard !encendida, ahora >= siguienteIntento else { return }
        encendida = true
        Task { [self] in
            guard await AVAudioApplication.requestRecordPermission() else {
                sinPermiso = true
                return
            }
            let sesion = AVAudioSession.sharedInstance()
            do {
                // Sin procesar (measurement): el espectro sale como suena, sin control automático de volumen.
                try sesion.setCategory(.playAndRecord, mode: .measurement, options: [.mixWithOthers, .defaultToSpeaker])
                try sesion.setActive(true)
            } catch {
                falla = "Couldn't open audio: \(error.localizedDescription)"
                siguienteIntento = CACurrentMediaTime() + 10
                encendida = false
                return
            }
            // Al conectar o quitar una interfaz, el motor se detiene y cambia de formato: se vuelve a arrancar.
            let centro = NotificationCenter.default
            avisos.append(centro.addObserver(forName: .AVAudioEngineConfigurationChange, object: motor, queue: .main) { _ in
                MainActor.assumeIsolated { EntradaDeAudio.compartido.arrancar() }
            })
            avisos.append(centro.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { EntradaDeAudio.compartido.leerOrigen() }
            })
            // Una llamada, Siri u otra app le quitan el audio a Mapiko: al terminar hay que volver a pedirlo, si no
            // los shaders se quedan sordos el resto del show.
            for n in [AVAudioSession.interruptionNotification, AVAudioSession.mediaServicesWereResetNotification,
                      UIApplication.didBecomeActiveNotification] {
                avisos.append(centro.addObserver(forName: n, object: nil, queue: .main) { a in
                    let empieza = (a.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue
                    guard !empieza else { return }
                    MainActor.assumeIsolated { EntradaDeAudio.compartido.volver() }
                })
            }
            arrancar()
        }
    }

    private func volver() {
        guard encendida, !motor.isRunning else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        arrancar()
    }

    /// Si nadie oye en cinco minutos, el micrófono se apaga: oír y analizar también calienta. Vuelve solo.
    func revisarUso(_ ahora: CFTimeInterval) {
        guard encendida, !sinPermiso, ultimoUso > 0, ahora - ultimoUso > 300 else { return }
        motor.inputNode.removeTap(onBus: 0)
        motor.stop()
        avisos.forEach { NotificationCenter.default.removeObserver($0) }
        avisos = []
        encendida = false
        Bitacora.compartido.anotar("Audio input off: nothing is listening.")
    }

    private func arrancar() {
        motor.stop()
        let entrada = motor.inputNode
        entrada.removeTap(onBus: 0)
        let formato = entrada.outputFormat(forBus: 0)
        guard formato.sampleRate > 0, formato.channelCount > 0 else {
            falla = "No audio input available."
            return
        }
        entrada.installTap(onBus: 0, bufferSize: 1024, format: formato, block: Self.alOir(anillo))
        do {
            try motor.start()
            falla = nil
        } catch {
            registro.error("no arrancó el audio: \(error.localizedDescription, privacy: .public)")
            falla = "Couldn't start listening: \(error.localizedDescription)"
        }
        leerOrigen()
    }

    private func leerOrigen() {
        let nuevo = AVAudioSession.sharedInstance().currentRoute.inputs.first?.portName ?? ""
        if nuevo != origen { Bitacora.compartido.anotar("Audio input: \(nuevo.isEmpty ? "none" : nuevo).") }
        origen = nuevo
    }

    /// El tap corre en el hilo del audio: se crea fuera del actor principal.
    private nonisolated static func alOir(_ anillo: AnilloDeAudio) -> AVAudioNodeTapBlock {
        { buffer, _ in anillo.escribir(buffer) }
    }
}
