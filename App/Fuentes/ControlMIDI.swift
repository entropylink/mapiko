// MIDI para todo (Fase 8): con "Aprender MIDI" encendido, cada cosa que se puede manejar se vuelve un botón.
// Se toca, se mueve la perilla o se aprieta el pad, y queda asignado. Sirve con cualquier controlador que mande
// notas o CC, como el Oxygen Pro Mini en modo Preset.
import MapikoCore
import SwiftUI

/// Lo que dice una asignación del show: "Nota 36 · canal 10", y de qué controlador si es solo de uno.
private func textoMIDI(_ a: AsignacionMIDI) -> String {
    a.mensaje.texto + (a.aparato.map { " · solo \($0)" } ?? "")
}

/// Qué hace una acción, en palabras, para la lista de asignaciones.
@MainActor
func nombreDeAccion(_ a: AccionMIDI) -> String {
    let p = Proyecto.compartido
    func capa(_ id: Int) -> String { p.mapeo.capa(id)?.nombre ?? "Superficie borrada" }
    switch a {
    case .go: return "GO"
    case .anterior: return "Atrás"
    case .apagon: return "Apagón"
    case .congelar: return "Congelar"
    case .cue(let id): return "Cue " + (p.show.cues.first { $0.id == id }?.nombre ?? "borrado")
    case .opacidad(let id): return "Opacidad de \(capa(id))"
    case .parametro(let id, let efecto, let nombre, let k):
        return "\(capa(id)) · \(efecto ? "efecto " : "")\(nombre)\(k > 0 ? " \(k + 1)" : "")"
    case .disparo(let id, let efecto, let nombre):
        return "\(capa(id)) · \(efecto ? "efecto " : "")\(nombre) (botón)"
    case .reproducir: return "Timeline: reproducir o pausar"
    case .alPrincipio: return "Timeline: al principio"
    case .grabar: return "Timeline: grabar"
    case .marcador(let t, let id):
        let tl = p.show.timelines.first { $0.id == t }
        let m = tl?.marcadores.first { $0.id == id }
        return "Ir a \(m?.nombre ?? "un marcador borrado") de \(tl?.nombre ?? "una timeline borrada")"
    case .tap: return "Tap tempo"
    case .tempo: return "Tempo"
    case .oscilador(let id):
        return "Prender o apagar " + (p.show.osciladores.first { $0.id == id }?.nombre ?? "un oscilador borrado")
    }
}

/// Un renglón para elegir esa acción al aprender MIDI. Se pone naranja mientras espera su control.
struct BotonDeAprender: View {
    let accion: AccionMIDI
    let etiqueta: String
    private let proyecto = Proyecto.compartido

    init(_ accion: AccionMIDI, _ etiqueta: String) {
        (self.accion, self.etiqueta) = (accion, etiqueta)
    }

    var body: some View {
        let asignada = proyecto.show.midi.first { $0.accion == accion }
        Button { proyecto.elegir(accion) } label: {
            HStack {
                Text(etiqueta)
                Spacer()
                Text(asignada.map(textoMIDI) ?? "sin MIDI")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .listRowBackground(proyecto.porAprender == accion ? Color.orange.opacity(0.35) : nil)
        // Al elegir el destino de un oscilador, solo sirve lo que se mueve (no los botones).
        .disabled(proyecto.destinoDe != nil && (accion.esBoton || accion == .tempo))
    }
}

/// El control de siempre o, con "Aprender MIDI", el botón para elegirlo.
struct Aprendible<Control: View>: View {
    let accion: AccionMIDI
    let etiqueta: String
    let contenido: () -> Control
    private let proyecto = Proyecto.compartido

    init(_ accion: AccionMIDI, _ etiqueta: String, @ViewBuilder _ contenido: @escaping () -> Control) {
        (self.accion, self.etiqueta, self.contenido) = (accion, etiqueta, contenido)
    }

    var body: some View {
        if proyecto.eligiendoControl {
            BotonDeAprender(accion, etiqueta)
        } else {
            contenido()
        }
    }
}

/// "Aprender MIDI", los controladores conectados y todas las asignaciones. Está en el panel y en el modo show.
struct SeccionDeMIDI: View {
    @Bindable private var proyecto = Proyecto.compartido
    private let midi = EntradaMIDI.compartido

    var body: some View {
        let show = proyecto.show
        Section("MIDI") {
            Toggle("Aprender MIDI", isOn: $proyecto.aprendiendoMIDI)
                .onChange(of: proyecto.aprendiendoMIDI) {
                    proyecto.porAprender = nil
                    proyecto.destinoDe = nil
                }
            if proyecto.aprendiendoMIDI {
                if let a = proyecto.porAprender {
                    Text("Mueve o aprieta el control MIDI para: \(nombreDeAccion(a)).")
                    if show.midi.contains(where: { $0.accion == a }) {
                        Button("Quitarle el MIDI", role: .destructive) {
                            proyecto.cambiarShow { $0.midi.removeAll { $0.accion == a } }
                            proyecto.porAprender = nil
                        }
                    }
                } else {
                    Text("Toca algo de Mapiko y luego mueve o aprieta el control MIDI que lo va a manejar. Se puede: los botones y cues del show, la opacidad, cada control de los shaders, los botones de la timeline, el \"Ir\" de cada marcador, el tempo, el tap y prender cada oscilador.")
                        .foregroundStyle(.secondary)
                }
            }
            Toggle("Asignar solo al controlador que lo mandó", isOn: Binding(
                get: { show.midiPorAparato },
                set: { v in proyecto.cambiarShow { $0.midiPorAparato = v } }))
            LabeledContent("Controladores", value: midi.aparatos.isEmpty ? "ninguno" : midi.aparatos.joined(separator: ", "))
            ForEach(show.midi, id: \.self) { a in
                VStack(alignment: .leading, spacing: 2) {
                    Text(nombreDeAccion(a.accion))
                    Text(textoMIDI(a)).font(.caption).foregroundStyle(.secondary)
                }
                .swipeActions {
                    Button("Quitar", role: .destructive) {
                        proyecto.cambiarShow { $0.midi.removeAll { $0 == a } }
                    }
                }
            }
        }
    }
}
