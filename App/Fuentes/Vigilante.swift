// Cuida que la salida no pierda cuadros. Con calor, baja la carga antes de que iPadOS baje la velocidad del
// chip: el Termostato (en MapikoCore, probado en Windows) va paso a paso desde que el iPad se entibia, con menos
// GPU para los shaders, los shaders a 30, la vista previa más lenta y luego detenida, y al final el proyector
// a 30. El Modo Frío empieza ya abajo, para shows largos. Mide cuánto cuesta cada shader para avisar de los pesados. Con poca
// memoria, suelta lo que no se está usando.
import Foundation
import MapikoCore
import Observation
import QuartzCore
import UIKit
import os

@Observable
final class Vigilante {
    static let compartido = Vigilante()

    private(set) var termico = ProcessInfo.processInfo.thermalState
    /// Desde cuándo está en el nivel de calor de ahora.
    private(set) var desdeTermico = Date.now
    /// 1 si el último cambio fue a más calor, -1 si se está enfriando, 0 si no ha cambiado desde que abrió.
    private(set) var tendenciaTermica = 0
    /// Cuántas veces avisó iOS que faltaba memoria desde que se abrió la app.
    private(set) var avisosDeMemoria = 0
    @ObservationIgnored private var avisos: [any NSObjectProtocol] = []

    /// Modo Frío, para shows de horas: todo sale a 30 cuadros por segundo (la mitad de trabajo para la GPU) y los
    /// shaders pueden ocupar menos de ella, así el iPad se calienta más lento. Se queda como se dejó.
    var modoFrio = UserDefaults.standard.bool(forKey: "modoFrio") {
        didSet {
            guard modoFrio != oldValue else { return }
            UserDefaults.standard.set(modoFrio, forKey: "modoFrio")
            ponerRitmo()
            Bitacora.compartido.anotar(modoFrio ? "Cool Mode on: 30 fps and less GPU for shaders." : "Cool Mode off.")
        }
    }

    /// A cuántos cuadros por segundo debe ir una pantalla que puede ir a `maximo`.
    func cuadrosPorSegundo(_ maximo: Int) -> Int {
        min(ritmo.salida, maximo)
    }

    /// Lo que deja gastar el Termostato ahora. Solo se escribe cuando cambia.
    private(set) var ritmo = Termostato.pasos[0]
    @ObservationIgnored private var termostato = Termostato()

    private func revisarCalor() {
        let antes = termostato.paso
        termostato.actualizar(Termostato.Calor(rawValue: termico.rawValue) ?? .critico, ahora: CACurrentMediaTime())
        guard termostato.paso != antes else { return }
        ponerRitmo()
        Bitacora.compartido.anotar("Heat control: step \(termostato.paso) of \(Termostato.pasos.count - 1). Projector at \(ritmo.salida) fps, shaders at \(ritmo.shaders) fps with up to \(Int((ritmo.presupuesto * 100).rounded())) % of the GPU.")
    }

    /// Lo que está dejando pasar ahora, para el panel y la bitácora.
    var textoDelRitmo: String {
        "\(modoFrio ? "Cool Mode, " : "")step \(termostato.paso) of \(Termostato.pasos.count - 1) · projector \(ritmo.salida) fps · shaders \(ritmo.shaders) fps, \(Int((escalaPorCarga * escalaTermica * 100).rounded())) % size"
    }

    private func ponerRitmo() {
        let nuevo = termostato.ritmo(frio: modoFrio)
        guard nuevo != ritmo else { return }
        // La resolución de los shaders se queda donde iba: brincar a completa los calentaría de golpe.
        let escala = escalaPorCarga
        ritmo = nuevo
        nivel = niveles.firstIndex { $0.escala <= escala } ?? 0
        holgura = 0
        deShaders.reiniciar()
    }

