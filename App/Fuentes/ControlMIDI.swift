// MIDI para todo (Fase 8): con "Aprender MIDI" encendido, cada cosa que se puede manejar se vuelve un botón.
// Se toca, se mueve la perilla o se aprieta el pad, y queda asignado. Sirve con cualquier controlador que mande
// notas o CC, como el Oxygen Pro Mini en modo Preset.
import MapikoCore
import SwiftUI

/// Lo que dice una asignación del show: "Nota 36 · canal 10", y de qué controlador si es solo de uno.
private func textoMIDI(_ a: AsignacionMIDI) -> String {
    a.mensaje.texto + (a.aparato.map { " · only \($0)" } ?? "")
}

/// Qué hace una acción, en palabras, para la lista de asignaciones.
@MainActor
func nombreDeAccion(_ a: AccionMIDI) -> String {
    let p = Proyecto.compartido
    func capa(_ id: Int) -> String { p.mapeo.capa(id)?.nombre ?? "Deleted surface" }
    switch a {
    case .go: return "GO"
    case .anterior: return "Back"
    case .apagon: return "Blackout"
    case .congelar: return "Freeze"
    case .cue(let id): return "Cue " + (p.show.cues.first { $0.id == id }?.nombre ?? "deleted")
    case .opacidad(let id): return "\(capa(id)) opacity"
    case .parametro(let id, let efecto, let nombre, let k):
        return "\(capa(id)) · \(efecto ? "effect " : "")\(nombre)\(k > 0 ? " \(k + 1)" : "")"
    case .disparo(let id, let efecto, let nombre):
        return "\(capa(id)) · \(efecto ? "effect " : "")\(nombre) (button)"
    case .reproducir: return "Timeline: play or pause"
    case .alPrincipio: return "Timeline: go to start"
    case .grabar: return "Timeline: record"
    case .marcador(let t, let id):
        let tl = p.show.timelines.first { $0.id == t }
        let m = tl?.marcadores.first { $0.id == id }
        return "Go to \(m?.nombre ?? "a deleted marker") in \(tl?.nombre ?? "a deleted timeline")"
    case .tap: return "Tap tempo"
    case .tempo: return "Tempo"
    case .oscilador(let id):
        return "Turn on or off: " + (p.show.osciladores.first { $0.id == id }?.nombre ?? "a deleted oscillator")
    case .velocidad(let id):
        return "Speed: " + (p.show.osciladores.first { $0.id == id }?.nombre ?? "a deleted oscillator")
    case .escena(let id): return "Go live: " + (p.escenas.escena(id)?.nombre ?? "a deleted scene")
    case .escenaSiguiente: return "Next scene"
    case .escenaAnterior: return "Previous scene"
    case .ordenDeVideo(let id, let o): return "\(capa(id)) · video \(o.nombre.lowercased())"
    case .ajusteDeCapa(let id, let a): return "\(capa(id)) · \(a.nombre.lowercased())"
    case .mostrar(let id): return "\(capa(id)) · show or hide"
    case .modoFrio: return "Cool Mode on or off"
    case .vistaPrevia: return "iPad preview on or off"
    }
}

extension OrdenDeVideo {
    var nombre: String {
        switch self {
        case .siguiente: "Next"
        case .anterior: "Previous"
        case .reiniciar: "Restart"
        case .adelantar: "Forward 10 s"
        case .atrasar: "Back 10 s"
        case .pausa: "Pause"
        }
    }

    var icono: String {
        switch self {
        case .siguiente: "forward.end.fill"
        case .anterior: "backward.end.fill"
        case .reiniciar: "arrow.counterclockwise"
        case .adelantar: "goforward.10"
        case .atrasar: "gobackward.10"
        case .pausa: "playpause.fill"
        }
    }
}

extension AjusteDeCapa {
    var nombre: String {
        switch self {
        case .velocidadDeVideo: "Video Speed"
        case .posicionDeVideo: "Video Position"
        case .matiz: "Hue"
        case .tenido: "Tint"
        case .zoom: "Zoom"
        }
    }
}

extension AlTerminarVideo {
    var nombre: String {
        switch self {
        case .repetir: "Loop"
        case .siguiente: "Next"
        case .alAzar: "Random"
        case .detener: "Stop"
        }
    }
}

/// Un botón que hace su acción o, con "Aprender MIDI", la elige para asignarle un control. Se pone cian
/// mientras espera su control, y enseña si ya tiene uno. Sirve fuera de las listas (barras, tiras).
struct BotonMIDI<Etiqueta: View>: View {
    let accion: AccionMIDI
    let etiqueta: () -> Etiqueta
    private let proyecto = Proyecto.compartido

    init(_ accion: AccionMIDI, @ViewBuilder _ etiqueta: @escaping () -> Etiqueta) {
        (self.accion, self.etiqueta) = (accion, etiqueta)
    }

    var body: some View {
        let asignada = proyecto.show.midi.contains { $0.accion == accion }
        Button { proyecto.tocar(accion) } label: {
            etiqueta()
                .overlay(alignment: .topTrailing) {
                    if proyecto.aprendiendoMIDI && asignada {
                        Circle().fill(Marca.cian).frame(width: 7, height: 7).offset(x: 4, y: -4)
                    }
                }
        }
        .background(proyecto.porAprender == accion ? Marca.aprendiendo : Color.clear, in: .rect(cornerRadius: 8))
        .disabled(proyecto.destinoDe != nil)
    }
}

/// Un renglón para elegir esa acción al aprender MIDI. Se pone cian mientras espera su control.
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
                Text(asignada.map(textoMIDI) ?? "no MIDI")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .listRowBackground(proyecto.porAprender == accion ? Marca.aprendiendo : nil)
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
            Toggle("MIDI Learn", isOn: $proyecto.aprendiendoMIDI)
                .onChange(of: proyecto.aprendiendoMIDI) {
                    proyecto.porAprender = nil
                    proyecto.destinoDe = nil
                }
            if proyecto.aprendiendoMIDI {
                if let a = proyecto.porAprender {
                    Text("Move or press the MIDI control for: \(nombreDeAccion(a)).")
                    if show.midi.contains(where: { $0.accion == a }) {
                        Button("Remove MIDI", role: .destructive) {
                            proyecto.cambiarShow { $0.midi.removeAll { $0.accion == a } }
                            proyecto.porAprender = nil
                        }
                    }
                } else {
                    Text("Tap something in Mapiko, then move or press the MIDI control that will drive it. You can map scenes (each one, next and previous), the show's buttons and cues, opacity, hue, tint, zoom and showing or hiding each surface, every shader control, each video's buttons, speed and position, the timeline buttons, each marker's \"Go\", the tempo, tap, each oscillator, Cool Mode and the preview.")
                        .foregroundStyle(.secondary)
                }
            }
            Toggle("Map only to the controller that sent it", isOn: Binding(
                get: { show.midiPorAparato },
                set: { v in proyecto.cambiarShow { $0.midiPorAparato = v } }))
            LabeledContent("Controllers", value: midi.aparatos.isEmpty ? "none" : midi.aparatos.joined(separator: ", "))
            ForEach(show.midi, id: \.self) { a in
                VStack(alignment: .leading, spacing: 2) {
                    Text(nombreDeAccion(a.accion))
                    Text(textoMIDI(a)).font(.caption).foregroundStyle(.secondary)
                }
                .swipeActions {
                    Button("Remove", role: .destructive) {
                        proyecto.cambiarShow { $0.midi.removeAll { $0 == a } }
                    }
                }
            }
        }
    }
}
