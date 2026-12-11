// La entrada MIDI: escucha todos los controladores conectados (USB por el adaptador, o la red) y pasa al
// proyecto cada nota y cada control. Qué hace cada uno lo decide MapikoCore (Show.swift), que se prueba en Windows.
import CoreMIDI
import MapikoCore
import QuartzCore
import Observation
import os

private let registro = Logger(subsystem: "mx.entropy.mapiko", category: "midi")

@Observable
final class EntradaMIDI {
    static let compartido = EntradaMIDI()

    /// Cuántos controladores hay conectados, para enseñarlo en el panel.
    private(set) var fuentes = 0
    /// Sus nombres, como los da iPadOS.
    private(set) var aparatos: [String] = []
    @ObservationIgnored private var nombres: [MIDIEndpointRef: String] = [:]
    @ObservationIgnored private var cliente = MIDIClientRef()
    @ObservationIgnored private var puerto = MIDIPortRef()

    private init() {}

    func arrancar() {
        guard cliente == 0 else { return }
        var estado = MIDIClientCreateWithBlock("Mapiko" as CFString, &cliente, Self.alCambiar())
        guard estado == noErr else {
            registro.error("no se pudo crear el cliente MIDI: \(estado)")
            return
        }
        estado = MIDIInputPortCreateWithProtocol(cliente, "Entrada" as CFString, ._1_0, &puerto, Self.alRecibir())
        guard estado == noErr else {
            registro.error("no se pudo crear el puerto MIDI: \(estado)")
            return
        }
        conectar()
    }

    /// Se conecta a todas las fuentes. Se repite cada vez que se conecta o se desconecta algo.
    private func conectar() {
        let n = MIDIGetNumberOfSources()
        nombres = [:]
        for i in 0..<n {
            let fuente = MIDIGetSource(i)
            MIDIPortDisconnectSource(puerto, fuente)
            // Cada fuente se conecta con su número, para saber de qué controlador llega cada mensaje.
            MIDIPortConnectSource(puerto, fuente, UnsafeMutableRawPointer(bitPattern: UInt(fuente)))
            nombres[fuente] = Self.nombre(fuente) ?? "Controlador \(i + 1)"
        }
        let lista = (0..<n).compactMap { nombres[MIDIGetSource($0)] }
        if lista != aparatos { Bitacora.compartido.anotar("Controladores MIDI: \(lista.isEmpty ? "ninguno" : lista.joined(separator: ", ")).") }
        aparatos = lista
        fuentes = n
    }

    private static func nombre(_ o: MIDIObjectRef) -> String? {
        var s: Unmanaged<CFString>?
        guard MIDIObjectGetStringProperty(o, kMIDIPropertyDisplayName, &s) == noErr, let s else { return nil }
        return s.takeRetainedValue() as String
    }

    // CoreMIDI llama estos bloques desde su propio hilo: se crean fuera del actor principal y de ahí se brinca a él.

    private nonisolated static func alCambiar() -> MIDINotifyBlock {
        { aviso in
            guard aviso.pointee.messageID == .msgSetupChanged else { return }
            Task { @MainActor in EntradaMIDI.compartido.conectar() }
        }
    }

    private nonisolated static func alRecibir() -> MIDIReceiveBlock {
        { lista, origen in
            // La hora se toma aquí, al llegar, para que el tempo del reloj MIDI no tiemble con el brinco.
            let hora = CACurrentMediaTime()
            let (recibidos, tiempos) = Self.eventos(lista)
            guard !recibidos.isEmpty || !tiempos.isEmpty else { return }
            let fuente = origen.map { MIDIEndpointRef(truncatingIfNeeded: UInt(bitPattern: $0)) }
            Task { @MainActor in
                let aparato = fuente.flatMap { EntradaMIDI.compartido.nombres[$0] }
                for t in tiempos {
                    Proyecto.compartido.recibir(t, hora: hora, aparato: aparato)
                }
                for var e in recibidos {
                    e.aparato = aparato
                    Proyecto.compartido.recibir(e)
                }
            }
        }
    }

    /// Los paquetes universales (UMP) de la lista. Un paquete puede traer varios mensajes; cada uno ocupa de
    /// 1 a 4 palabras según su tipo. Aparte van los del reloj MIDI.
    private nonisolated static func eventos(_ lista: UnsafePointer<MIDIEventList>) -> ([EventoMIDI], [TiempoMIDI]) {
        let largo = [1, 1, 1, 2, 2, 4, 1, 1, 2, 2, 2, 3, 3, 4, 4, 4]
        let desplazamiento = MemoryLayout<MIDIEventPacket>.offset(of: \.words)!
        var r: [EventoMIDI] = []
        var tiempos: [TiempoMIDI] = []
        for paquete in lista.unsafeSequence() {
            let n = Int(paquete.pointee.wordCount)
            let palabras = UnsafeRawPointer(paquete).advanced(by: desplazamiento).assumingMemoryBound(to: UInt32.self)
            var i = 0
            while i < n {
                let w = palabras[i]
                if let e = eventoMIDI(ump: w) { r.append(e) } else if let t = tiempoMIDI(ump: w) { tiempos.append(t) }
                i += largo[Int(w >> 28)]
            }
        }
        return (r, tiempos)
    }
}
