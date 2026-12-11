// Cuida que la salida no pierda cuadros. Con calor, baja la carga antes de que iPadOS baje la velocidad del
// chip: primero apaga la vista previa del iPad (dibuja todo el mapeo otra vez) y después baja la resolución
// de los shaders. Con poca memoria, suelta lo que no se está usando.
import Foundation
import Observation
import UIKit
import os

@Observable
final class Vigilante {
    static let compartido = Vigilante()

    private(set) var termico = ProcessInfo.processInfo.thermalState
    /// Cuántas veces avisó iOS que faltaba memoria desde que se abrió la app.
    private(set) var avisosDeMemoria = 0
    @ObservationIgnored private var avisos: [any NSObjectProtocol] = []

    private init() {
        let centro = NotificationCenter.default
        avisos.append(centro.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                let t = ProcessInfo.processInfo.thermalState
                Vigilante.compartido.termico = t
                Bitacora.compartido.anotar("Calor: \(Vigilante.nombre(t)).")
            }
        })
        avisos.append(centro.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Vigilante.compartido.liberar() }
        })
    }

    /// Con calor serio, la vista previa del iPad se detiene; el proyector sigue.
    var vistaPreviaEnPausa: Bool {
        termico == .serious || termico == .critical
    }

    /// La resolución de los shaders: completa, 3/4 con calor serio y la mitad con calor crítico.
    var escalaDeShaders: Double {
        switch termico {
        case .serious: 0.75
        case .critical: 0.5
        default: 1
        }
    }

    /// Qué está haciendo ahora, para el panel; vacío si nada.
    var medidas: String {
        switch termico {
        case .serious: "Calor serio: la vista previa del iPad está en pausa y los shaders van a 3/4 de resolución."
        case .critical: "Calor crítico: la vista previa del iPad está en pausa y los shaders van a la mitad de resolución. Dale aire al iPad."
        default: ""
        }
    }

    private func liberar() {
        avisosDeMemoria += 1
        Motor.compartido?.liberar(dejando: Proyecto.compartido.mapeo)
        Bitacora.compartido.anotar("iOS avisó que falta memoria; se soltó lo que no se usaba. Quedan \(Bitacora.megas(Int64(os_proc_available_memory()))).")
    }

    static func nombre(_ t: ProcessInfo.ThermalState) -> String {
        switch t {
        case .nominal: "normal"
        case .fair: "tibio"
        case .serious: "serio"
        case .critical: "crítico"
        @unknown default: "desconocido"
        }
    }
}
