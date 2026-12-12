// Cuida que la salida no pierda cuadros. Con calor, baja la carga antes de que iPadOS baje la velocidad del
// chip: primero apaga la vista previa del iPad (dibuja todo el mapeo otra vez) y después baja la resolución
// de los shaders. Con poca memoria, suelta lo que no se está usando.
import Foundation
import Observation
import QuartzCore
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
                Bitacora.compartido.anotar("Heat: \(Vigilante.nombre(t)).")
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

    /// La resolución de los shaders: completa, 3/4 con calor serio y la mitad con calor crítico, por lo que
    /// pida la carga de la GPU.
    var escalaDeShaders: Double {
        let calor = switch termico {
        case .serious: 0.75
        case .critical: 0.5
        default: 1.0
        }
        return calor * Self.escalones[escalon]
    }

    // MARK: Carga de la GPU

    /// Los pasos en que baja la resolución de los shaders cuando la GPU no alcanza (en área, cada uno ~70 %).
    private static let escalones = [1.0, 0.85, 0.71, 0.6, 0.5, 0.42, 0.35]
    @ObservationIgnored private var escalon = 0
    @ObservationIgnored private var ventana = (inicio: 0.0, ocupado: 0.0)
    @ObservationIgnored private var calma = 0

    /// Cada cuadro dibujado dice cuánto tardó la GPU. Cada medio segundo se ve qué fracción del tiempo estuvo
    /// ocupada: arriba de 85 % los shaders bajan un paso de resolución (dos si ya no alcanza); cuando sobra
    /// tanto que el paso de arriba también cabría con holgura, y así dos segundos seguidos, suben uno.
    func medirGPU(_ segundos: Double) {
        guard segundos > 0, segundos < 1 else { return }
        let ahora = CACurrentMediaTime()
        if ventana.inicio == 0 { ventana.inicio = ahora }
        ventana.ocupado += segundos
        let largo = ahora - ventana.inicio
        guard largo >= 0.5 else { return }
        let carga = ventana.ocupado / largo
        ventana = (ahora, 0)
        let antes = escalon
        let e = Self.escalones
        if carga > 0.85 {
            escalon = min(escalon + (carga > 1.2 ? 2 : 1), e.count - 1)
            calma = 0
        } else if escalon > 0, carga * pow(e[escalon - 1] / e[escalon], 2) < 0.7 {
            calma += 1
            if calma >= 4 { (escalon, calma) = (escalon - 1, 0) }
        } else {
            calma = 0
        }
        if escalon != antes {
            Bitacora.compartido.anotar("GPU at \(Int((carga * 100).rounded())) %: shaders now at \(Int((e[escalon] * 100).rounded())) % resolution.")
        }
    }

    /// Qué está haciendo ahora, para el panel; vacío si nada.
    var medidas: String {
        switch termico {
        case .serious: "Serious heat: the iPad preview is paused and shaders run at 3/4 resolution."
        case .critical: "Critical heat: the iPad preview is paused and shaders run at half resolution. Give the iPad some air."
        default: ""
        }
    }

    private func liberar() {
        avisosDeMemoria += 1
        Motor.compartido?.liberar(dejando: Proyecto.compartido.mapeosEnUso)
        Bitacora.compartido.anotar("iOS warned that memory is low; unused resources were released. \(Bitacora.megas(Int64(os_proc_available_memory()))) left.")
    }

    static func nombre(_ t: ProcessInfo.ThermalState) -> String {
        switch t {
        case .nominal: "normal"
        case .fair: "warm"
        case .serious: "serious"
        case .critical: "critical"
        @unknown default: "unknown"
        }
    }
}
