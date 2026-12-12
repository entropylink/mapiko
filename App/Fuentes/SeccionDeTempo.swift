// El tempo (a mano, con tap o con el reloj MIDI de un controlador) y los osciladores (Fase 8). Un oscilador
// mueve solo una opacidad o un control de shader, como una perilla invisible, al tempo o en segundos.
import MapikoCore
import SwiftUI

struct SeccionDeTempo: View {
    private let proyecto = Proyecto.compartido

    var body: some View {
        let show = proyecto.show
        Section("Tempo y osciladores") {
            Aprendible(.tempo, "Tempo (con una perilla, de 40 a 200)") {
                Stepper(value: Binding(get: { show.tempo }, set: { proyecto.ponerTempo($0) }), in: 20...300, step: 1) {
                    LabeledContent("Tempo", value: "\(show.tempo.formatted(.number.precision(.fractionLength(0...1)))) BPM")
                }
            }
            Aprendible(.tap, "Tap tempo") {
                HStack {
                    Button("Tap") { proyecto.tocar(.tap) }
                    Spacer()
                    Latido()
                }
            }
            if let r = proyecto.relojDe {
                Text("Siguiendo el reloj MIDI de \(r).").foregroundStyle(.secondary)
            }
            ForEach(show.osciladores) { o in
                RenglonDeOscilador(oscilador: o)
                    .swipeActions {
                        Button("Borrar", role: .destructive) { proyecto.borrarOscilador(o.id) }
                    }
            }
            Button("Nuevo oscilador", systemImage: "waveform.path") {
                proyecto.cambiarShow { $0.nuevoOscilador() }
            }
        }
    }
}

/// Un punto que se prende en cada tiempo.
private struct Latido: View {
    var body: some View {
        TimelineView(.animation) { _ in
            let f = Proyecto.compartido.pulso()
            Circle()
                .fill(Marca.lima)
                .frame(width: 14, height: 14)
                .opacity(1 - (f - f.rounded(.down)))
                .accessibilityHidden(true)
        }
    }
}

private struct RenglonDeOscilador: View {
    let oscilador: Oscilador
    private let proyecto = Proyecto.compartido
    private static let vueltas: [Double] = [0.25, 0.5, 1, 2, 4, 8, 16, 32, 64]
    private static let formas: [(FormaDeOnda, String)] = [
        (.seno, "Seno"), (.triangulo, "Triángulo"), (.sierra, "Sierra"), (.cuadrada, "Cuadrada"), (.azar, "Azar"),
    ]

    var body: some View {
        let o = oscilador
        VStack(alignment: .leading, spacing: 8) {
            Aprendible(.oscilador(o.id), "Prender o apagar \(o.nombre)") {
                Toggle(o.nombre, isOn: campo(\.encendido))
            }
            HStack {
                Text(o.destino.map(nombreDeAccion) ?? "Sin destino")
                    .foregroundStyle(o.destino == nil ? .secondary : .primary)
                Spacer()
                Button(proyecto.destinoDe == o.id ? "Toca la opacidad o un control…" : "Elegir destino") {
                    proyecto.aprendiendoMIDI = false
                    proyecto.destinoDe = proyecto.destinoDe == o.id ? nil : o.id
                }
                .buttonStyle(.bordered)
                .tint(proyecto.destinoDe == o.id ? Marca.cian : nil)
            }
            Picker("Forma", selection: campo(\.forma)) {
                ForEach(Self.formas, id: \.0) { Text($0.1).tag($0.0) }
            }
            .pickerStyle(.segmented)
            Toggle("Al tempo", isOn: campo(\.alTempo))
            if o.alTempo {
                Picker("Una vuelta cada", selection: campo(\.periodo)) {
                    ForEach(Self.vueltas, id: \.self) { v in
                        Text(v == 1 ? "1 tiempo" : "\(v.formatted()) tiempos").tag(v)
                    }
                }
            } else {
                Stepper(value: campo(\.periodo), in: 0.5...600, step: 0.5) {
                    LabeledContent("Una vuelta cada", value: "\(o.periodo.formatted()) s")
                }
            }
            deslizador("Fase", \.fase)
            deslizador("Desde", \.desde)
            deslizador("Hasta", \.hasta)
        }
        .padding(.vertical, 4)
    }

    private func deslizador(_ nombre: String, _ k: WritableKeyPath<Oscilador, Double>) -> some View {
        HStack {
            Text(nombre).frame(width: 60, alignment: .leading)
            // Al arrastrar no se escribe show.json en cada paso; se escribe al soltar.
            Deslizador(value: campo(k, guardar: false), in: 0...1) { arrastrando in
                if !arrastrando { proyecto.cambiarShow { _ in } }
            }
            Text(oscilador[keyPath: k].formatted(.percent.precision(.fractionLength(0))))
                .monospacedDigit()
                .frame(width: 48, alignment: .trailing)
        }
    }

    private func campo<T>(_ k: WritableKeyPath<Oscilador, T>, guardar: Bool = true) -> Binding<T> {
        let id = oscilador.id
        return Binding(get: { oscilador[keyPath: k] }, set: { v in
            proyecto.cambiarShow(guardar: guardar) { s in
                if let i = s.osciladores.firstIndex(where: { $0.id == id }) { s.osciladores[i][keyPath: k] = v }
            }
        })
    }
}
