// El editor: el cuadro del proyector a escala con el contenido dibujado (la vista previa) y, encima, los
// contornos y los puntos que se arrastran. Las reglas de qué toca el dedo, la soldadura y el imán están
// en MapikoCore (Mapeo.swift) y se prueban en Windows; aquí solo se traducen toques a pixeles del proyector.
import MapikoCore
import SwiftUI
import UIKit

private nonisolated let lima = Color(red: 0.659, green: 0.827, blue: 0)

struct EditorDeMapeo: View {
    @Bindable private var proyecto = Proyecto.compartido
    @State private var tocando = false
    @State private var activo: Activo?
    @State private var deADiez = false

    /// Un arrastre en curso: la regla de MapikoCore, el mapeo de antes (para deshacer) y dónde empezó.
    private struct Activo {
        let arrastre: Arrastre
        let antes: Mapeo
        let inicio: Punto
        var movido = false
    }

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                let l = proyecto.mapeo.lienzo
                let escala = min(Double(geo.size.width) / l.x, Double(geo.size.height) / l.y)
                lienzo(escala: escala)
                    .frame(width: CGFloat(l.x * escala), height: CGFloat(l.y * escala))
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
            controles
        }
    }

    private func lienzo(escala: Double) -> some View {
        let mapeo = proyecto.mapeo
        let seleccion = proyecto.seleccion
        return ZStack {
            PreviaMetal()
            if !proyecto.vistaPrevia {
                Color.black
            }
            Canvas { ctx, _ in
                Self.dibujarGuias(&ctx, mapeo: mapeo, seleccion: seleccion, escala: escala)
            }
            .allowsHitTesting(false)
        }
        .overlay(Rectangle().stroke(Color(white: 0.35), lineWidth: 1))
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { g in mover(g, escala: escala) }
                .onEnded { _ in soltar() }
        )
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { tecla in
            let n = tecla.modifiers.contains(.shift) ? 10.0 : 1.0
            switch tecla.key {
            case .leftArrow: empujar(-n, 0)
            case .rightArrow: empujar(n, 0)
            case .upArrow: empujar(0, -n)
            default: empujar(0, n)
            }
            return .handled
        }
    }

    // MARK: Toques

    private func mover(_ g: DragGesture.Value, escala: Double) {
        let p = Punto(Double(g.location.x) / escala, Double(g.location.y) / escala)
        if !tocando {
            tocando = true
            let inicio = Punto(Double(g.startLocation.x) / escala, Double(g.startLocation.y) / escala)
            // 28 puntos de radio para un dedo, convertidos a pixeles del proyector.
            let toque = proyecto.mapeo.tocar(inicio, radio: 28 / escala, elegida: proyecto.seleccion?.id)
            proyecto.seleccion = toque
            if let toque, let a = Arrastre(proyecto.mapeo, toque) {
                activo = Activo(arrastre: a, antes: proyecto.mapeo, inicio: inicio)
            }
            return
        }
        guard var a = activo else { return }
        let d = p - a.inicio
        if !a.movido {
            // Un toque que apenas se mueve es para elegir, no para arrastrar.
            guard ((d * d).sum()).squareRoot() * escala >= 3 else { return }
            a.movido = true
            activo = a
        }
        let arrastre = a.arrastre
        proyecto.mover { m in arrastre.aplicar(d, en: &m, iman: 14 / escala) }
    }

    private func soltar() {
        if let a = activo, a.movido { proyecto.soltar(antes: a.antes) }
        activo = nil
        tocando = false
    }

    /// Flechas: mueven el punto elegido, o la superficie entera si no hay punto, con sus esquinas soldadas.
    private func empujar(_ dx: Double, _ dy: Double) {
        guard let sel = proyecto.seleccion, let a = Arrastre(proyecto.mapeo, sel) else { return }
        let paso = deADiez ? 10.0 : 1.0
        proyecto.cambiar(clave: "empuje \(sel)") { m in a.aplicar(Punto(dx * paso, dy * paso), en: &m) }
    }

    // MARK: Controles

    private var controles: some View {
        HStack(spacing: 10) {
            Text(descripcion)
                .lineLimit(1)
            flecha("arrow.left", -1, 0)
            flecha("arrow.up", 0, -1)
            flecha("arrow.down", 0, 1)
            flecha("arrow.right", 1, 0)
            Toggle("×10", isOn: $deADiez)
                .toggleStyle(.button)
            Spacer()
            Button {
                proyecto.deshacer()
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .disabled(!proyecto.puedeDeshacer)
            .keyboardShortcut("z", modifiers: .command)
            Button {
                proyecto.rehacer()
            } label: {
                Image(systemName: "arrow.uturn.forward")
            }
            .disabled(!proyecto.puedeRehacer)
            .keyboardShortcut("z", modifiers: [.command, .shift])
        }
        .buttonStyle(.bordered)
    }

    private var descripcion: String {
        guard let sel = proyecto.seleccion, let c = proyecto.mapeo.capa(sel.id) else { return "Toca una superficie" }
        switch sel.punto {
        case .esquina(let k):
            let p = c.superficie.pts[k]
            return "\(c.nombre) · esquina \(k + 1) · \(Int(p.x.rounded())), \(Int(p.y.rounded())) px"
        case .malla(let i, let j):
            return "\(c.nombre) · malla \(i + 1),\(j + 1)"
        case nil:
            return c.bloqueada ? "\(c.nombre) · con candado" : "\(c.nombre) · entera"
        }
    }

    private func flecha(_ icono: String, _ dx: Double, _ dy: Double) -> some View {
        Button {
            empujar(dx, dy)
        } label: {
            Image(systemName: icono)
                .frame(width: 24, height: 24)
        }
    }

    // MARK: Guías

    /// Contornos de todas las superficies visibles; la elegida en lima con sus esquinas y su malla.
    // nonisolated: Canvas puede llamar a su dibujo fuera del hilo principal.
    private nonisolated static func dibujarGuias(_ ctx: inout GraphicsContext, mapeo: Mapeo, seleccion: Toque?, escala: Double) {
        func v(_ p: Punto) -> CGPoint { CGPoint(x: p.x * escala, y: p.y * escala) }
        for c in mapeo.capas where !c.oculta {
            let elegida = c.id == seleccion?.id
            var contorno = Path()
            contorno.addLines(c.superficie.contorno().map(v))
            contorno.closeSubpath()
            let estilo = StrokeStyle(lineWidth: elegida ? 2 : 1, dash: c.bloqueada ? [6, 4] : [])
            ctx.stroke(contorno, with: .color(elegida ? lima : Color.white.opacity(0.55)), style: estilo)
            guard elegida else { continue }
            if let m = c.superficie.malla {
                for j in 0..<m.ny {
                    for i in 0..<m.nx {
                        let q = v(c.superficie.posMalla(i, j))
                        let marcado = seleccion?.punto == .malla(i, j)
                        let r: CGFloat = marcado ? 7 : 5
                        ctx.fill(Path(CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)),
                                 with: .color(marcado ? lima : Color.white.opacity(0.8)))
                    }
                }
            }
            for (k, p) in c.superficie.pts.enumerated() {
                let q = v(p)
                let marcado = seleccion?.punto == .esquina(k)
                let r: CGFloat = marcado ? 12 : 9
                let circulo = Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r))
                ctx.fill(circulo, with: .color(marcado ? lima : Color.white))
                ctx.stroke(circulo, with: .color(.black), lineWidth: 1)
            }
        }
    }
}

/// La vista previa en Metal (ver VistaPrevia en Salida.swift), dentro de SwiftUI.
private struct PreviaMetal: UIViewRepresentable {
    func makeUIView(context: Context) -> VistaPrevia {
        VistaPrevia(frame: .zero)
    }

    func updateUIView(_ vista: VistaPrevia, context: Context) {}
}
