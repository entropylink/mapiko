// El editor mínimo de la Fase 2: el cuadro del proyector a escala, la superficie y sus cuatro esquinas.
// Se arrastran con el dedo y se afinan con las flechas, 1 o 10 pixeles del proyector por toque.
// El editor completo (lupa, malla, varias superficies, máscaras) es la Fase 3.
import MapikoCore
import SwiftUI

struct EditorDeEsquinas: View {
    @Bindable private var proyecto = Proyecto.compartido
    @State private var elegida = 0
    @State private var inicio: Punto?
    @State private var deADiez = false

    private static let lima = Color(red: 0.659, green: 0.827, blue: 0)

    var body: some View {
        VStack(spacing: 16) {
            GeometryReader { geo in
                let l = proyecto.lienzo
                let escala = min(Double(geo.size.width) / l.x, Double(geo.size.height) / l.y)
                let origen = Punto((Double(geo.size.width) - l.x * escala) / 2, (Double(geo.size.height) - l.y * escala) / 2)
                let enVista = { (p: Punto) in CGPoint(x: origen.x + p.x * escala, y: origen.y + p.y * escala) }
                ZStack(alignment: .topLeading) {
                    Rectangle()
                        .fill(Color.black)
                        .overlay(Rectangle().stroke(Color(white: 0.35), lineWidth: 1))
                        .frame(width: CGFloat(l.x * escala), height: CGFloat(l.y * escala))
                        .offset(x: CGFloat(origen.x), y: CGFloat(origen.y))
                    Path { c in
                        c.addLines(proyecto.superficie.pts.map(enVista))
                        c.closeSubpath()
                    }
                    .stroke(Self.lima, lineWidth: 2)
                    ForEach(0..<proyecto.superficie.pts.count, id: \.self) { i in
                        Circle()
                            .fill(i == elegida ? Self.lima : Color.white.opacity(0.85))
                            .overlay(Text("\(i + 1)").font(.caption.bold()).foregroundStyle(.black))
                            .frame(width: 40, height: 40)
                            .contentShape(Circle())
                            .gesture(
                                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                                    .onChanged { g in
                                        elegida = i
                                        let base = inicio ?? proyecto.superficie.pts[i]
                                        inicio = base
                                        let d = Punto(Double(g.translation.width) / escala, Double(g.translation.height) / escala)
                                        proyecto.superficie.pts[i] = limitar(base + d)
                                    }
                                    .onEnded { _ in
                                        inicio = nil
                                        proyecto.guardar()
                                    }
                            )
                            .position(enVista(proyecto.superficie.pts[i]))
                    }
                }
            }
            controles
        }
    }

    private var controles: some View {
        HStack(spacing: 10) {
            Text("Esquina \(elegida + 1)")
            flecha("arrow.left", -1, 0)
            flecha("arrow.up", 0, -1)
            flecha("arrow.down", 0, 1)
            flecha("arrow.right", 1, 0)
            Toggle("×10", isOn: $deADiez)
                .toggleStyle(.button)
            Spacer()
            Text(coordenadas)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Button("Restablecer") {
                proyecto.restablecer()
            }
        }
        .buttonStyle(.bordered)
    }

    private var coordenadas: String {
        let p = proyecto.superficie.pts[elegida]
        return "\(Int(p.x.rounded())), \(Int(p.y.rounded())) px"
    }

    private func flecha(_ icono: String, _ dx: Double, _ dy: Double) -> some View {
        Button {
            let paso = deADiez ? 10.0 : 1.0
            proyecto.superficie.pts[elegida] = limitar(proyecto.superficie.pts[elegida] + Punto(dx * paso, dy * paso))
            proyecto.guardar()
        } label: {
            Image(systemName: icono)
                .frame(width: 28, height: 28)
        }
    }

    /// Las esquinas se quedan dentro del cuadro del proyector.
    private func limitar(_ p: Punto) -> Punto {
        let l = proyecto.lienzo
        return Punto(min(max(p.x, 0), l.x), min(max(p.y, 0), l.y))
    }
}
