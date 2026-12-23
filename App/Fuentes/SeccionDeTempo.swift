// El tempo (a mano, con tap o con el reloj MIDI de un controlador) y los osciladores (Fase 8). Un oscilador
// mueve solo una opacidad o un control de shader, como una perilla invisible, al tempo o en segundos.
import MapikoCore
import SwiftUI

struct SeccionDeTempo: View {
    private let proyecto = Proyecto.compartido

    var body: some View {
        let show = proyecto.show
        Section("Tempo & Oscillators") {
            Aprendible(.tempo, "Tempo (knob, 40 to 200)") {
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
                Text("Following MIDI clock from \(r).").foregroundStyle(.secondary)
            }
            ForEach(show.osciladores) { o in
                RenglonDeOscilador(oscilador: o)
                    .swipeActions {
                        Button("Delete", role: .destructive) { proyecto.borrarOscilador(o.id) }
                    }
            }
            Button("New Oscillator", systemImage: "waveform.path") {
                proyecto.cambiarShow { $0.nuevoOscilador() }
            }
        }
    }
}

/// Un punto que se prende en cada tiempo.
private struct Latido: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15)) { _ in
            let f = Proyecto.compartido.pulso()
            Circle()
                .fill(Marca.lima)
                .frame(width: 14, height: 14)
                .opacity(1 - (f - f.rounded(.down)))
                .accessibilityHidden(true)
        }
    }
}

/// Un oscilador: aquí, en la lista del show, y en el botón de loop de cada slider (sin elegir destino, porque
/// ya es ese slider).
struct RenglonDeOscilador: View {
    let oscilador: Oscilador
    var conDestino = true
    private let proyecto = Proyecto.compartido
    private static let vueltas = Oscilador.vueltasAlTempo
    static let formas: [(FormaDeOnda, String)] = [
        (.triangulo, "Up & Down"), (.sierra, "Up, Then Restart"), (.bajada, "Down, Then Restart"),
        (.seno, "Smooth Wave"), (.cuadrada, "Jump High/Low"), (.azar, "Random"),
    ]

    var body: some View {
        let o = oscilador
        VStack(alignment: .leading, spacing: 8) {
            Aprendible(.oscilador(o.id), "Turn \(o.nombre) On/Off") {
                Toggle(o.nombre, isOn: campo(\.encendido))
            }
            if conDestino { HStack {
                Text(o.destino.map(nombreDeAccion) ?? "No Target")
                    .foregroundStyle(o.destino == nil ? .secondary : .primary)
                Spacer()
                Button(proyecto.destinoDe == o.id ? "Tap an opacity or a control…" : "Choose Target") {
                    proyecto.aprendiendoMIDI = false
                    proyecto.destinoDe = proyecto.destinoDe == o.id ? nil : o.id
                }
                .buttonStyle(.bordered)
                .tint(proyecto.destinoDe == o.id ? Marca.cian : nil)
            } }
            Picker("Shape", selection: campo(\.forma)) {
                ForEach(Self.formas, id: \.0) { Text($0.1).tag($0.0) }
            }
            .pickerStyle(.menu)
            Toggle("Sync to Tempo", isOn: campo(\.alTempo))
            // La velocidad también con una perilla del controlador (Aprender MIDI).
            Aprendible(.velocidad(o.id), "\(o.nombre) Speed") {
                if o.alTempo {
                    Picker("One cycle every", selection: campo(\.periodo)) {
                        ForEach(Self.vueltas, id: \.self) { v in
                            Text(v == 1 ? "1 beat" : "\(v.formatted()) beats").tag(v)
                        }
                    }
                } else {
                    Stepper(value: campo(\.periodo), in: 0.5...600, step: 0.5) {
                        LabeledContent("One cycle every", value: "\(o.periodo.formatted()) s")
                    }
                }
            }
            deslizador("Phase", \.fase)
            deslizador("From", \.desde)
            deslizador("To", \.hasta)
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
