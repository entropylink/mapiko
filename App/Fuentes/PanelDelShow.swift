// El show en el panel del iPad. Mientras se mapea, la sección "Cues" guarda y ordena los cues. En modo show,
// el panel enseña solo lo de la función: GO, atrás, apagón, congelar, la lista de cues, la opacidad de cada
// superficie y "Aprender MIDI". La geometría queda bloqueada y salir pide dejar el dedo apretado.
import MapikoCore
import QuartzCore
import SwiftUI
import UIKit

/// "Corte", "1 s", "0.5 s".
private func segundos(_ s: Double) -> String {
    s == 0 ? "Cut" : "\(s.formatted()) s"
}

private func midiDe(_ accion: AccionMIDI, _ show: Show) -> String? {
    show.midi.first { $0.accion == accion }?.mensaje.texto
}

struct SeccionDeCues: View {
    private let proyecto = Proyecto.compartido
    @State private var renombrando: Int?
    @State private var nombre = ""
    @State private var antesDelShow = false

    var body: some View {
        let show = proyecto.show
        Section("Cues") {
            ForEach(show.cues) { cue in
                Button {
                    proyecto.irA(cue.id)
                } label: {
                    HStack {
                        Text(cue.nombre)
                        Spacer()
                        Text(segundos(cue.fundido) + (cue.duracion.map { " · advances in \(segundos($0))" } ?? ""))
                            .foregroundStyle(.secondary)
                    }
                }
                .listRowBackground(show.actual == cue.id ? Marca.elegido : nil)
                .contextMenu { menu(cue) }
            }
            Button("Save Current Look as New Cue", systemImage: "plus") { proyecto.guardarCue() }
            Button("Enter Show Mode…", systemImage: "play.rectangle") { antesDelShow = true }
                .disabled(show.cues.isEmpty)
            Text("A cue stores what each surface shows and how it looks, not where it is: if the projector moves, readjust the corners once and every cue stays aligned. Tap a cue to go to it; touch and hold to change it.")
                .foregroundStyle(.secondary)
        }
        .sheet(isPresented: $antesDelShow) {
            GuiaDelOperador { entrar in
                antesDelShow = false
                guard entrar else { return }
                proyecto.seleccion = nil
                proyecto.cambiarShow { $0.modoShow = true }
            }
        }
        .alert("Cue Name", isPresented: Binding(get: { renombrando != nil }, set: { if !$0 { renombrando = nil } })) {
            TextField("Name", text: $nombre)
            Button("Cancel", role: .cancel) {}
            Button("Done") {
                let n = nombre.trimmingCharacters(in: .whitespaces)
                if let id = renombrando, !n.isEmpty {
                    proyecto.cambiarShow { s in
                        if let i = s.indice(id) { s.cues[i].nombre = String(n.prefix(40)) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func menu(_ cue: Cue) -> some View {
        Button("Update with Current Look", systemImage: "arrow.triangle.2.circlepath") {
            proyecto.cambiarShow { $0.actualizar(cue.id, con: proyecto.mapeo) }
        }
        Button("Rename…", systemImage: "pencil") {
            nombre = cue.nombre
            renombrando = cue.id
        }
        Menu("Fade In: \(segundos(cue.fundido))") {
            ForEach([0, 0.5, 1, 2, 3, 5, 10], id: \.self) { s in
                Button(segundos(s)) { cambiar(cue.id) { $0.fundido = s } }
            }
        }
        Menu("Auto-Advance: \(cue.duracion.map(segundos) ?? "off")") {
            Button("Off") { cambiar(cue.id) { $0.duracion = nil } }
            ForEach([5.0, 10, 15, 30, 60, 120], id: \.self) { s in
                Button("After \(segundos(s))") { cambiar(cue.id) { $0.duracion = s } }
            }
        }
        Button("Move Up", systemImage: "arrow.up") { proyecto.cambiarShow { $0.mover(cue.id, -1) } }
        Button("Move Down", systemImage: "arrow.down") { proyecto.cambiarShow { $0.mover(cue.id, 1) } }
        Button("Delete", systemImage: "trash", role: .destructive) { proyecto.cambiarShow { $0.borrar(cue.id) } }
    }

    private func cambiar(_ id: Int, _ cambio: @escaping (inout Cue) -> Void) {
        proyecto.cambiarShow { s in
            if let i = s.indice(id) { cambio(&s.cues[i]) }
        }
    }
}

struct PanelDelShow: View {
    @Bindable private var proyecto = Proyecto.compartido
    private let vigilante = Vigilante.compartido

    var body: some View {
        let show = proyecto.show
        List {
            if !vigilante.medidas.isEmpty {
                Text(vigilante.medidas).foregroundStyle(.orange)
            }
            Section {
                control(.go, enfasis: true) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("GO")
                            .font(.system(size: 48, weight: .heavy))
                            .foregroundStyle(goSirve ? Marca.lima : Marca.tenue)
                        Text(queSigue).foregroundStyle(Marca.tenue)
                    }
                }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(!goSirve && !proyecto.aprendiendoMIDI)
                if let tl = proyecto.timeline {
                    TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                        LabeledContent(tl.nombre, value: "\(Proyecto.tiempo(proyecto.posicion())) of \(Proyecto.tiempo(tl.duracion))")
                            .monospacedDigit()
                    }
                    if proyecto.reproduciendo {
                        Button("Pause", systemImage: "pause.fill") { proyecto.pausar() }
                    }
                    ForEach(tl.marcadores.sorted { $0.t < $1.t }) { m in
                        Button("Go to \(m.nombre)", systemImage: "flag") { proyecto.buscar(m.t) }
                    }
                }
                TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                    if let r = proyecto.restante(CACurrentMediaTime()) {
                        LabeledContent("Auto-advance in", value: proyecto.congelado ? "paused" : "\(Int(r.rounded(.up))) s")
                    }
                }
                control(.anterior) { Label("Back", systemImage: "backward.fill") }
                    .disabled(show.cueAnterior == nil && !proyecto.aprendiendoMIDI)
                control(.apagon, activo: proyecto.apagon) {
                    Label(proyecto.apagon ? "Blackout (Release)" : "Blackout", systemImage: "moon.fill")
                }
                control(.congelar, activo: proyecto.congelado) {
                    Label(proyecto.congelado ? "Frozen (Release)" : "Freeze", systemImage: "snowflake")
                }
            }
            Section("Scenes") {
                control(.escenaSiguiente) { Label("Next Scene", systemImage: "chevron.right") }
                    .disabled(proyecto.escenas.lista.count < 2 && !proyecto.aprendiendoMIDI)
                control(.escenaAnterior) { Label("Previous Scene", systemImage: "chevron.left") }
                    .disabled(proyecto.escenas.lista.count < 2 && !proyecto.aprendiendoMIDI)
                ForEach(proyecto.escenas.lista) { e in
                    control(.escena(e.id), activo: proyecto.escenas.alAire == e.id) {
                        Label(e.nombre, systemImage: proyecto.escenas.alAire == e.id ? "dot.radiowaves.left.and.right" : "play")
                    }
                }
            }
            ForEach(proyecto.mapeo.capas.reversed().filter { if case .video = $0.contenido { true } else { false } }) { c in
                ControlesDeVideo(capa: c, completo: false)
            }
            Section("Cues") {
                ForEach(show.cues) { cue in
                    control(.cue(cue.id), activo: show.actual == cue.id) { Text(cue.nombre) }
                }
            }
            Section("Opacity") {
                ForEach(proyecto.mapeo.capas.reversed().filter { $0.superficie.forma != .mascara }) { c in
                    opacidad(c)
                }
            }
            Section("Show or Hide") {
                ForEach(proyecto.mapeo.capas.reversed()) { c in
                    control(.mostrar(c.id), activo: !c.oculta) {
                        Label(c.nombre, systemImage: c.oculta ? "eye.slash" : "eye")
                    }
                }
            }
            Section("Heat") {
                control(.modoFrio, activo: vigilante.modoFrio) { Label("Cool Mode", systemImage: "thermometer.snowflake") }
                control(.vistaPrevia, activo: proyecto.vistaPrevia) { Label("iPad Preview", systemImage: proyecto.vistaPrevia ? "eye" : "eye.slash") }
            }
            SeccionDeTempo()
            SeccionDeMIDI()
            SeccionDeAudio()
            SeccionDeBitacora()
            Section {
                Label("Touch and hold here to exit show mode", systemImage: "lock.open")
                    .foregroundStyle(Marca.tenue)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
                    .onLongPressGesture(minimumDuration: 1.5) {
                        proyecto.aprendiendoMIDI = false
                        proyecto.cambiarShow { $0.modoShow = false }
                    }
            }
        }
        .listaDeMapiko()
        // En modo show el iPad no se bloquea solo, aunque no haya proyector.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = EstadoSalida.compartido.info != nil }
    }

    /// Con una timeline abierta, GO la reproduce; si no, pasa al siguiente cue.
    private var queSigue: String {
        if let tl = proyecto.timeline {
            return proyecto.reproduciendo ? "Playing \(tl.nombre)" : "Next: \(tl.nombre)"
        }
        return proyecto.show.siguienteCue.map { "Next: \($0.nombre)" } ?? "Last cue"
    }

    private var goSirve: Bool {
        proyecto.timeline != nil ? !proyecto.reproduciendo : proyecto.show.siguienteCue != nil
    }

    /// Un control del show: hace lo suyo, o con "Aprender MIDI" se elige para asignarle un control.
    private func control(_ accion: AccionMIDI, enfasis: Bool = false, activo: Bool = false,
                         @ViewBuilder _ etiqueta: () -> some View) -> some View {
        let show = proyecto.show
        let eligiendo = proyecto.aprendiendoMIDI && proyecto.porAprender == accion
        return Button { proyecto.tocar(accion) } label: {
            HStack {
                etiqueta()
                Spacer()
                if let m = midiDe(accion, show) {
                    Text(m).font(.caption).foregroundStyle(Marca.tenue)
                }
            }
            .padding(.vertical, enfasis ? 8 : 4)
        }
        .listRowBackground(eligiendo ? Marca.aprendiendo : activo ? Marca.elegido : nil)
    }

    @ViewBuilder
    private func opacidad(_ c: CapaDeMapeo) -> some View {
        let accion = AccionMIDI.opacidad(c.id)
        if proyecto.aprendiendoMIDI {
            control(accion) { Text("\(c.nombre) Opacity") }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                LabeledContent(c.nombre, value: midiDe(accion, proyecto.show) ?? "\(Int((c.opacidad * 100).rounded())) %")
                Deslizador(value: Binding(get: { c.opacidad }, set: { proyecto.hacer(accion, $0) }), in: 0...1)
            }
        }
    }
}

/// La bitácora en el panel: las últimas líneas y un botón para anotar a mano una falla o un estorbo.
struct SeccionDeBitacora: View {
    private let bitacora = Bitacora.compartido
    @State private var anotando = false
    @State private var texto = ""

    var body: some View {
        Section("Log") {
            Button("Add a Note…", systemImage: "square.and.pencil") {
                texto = ""
                anotando = true
            }
            ForEach(Array(bitacora.ultimas.reversed().enumerated()), id: \.offset) { _, l in
                Text(l).font(.caption.monospaced()).foregroundStyle(.secondary)
            }
            Text("Mapiko automatically logs the projector, dropped frames, heat, memory and every cue. It's in Files > On My iPad > Mapiko > Bitácora, one file per day.")
                .foregroundStyle(.secondary)
        }
        .alert("Add to Log", isPresented: $anotando) {
            TextField("What happened", text: $texto)
            Button("Cancel", role: .cancel) {}
            Button("Add") {
                let t = texto.trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty { bitacora.anotar("Note: \(t)") }
            }
        } message: {
            Text("Saved with the time and the state of everything at that moment.")
        }
    }
}
