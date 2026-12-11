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
        (efecto ? "Efecto: " : "Shader: ") + nombreDeShader(ruta)
    }

    var body: some View {
        Section(titulo) {
            if let motor = Motor.compartido?.isf {
                switch motor.encabezado(ruta, revision: proyecto.revision) {
                case .failure(let f):
                    Text(f.errorDescription ?? "No se pudo leer").foregroundStyle(.red)
                case .success(let isf):
                    if let e = motor.errores[ruta] {
                        Text("No compila. \(e)")
                            .font(.footnote.monospaced())
                            .foregroundStyle(.red)
                            .textSelection(.enabled)
                    }
                    let valores = valoresPorDefecto(isf.entradas).merging(efecto ? capa.parametrosDelEfecto : capa.parametros) { _, b in b }
                    ForEach(isf.entradas.filter { !$0.oculta && $0.nombre != isf.entradaDeEfecto }, id: \.nombre) { e in
                        control(e, valores[e.nombre] ?? [0], motor: motor)
                    }
                    if isf.entradas.contains(where: { $0.tipo == .image && $0.nombre != isf.entradaDeEfecto }) {
                        Text("Las entradas de imagen todavía llegan en negro.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Button(efecto ? "Quitar el efecto" : "Valores por defecto", role: efecto ? .destructive : nil) {
                proyecto.cambiar { m in
                    guard let i = m.indice(capa.id) else { return }
                    if efecto {
                        m.capas[i].efecto = nil
                        m.capas[i].parametrosDelEfecto = [:]
                    } else {
                        m.capas[i].parametros = [:]
                    }
                }
            }
        }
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
            let nombres: [String] = e.tipo == .color ? ["Rojo", "Verde", "Azul", "Alfa"] : e.tipo == .point2d ? ["X", "Y"] : ["Desde", "Hasta"]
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
            deslizador(etiqueta, v, 0, e.minimo?.first ?? 0, e.maximo?.first ?? 1) { poner(e.nombre, $0) }
        case .bool:
            Toggle(etiqueta, isOn: Binding(get: { (v.first ?? 0) != 0 }, set: { poner(e.nombre, [$0 ? 1 : 0]) }))
        case .event:
            Button(etiqueta) { motor.disparar(MotorISF.clave(capa.id, efecto: efecto, ruta: ruta), e.nombre) }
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
            ColorPicker(etiqueta, selection: Binding(get: {
                Color(red: Self.at(v, 0), green: Self.at(v, 1), blue: Self.at(v, 2), opacity: v.count > 3 ? v[3] : 1)
            }, set: { c in
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                UIColor(c).getRed(&r, green: &g, blue: &b, alpha: &a)
                poner(e.nombre, [r, g, b, a].map { Double($0) })
            }))
        case .point2d, .floatrange:
            let nombres = e.tipo == .point2d ? ["X", "Y"] : ["Desde", "Hasta"]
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
                            _ cambiar: @escaping ([Double]) -> Void) -> some View {
        let (lo, hi) = minimo < maximo ? (minimo, maximo) : (0, 1)
        let x = min(max(Self.at(v, k), lo), hi)
        return VStack(alignment: .leading, spacing: 2) {
            LabeledContent(etiqueta, value: String(format: "%.2f", x))
            Slider(value: Binding(get: { x }, set: { nuevo in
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