    private init() {
        ponerRitmo()
        let centro = NotificationCenter.default
        avisos.append(centro.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                let t = ProcessInfo.processInfo.thermalState
                let v = Vigilante.compartido
                guard t != v.termico else { return }
                v.tendenciaTermica = t.rawValue > v.termico.rawValue ? 1 : -1
                v.termico = t
                v.desdeTermico = .now
                Bitacora.compartido.anotar("Heat: \(Vigilante.nombre(t)).")
                v.revisarCalor()
            }
        })
        avisos.append(centro.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Vigilante.compartido.liberar() }
        })
        Task { [self] in
            while true {
                revisarCalor()
                #if !targetEnvironment(macCatalyst)
                Descanso.compartido.revisar()
                #endif
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    /// Con calor serio, la vista previa del iPad se detiene; el proyector sigue.
    var vistaPreviaEnPausa: Bool { ritmo.vista == 0 }

    /// A cuántos cuadros va la vista previa del iPad. Con proyector, el público ve el proyector: la del iPad va
    /// más lento. Sin él, la vista previa es la salida.
    func cuadrosDeVistaPrevia(_ maximo: Int) -> Int {
        EstadoSalida.compartido.info == nil ? cuadrosPorSegundo(maximo) : min(max(ritmo.vista, 10), maximo)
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
    /// Cuando los shaders ya van a 30 (con calor o en Modo Frío), solo baja la resolución.
    private static let nivelesNormales: [(escala: Double, cada: Int)] = [(1, 1), (0.87, 1), (0.75, 1), (0.75, 2), (0.62, 2), (0.5, 2)]
    private static let nivelesFrios: [(escala: Double, cada: Int)] = [(1, 1), (0.87, 1), (0.75, 1), (0.62, 1), (0.5, 1)]
    private var niveles: [(escala: Double, cada: Int)] { ritmo.shaders <= 30 ? Self.nivelesFrios : Self.nivelesNormales }
    private func costo(_ n: Int) -> Double { niveles[n].escala * niveles[n].escala / Double(niveles[n].cada) }
    @ObservationIgnored private var nivel = 0
    @ObservationIgnored private var deShaders = MedidorDeOcupacion()
    @ObservationIgnored private var deTodo = MedidorDeOcupacion()
    /// La fracción del tiempo que la GPU está ocupada con todo lo de Mapiko, para el panel y la bitácora.
    @ObservationIgnored private(set) var usoDeGPU = 0.0
    @ObservationIgnored private var holgura = 0

    /// La fracción del tamaño a la que se dibujan los shaders ahora, por la carga.
    var escalaPorCarga: Double { niveles[min(nivel, niveles.count - 1)].escala }
    /// Cuánto puede reusarse el último cuadro de un shader: 12 ms dibuja cada cuadro a 60 Hz; 25 ms, uno sí y uno no.
    var intervaloDeShaders: Double { ritmo.shaders > 30 && niveles[min(nivel, niveles.count - 1)].cada == 1 ? 0.012 : 0.025 }

    /// Cada paquete de la GPU, de shaders o de lo demás: a qué hora empezó y terminó.
    func medirGPU(de a: Double, a b: Double) {
        if let u = deTodo.anotar(de: a, a: b, ventana: 2) { usoDeGPU = u }
    }

    /// Cada cuadro dice cuándo trabajó la GPU en sus shaders (van en su propio paquete de trabajo, así que no se
    /// cuenta lo demás). Cada medio segundo se ve qué fracción del tiempo ocuparon. Si pasan del presupuesto,
    /// se va de inmediato al mejor nivel que sí cabe; si sobra tanto que el de arriba cabría con holgura tres
    /// segundos seguidos, se sube uno.
    func medirShaders(de a: Double, a b: Double) {
        medirGPU(de: a, a: b)
        guard let carga = deShaders.anotar(de: a, a: b) else { return }
        let antes = nivel
        // Lo que costaría cada nivel, con lo medido en el actual.
        let presupuesto = ritmo.presupuesto
        func prevista(_ n: Int) -> Double { carga * costo(n) / costo(antes) }
        if carga > presupuesto {
            nivel = (nivel..<niveles.count).first { prevista($0) <= presupuesto } ?? niveles.count - 1
            holgura = 0
        } else if nivel > 0, prevista(nivel - 1) <= presupuesto * 0.85 {
            holgura += 1
            if holgura >= 6 { (nivel, holgura) = (nivel - 1, 0) }
        } else {
            holgura = 0
        }
        if nivel != antes {
            let n = niveles[nivel]
            Bitacora.compartido.anotar("Shaders took \(Int((carga * 100).rounded())) % of the GPU: now at \(Int((n.escala * 100).rounded())) % size, \(n.cada == 1 ? "every frame" : "every other frame").")
        }
    }

    /// Qué está haciendo ahora, para el panel; vacío si nada.
    var medidas: String {
        switch termico {
        case .fair: "Warm: shaders get less of the GPU so the iPad stays at this temperature. The projector keeps running."
        case .serious: "Serious heat: the iPad preview is paused, the projector runs at 30 fps and shaders at 3/4 resolution."
        case .critical: "Critical heat: the iPad preview is paused and shaders run at half resolution. Give the iPad some air."
        default: ""
        }
    }

    // MARK: Shaders pesados

    enum Peso: Int, Comparable {
        case ligero, pesado, muyPesado
        static func < (a: Peso, b: Peso) -> Bool { a.rawValue < b.rawValue }
    }

    /// Lo que ha costado cada shader, por nombre de archivo: la fracción de la GPU que ocuparía a 1920×1080 y 60
    /// cuadros por segundo. Se promedia y se guarda entre sesiones, así la galería avisa antes de elegirlo.
    @ObservationIgnored private var costos = UserDefaults.standard.dictionary(forKey: "costosDeShaders") as? [String: Double] ?? [:]
    /// Solo cambia cuando un shader cambia de categoría, no 60 veces por segundo.
    private(set) var pesos: [String: Peso] = {
        let c = UserDefaults.standard.dictionary(forKey: "costosDeShaders") as? [String: Double] ?? [:]
        return c.mapValues { Vigilante.peso(de: $0, antes: .ligero) }
    }()

    static func clave(_ ruta: String) -> String {
        (ruta as NSString).lastPathComponent.lowercased()
    }

    func peso(_ ruta: String) -> Peso { pesos[Self.clave(ruta)] ?? .ligero }
    func costoDeShader(_ ruta: String) -> Double? { costos[Self.clave(ruta)] }

    /// Más de 40 % de la GPU es pesado (ya se le baja la calidad para que quepa); más de 130 %, muy pesado (ni
    /// solo cabe, ni a la mitad de resolución: calienta el iPad en un show largo). Con un margen para que no
    /// brinque de una a otra.
    private static func peso(de c: Double, antes: Peso) -> Peso {
        let m = 0.85
        if c > (antes == .muyPesado ? 1.3 * m : 1.3) { return .muyPesado }
        if c > (antes >= .pesado ? 0.4 * m : 0.4) { return .pesado }
        return .ligero
    }

    /// Cada vez que la GPU termina un shader: cuánto tardó y de cuántos pixeles era.
    func medirShader(_ ruta: String, segundos: Double, pixeles: Int) {
        guard segundos > 0, segundos < 1, pixeles > 0 else { return }
        let k = Self.clave(ruta)
        let c = segundos * 60 * (1920 * 1080) / Double(pixeles)
        let promedio = costos[k].map { $0 + (c - $0) * 0.02 } ?? c
        costos[k] = promedio
        let antes = pesos[k] ?? .ligero
        let ahora = Self.peso(de: promedio, antes: antes)
        guard ahora != antes else { return }
        pesos[k] = ahora
        UserDefaults.standard.set(costos, forKey: "costosDeShaders")
        if ahora > antes {
            let nombre = ((ruta as NSString).lastPathComponent as NSString).deletingPathExtension
            Bitacora.compartido.anotar("\(nombre) is a \(ahora == .muyPesado ? "very heavy" : "heavy") shader: at full quality it would need \(Int((promedio * 100).rounded())) % of the GPU.")
        }
    }

    private func liberar() {
        avisosDeMemoria += 1
        Motor.compartido?.liberar(dejando: Proyecto.compartido.mapeosEnUso)
        Bitacora.compartido.anotar("iOS warned that memory is low; unused resources were released. \(Bitacora.megas(Int64(os_proc_available_memory()))) left.")
    }

    /// iPadOS no les da los grados a las apps: solo cuatro niveles. Este dice cuál, desde qué hora y si va
    /// subiendo o bajando, para saber si el iPad se está enfriando.
    var textoTermico: String {
        let n = "\(Self.nombre(termico)), \(termico.rawValue + 1) of 4"
        let hora = desdeTermico.formatted(date: .omitted, time: .shortened)
        switch tendenciaTermica {
        case 1: return "\(n) · heating up since \(hora)"
        case -1: return "\(n) · cooling down since \(hora)"
        default: return "\(n) · since \(hora)"
        }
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
