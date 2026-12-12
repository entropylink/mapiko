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

    /// La resolución de los shaders por el calor: completa, 3/4 con calor serio y la mitad con calor crítico.
    var escalaTermica: Double {
        switch termico {
        case .serious: 0.75
        case .critical: 0.5
        default: 1
        }
    }

    // MARK: Carga de la GPU

    /// Del mejor al más ligero: a qué fracción del tamaño se dibujan los shaders (y MetalFX los agranda) y cada
    /// cuántos cuadros se dibujan de nuevo. El costo es proporcional a los pixeles por segundo: escala² / cuadros.
    /// Primero se baja un poco la resolución (con MetalFX se sigue viendo nítido); luego se dibujan a la mitad
    /// de cuadros (30 por segundo, la proyección sigue a 60); y solo al final, resolución más baja.
    private static let niveles: [(escala: Double, cada: Int)] = [(1, 1), (0.87, 1), (0.75, 1), (0.75, 2), (0.62, 2), (0.5, 2)]
    private static func costo(_ n: Int) -> Double { niveles[n].escala * niveles[n].escala / Double(niveles[n].cada) }
    /// Qué fracción del tiempo de la GPU pueden ocupar los shaders: lo demás es para juntar las superficies en
    /// el proyector y en el iPad, y para que sobre (si la GPU va al 100 %, los cuadros llegan tarde).
    private static let presupuesto = 0.6
    @ObservationIgnored private var nivel = 0
    @ObservationIgnored private var ventana = (inicio: 0.0, ocupado: 0.0)
    @ObservationIgnored private var holgura = 0

    /// La fracción del tamaño a la que se dibujan los shaders ahora, por la carga.
    var escalaPorCarga: Double { Self.niveles[nivel].escala }
    /// Cuánto puede reusarse el último cuadro de un shader: 12 ms dibuja cada cuadro a 60 Hz; 25 ms, uno sí y uno no.
    var intervaloDeShaders: Double { Self.niveles[nivel].cada == 1 ? 0.012 : 0.025 }

    /// Cada cuadro dice cuánto tardó la GPU en sus shaders (van en su propio paquete de trabajo, así que no se
    /// cuenta lo demás). Cada medio segundo se ve qué fracción del tiempo ocuparon. Si pasan del presupuesto,
    /// se va de inmediato al mejor nivel que sí cabe; si sobra tanto que el de arriba cabría con holgura un
    /// segundo seguido, se sube uno.
    func medirShaders(_ segundos: Double) {
        guard segundos >= 0, segundos < 1 else { return }
        let ahora = CACurrentMediaTime()
        if ventana.inicio == 0 { ventana.inicio = ahora }
        ventana.ocupado += segundos
        let largo = ahora - ventana.inicio
        guard largo >= 0.5 else { return }
        let carga = ventana.ocupado / largo
        ventana = (ahora, 0)
        let antes = nivel
        // Lo que costaría cada nivel, con lo medido en el actual.
        func prevista(_ n: Int) -> Double { carga * Self.costo(n) / Self.costo(antes) }
        if carga > Self.presupuesto {
            nivel = (nivel..<Self.niveles.count).first { prevista($0) <= Self.presupuesto } ?? Self.niveles.count - 1
            holgura = 0
        } else if nivel > 0, prevista(nivel - 1) <= Self.presupuesto * 0.85 {
            holgura += 1
            if holgura >= 2 { (nivel, holgura) = (nivel - 1, 0) }
        } else {
            holgura = 0
        }
        if nivel != antes {
            let n = Self.niveles[nivel]
            Bitacora.compartido.anotar("Shaders took \(Int((carga * 100).rounded())) % of the GPU: now at \(Int((n.escala * 100).rounded())) % size, \(n.cada == 1 ? "every frame" : "every other frame").")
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
