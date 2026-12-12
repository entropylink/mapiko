// Los controles de las entradas de un shader ISF o de un Material de MadMapper (las INPUTS de su encabezado):
// deslizadores, interruptores, menús, colores y botones. Lo que se mueve se guarda en la superficie, con deshacer.
import MapikoCore
import SwiftUI
import UIKit

struct ControlesDeShader: View {
    let capa: CapaDeMapeo
    /// Los del efecto de la superficie, o los de su contenido.
    let efecto: Bool
    let ruta: String
    private let proyecto = Proyecto.compartido

    private var titulo: String {
        (efecto ? "Effect: " : "Shader: ") + nombreDeShader(ruta)
    }

    var body: some View {
        Section(titulo) {
            if let motor = Motor.compartido?.isf {
                switch motor.encabezado(ruta, revision: proyecto.revision) {
                case .failure(let f):
                    Text(f.errorDescription ?? "Couldn't read").foregroundStyle(.red)
                case .success(let isf):
                    if let e = motor.errores[ruta] {
                        Text("Doesn't compile. \(e)")
                            .font(.footnote.monospaced())
                            .foregroundStyle(.red)
                            .textSelection(.enabled)
                    }
                    let valores = valoresPorDefecto(isf.entradas).merging(efecto ? capa.parametrosDelEfecto : capa.parametros) { _, b in b }
                    if isf.entradas.contains(where: { senal(de: $0, enlaces: enlaces) != nil }) {
                        MedidoresDeAudio(motor: motor)
                    }
                    ForEach(isf.entradas.filter { !$0.oculta && $0.nombre != isf.entradaDeEfecto }, id: \.nombre) { e in
                        control(e, valores[e.nombre] ?? [0], motor: motor)
                    }
                    if isf.entradas.contains(where: { $0.tipo == .image && $0.nombre != isf.entradaDeEfecto }) {
                        Text("Image inputs still come through black.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Button(efecto ? "Remove Effect" : "Reset to Defaults", role: efecto ? .destructive : nil) {
                proyecto.cambiar { m in
                    guard let i = m.indice(capa.id) else { return }
                    if efecto {
                        m.capas[i].efecto = nil
                        m.capas[i].parametrosDelEfecto = [:]
                        m.capas[i].enlacesDeAudioDelEfecto = [:]
                    } else {
                        m.capas[i].parametros = [:]
                        m.capas[i].enlacesDeAudio = [:]
                    }
                }
            }
        }
    }

    private var enlaces: [String: Senal] { efecto ? capa.enlacesDeAudioDelEfecto : capa.enlacesDeAudio }

    /// Un menú para que el audio mueva la entrada: kick, snare, hats, bass, melody o level. Las que se llaman
    /// como una señal (mat_kick…) ya la siguen solas.
    private func menuDeAudio(_ e: EntradaISF) -> some View {
        let actual = senal(de: e, enlaces: enlaces)
        let automatica = e.tipo == .float ? senalAutomatica(paraEntrada: e.nombre) : nil
        return Menu {
            Picker("Audio", selection: Binding(get: { actual ?? .ninguna }, set: { nueva in
                // Volver a la señal de su nombre no se guarda: así sigue el nombre si cambia.
                let guardada: Senal? = nueva == (automatica ?? .ninguna) ? nil : nueva
                proyecto.enlazarAudio(capa.id, efecto: efecto, e.nombre, guardada)
            })) {
                Text("Off").tag(Senal.ninguna)
                ForEach(Senal.allCases.filter { $0 != .ninguna }, id: \.self) { s in
                    Text(s.titulo + (s == automatica ? " (auto)" : "")).tag(s)
                }
            }
        } label: {
            Label(actual?.titulo ?? "Audio", systemImage: actual == nil ? "waveform.slash" : "waveform")
                .font(.caption.weight(.semibold))
                .foregroundStyle(actual == nil ? Color.secondary : Marca.lima)
        }
        .accessibilityLabel("Audio for \(e.etiqueta ?? e.nombre)")
    }

    private func poner(_ nombre: String, _ v: [Double]) {
        proyecto.cambiarParametro(capa.id, efecto: efecto, nombre, v)
    }

    @ViewBuilder
    private func control(_ e: EntradaISF, _ v: [Double], motor: MotorISF) -> some View {
        if proyecto.eligiendoControl {
            aprender(e)
        } else {
            ajustar(e, v, motor: motor)
        }
    }

    /// Con "Aprender MIDI", cada número que se puede mover es un botón para elegirlo.
    @ViewBuilder
    private func aprender(_ e: EntradaISF) -> some View {
        let etiqueta = e.etiqueta ?? e.nombre
        switch e.tipo {
        case .event:
            BotonDeAprender(.disparo(capa: capa.id, efecto: efecto, nombre: e.nombre), etiqueta)
        case .point2d, .floatrange, .color:
            let nombres: [String] = e.tipo == .color ? ["Red", "Green", "Blue", "Alpha"] : e.tipo == .point2d ? ["X", "Y"] : ["From", "To"]
            ForEach(0..<nombres.count, id: \.self) { k in
                BotonDeAprender(.parametro(capa: capa.id, efecto: efecto, nombre: e.nombre, componente: k), "\(etiqueta) · \(nombres[k])")
            }
        case .image, .audio, .audiofft, .curve:
            EmptyView()
        default:
            BotonDeAprender(.parametro(capa: capa.id, efecto: efecto, nombre: e.nombre, componente: 0), etiqueta)
        }
    }

    @ViewBuilder
    private func ajustar(_ e: EntradaISF, _ v: [Double], motor: MotorISF) -> some View {
        let etiqueta = e.etiqueta ?? e.nombre
        switch e.tipo {
        case .float:
            deslizador(etiqueta, v, 0, e.minimo?.first ?? 0, e.maximo?.first ?? 1, audio: e) { poner(e.nombre, $0) }
        case .bool:
            Toggle(etiqueta, isOn: Binding(get: { (v.first ?? 0) != 0 }, set: { poner(e.nombre, [$0 ? 1 : 0]) }))
        case .event:
            Button(etiqueta) { motor.disparar(MotorISF.clave(capa.id, escena: proyecto.escenas.editada, efecto: efecto, ruta: ruta), e.nombre) }
        case .long:
            let valores = e.valores ?? []
            let actual = Int((v.first ?? 0).rounded())
            Menu {
                ForEach(Array(valores.enumerated()), id: \.offset) { k, x in
                    Button(Self.texto(e, k, x)) { poner(e.nombre, [Double(x)]) }
                }
            } label: {
                LabeledContent(etiqueta, value: valores.firstIndex(of: actual).map { Self.texto(e, $0, actual) } ?? "\(actual)")
            }
        case .int:
            let x = Int((v.first ?? 0).rounded())
            let lo = Int(e.minimo?.first ?? 0), hi = max(Int(e.maximo?.first ?? 10), lo)
            Stepper(value: Binding(get: { x }, set: { poner(e.nombre, [Double($0)]) }), in: lo...hi) {
                LabeledContent(etiqueta, value: "\(x)")
            }
        case .color:
            HStack {
                menuDeAudio(e)
                ColorPicker(etiqueta, selection: Binding(get: {
                Color(red: Self.at(v, 0), green: Self.at(v, 1), blue: Self.at(v, 2), opacity: v.count > 3 ? v[3] : 1)
            }, set: { c in
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                UIColor(c).getRed(&r, green: &g, blue: &b, alpha: &a)
                poner(e.nombre, [r, g, b, a].map { Double($0) })
            }))
            }
        case .point2d, .floatrange:
            let nombres = e.tipo == .point2d ? ["X", "Y"] : ["From", "To"]
            ForEach(0..<2, id: \.self) { k in
                deslizador("\(etiqueta) · \(nombres[k])", v, k, Self.at(e.minimo ?? [], k), e.maximo.map { Self.at($0, k) } ?? 1) { nuevo in
                    var w = v
                    while w.count < 2 { w.append(0) }
                    w[k] = nuevo[k]
                    poner(e.nombre, w)
                }
            }
        case .image, .audio, .audiofft, .curve:
            EmptyView()
        }
    }

    /// Un deslizador para el componente `k` de un valor.
    private func deslizador(_ etiqueta: String, _ v: [Double], _ k: Int, _ minimo: Double, _ maximo: Double,
                            audio: EntradaISF? = nil, _ cambiar: @escaping ([Double]) -> Void) -> some View {
        let (lo, hi) = minimo < maximo ? (minimo, maximo) : (0, 1)
        let x = min(max(Self.at(v, k), lo), hi)
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(etiqueta)
                Spacer()
                if let e = audio { menuDeAudio(e) }
                Text(String(format: "%.2f", x)).foregroundStyle(.secondary).monospacedDigit()
            }
            Deslizador(value: Binding(get: { x }, set: { nuevo in
                var w = v
                while w.count <= k { w.append(0) }
                w[k] = nuevo
                cambiar(w)
            }), in: lo...hi)
        }
    }

    private static func at(_ v: [Double], _ k: Int) -> Double {
        k < v.count ? v[k] : 0
    }

    private static func texto(_ e: EntradaISF, _ k: Int, _ x: Int) -> String {
        if let t = e.etiquetas, k < t.count { return t[k] }
        return "\(x)"
    }
}

extension Senal {
    var titulo: String {
        switch self {
        case .kick: "Kick"
        case .snare: "Snare"
        case .hats: "Hats"
        case .bajo: "Bass"
        case .melodia: "Melody"
        case .nivel: "Level"
        case .ninguna: "Off"
        }
    }
}

/// Lo que se oye ahora, una barra por señal, para ver qué está detectando antes de enlazarla.
private struct MedidoresDeAudio: View {
    let motor: MotorISF

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { _ in
            let v = motor.senalesDeAudio()
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Senal.allCases.filter { $0 != .ninguna }, id: \.self) { s in
                    VStack(spacing: 4) {
                        GeometryReader { g in
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 3).fill(.quaternary)
                                RoundedRectangle(cornerRadius: 3).fill(Marca.lima)
                                    .frame(height: g.size.height * min(max(v[s] ?? 0, 0), 1))
                            }
                        }
                        .frame(height: 36)
                        Text(s.titulo).font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Audio meters")
        }
        .padding(.vertical, 4)
    }
}
