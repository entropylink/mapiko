// El show en el panel del iPad. Mientras se mapea, la sección "Cues" guarda y ordena los cues. En modo show,
// el panel enseña solo lo de la función: GO, atrás, apagón, congelar, la lista de cues, la opacidad de cada
// superficie y "Aprender MIDI". La geometría queda bloqueada y salir pide dejar el dedo apretado.
import MapikoCore
import QuartzCore
import SwiftUI
import UIKit

/// "Corte", "1 s", "0.5 s".
private func segundos(_ s: Double) -> String {
    s == 0 ? "Corte" : "\(s.formatted()) s"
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
                        Text(segundos(cue.fundido) + (cue.duracion.map { " · pasa en \(segundos($0))" } ?? ""))
                            .foregroundStyle(.secondary)
                    }
                }
                .listRowBackground(show.actual == cue.id ? Color.accentColor.opacity(0.25) : nil)
                .contextMenu { menu(cue) }
            }
            Button("Guardar cue nuevo con lo de ahora", systemImage: "plus") { proyecto.guardarCue() }
            Button("Entrar a modo show…", systemImage: "play.rectangle") { antesDelShow = true }
                .disabled(show.cues.isEmpty)
            Text("Un cue guarda qué lleva cada superficie y cómo se ve, no dónde está: si se mueve el proyector, reajusta las esquinas una vez y todos los cues siguen alineados. Toca un cue para ir a él; déjalo apretado para cambiarlo.")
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
        .alert("Nombre del cue", isPresented: Binding(get: { renombrando != nil }, set: { if !$0 { renombrando = nil } })) {
            TextField("Nombre", text: $nombre)
            Button("Cancelar", role: .cancel) {}
            Button("Listo") {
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
        Button("Actualizar con lo de ahora", systemImage: "arrow.triangle.2.circlepath") {
            proyecto.cambiarShow { $0.actualizar(cue.id, con: proyecto.mapeo) }
        }
        Button("Renombrar…", systemImage: "pencil") {
            nombre = cue.nombre
            renombrando = cue.id
        }
        Menu("Fundido al entrar: \(segundos(cue.fundido))") {
            ForEach([0, 0.5, 1, 2, 3, 5, 10], id: \.self) { s in
                Button(segundos(s)) { cambiar(cue.id) { $0.fundido = s } }
            }
        }
        Menu("Pasa solo al siguiente: \(cue.duracion.map(segundos) ?? "no")") {
            Button("No") { cambiar(cue.id) { $0.duracion = nil } }
            ForEach([5.0, 10, 15, 30, 60, 120], id: \.self) { s in
                Button("A los \(segundos(s))") { cambiar(cue.id) { $0.duracion = s } }
            }
        }
        Button("Subir", systemImage: "arrow.up") { proyecto.cambiarShow { $0.mover(cue.id, -1) } }
        Button("Bajar", systemImage: "arrow.down") { proyecto.cambiarShow { $0.mover(cue.id, 1) } }
        Button("Borrar", systemImage: "trash", role: .destructive) { proyecto.cambiarShow { $0.borrar(cue.id) } }
    }

    private func cambiar(_ id: Int, _ cambio: @escaping (inout Cue) -> Void) {
        proyecto.cambiarShow { s in
            if let i = s.indice(id) { cambio(&s.cues[i]) }
        }
    }
}

struct PanelDelShow: View {
    @Bindable private var proyecto = Proyecto.compartido
    private let midi = EntradaMIDI.compartido
    private let vigilante = Vigilante.compartido

    var body: some View {
        let show = proyecto.show
        List {
            if !vigilante.medidas.isEmpty {
                Text(vigilante.medidas).foregroundStyle(.orange)
            }
            Section {
                control(.go, enfasis: true) {
                    VStack(alignment: .leading) {
                        Text("GO").font(.largeTitle.bold())
                        Text(queSigue).foregroundStyle(.secondary)
                    }
                }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(!goSirve && !proyecto.aprendiendoMIDI)
                if let tl = proyecto.timeline {
                    TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                        LabeledContent(tl.nombre, value: "\(Proyecto.tiempo(proyecto.posicion())) de \(Proyecto.tiempo(tl.duracion))")
                            .monospacedDigit()
                    }
                    if proyecto.reproduciendo {
                        Button("Pausa", systemImage: "pause.fill") { proyecto.pausar() }
                    }
                    ForEach(tl.marcadores.sorted { $0.t < $1.t }) { m in
                        Button("Ir a \(m.nombre)", systemImage: "flag") { proyecto.buscar(m.t) }
                    }
                }
                TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                    if let r = proyecto.restante(CACurrentMediaTime()) {
                        LabeledContent("Pasa solo en", value: proyecto.congelado ? "en pausa" : "\(Int(r.rounded(.up))) s")
                    }
                }
                control(.anterior) { Label("Atrás", systemImage: "backward.fill") }
                    .disabled(show.cueAnterior == nil && !proyecto.aprendiendoMIDI)
                control(.apagon, activo: proyecto.apagon) {
                    Label(proyecto.apagon ? "Apagón (quitar)" : "Apagón", systemImage: "moon.fill")
                }
                control(.congelar, activo: proyecto.congelado) {
                    Label(proyecto.congelado ? "Congelado (soltar)" : "Congelar", systemImage: "snowflake")
                }
            }
            Section("Cues") {
                ForEach(show.cues) { cue in
                    control(.cue(cue.id), activo: show.actual == cue.id) { Text(cue.nombre) }
                }
            }
            Section("Opacidad") {
                ForEach(proyecto.mapeo.capas.reversed().filter { $0.superficie.forma != .mascara }) { c in
                    opacidad(c)
                }
            }
            Section("MIDI") {
                Toggle("Aprender MIDI", isOn: $proyecto.aprendiendoMIDI)
                    .onChange(of: proyecto.aprendiendoMIDI) { proyecto.porAprender = nil }
                if proyecto.aprendiendoMIDI {
                    if let a = proyecto.porAprender {
                        Text("Mueve o aprieta el control MIDI para esto.")
                        if midiDe(a, show) != nil {
                            Button("Quitarle el MIDI", role: .destructive) {
                                proyecto.cambiarShow { $0.midi.removeAll { $0.accion == a } }
                                proyecto.porAprender = nil
                            }
                        }
                    } else {
                        Text("Toca un botón, un cue o una opacidad, y luego mueve el control MIDI que lo va a manejar.")
                            .foregroundStyle(.secondary)
                    }
                }
                LabeledContent("Controladores conectados", value: "\(midi.fuentes)")
            }
            SeccionDeAudio()
            SeccionDeBitacora()
            Section {
                Label("Mantén apretado para salir del modo show", systemImage: "lock.open")
                    .foregroundStyle(.secondary)
                    .onLongPressGesture(minimumDuration: 1.5) {
                        proyecto.aprendiendoMIDI = false
                        proyecto.cambiarShow { $0.modoShow = false }
                    }
            }
        }
        // En modo show el iPad no se bloquea solo, aunque no haya proyector.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = EstadoSalida.compartido.info != nil }
    }

    /// Con una timeline abierta, GO la reproduce; si no, pasa al siguiente cue.
    private var queSigue: String {
        if let tl = proyecto.timeline {
            return proyecto.reproduciendo ? "Va \(tl.nombre)" : "Sigue \(tl.nombre)"
        }
        return proyecto.show.siguienteCue.map { "Sigue: \($0.nombre)" } ?? "Es el último cue"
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
                    Text(m).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, enfasis ? 8 : 0)
        }
        .listRowBackground(eligiendo ? Color.orange.opacity(0.35) : activo ? Color.accentColor.opacity(0.25) : nil)
    }

    @ViewBuilder
    private func opacidad(_ c: CapaDeMapeo) -> some View {
        let accion = AccionMIDI.opacidad(c.id)
        if proyecto.aprendiendoMIDI {
            control(accion) { Text("Opacidad de \(c.nombre)") }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                LabeledContent(c.nombre, value: midiDe(accion, proyecto.show) ?? "\(Int((c.opacidad * 100).rounded())) %")
                Slider(value: Binding(get: { c.opacidad }, set: { proyecto.hacer(accion, $0) }), in: 0...1)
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
        Section("Bitácora") {
            Button("Anotar algo…", systemImage: "square.and.pencil") {
                texto = ""
                anotando = true
            }
            ForEach(Array(bitacora.ultimas.reversed().enumerated()), id: \.offset) { _, l in
                Text(l).font(.caption.monospaced()).foregroundStyle(.secondary)
            }
            Text("Mapiko anota solo el proyector, los cuadros perdidos, el calor, la memoria y cada cue. Está en Archivos > En mi iPad > Mapiko > Bitácora, un archivo por día.")
                .foregroundStyle(.secondary)
        }
        .alert("Anotar en la bitácora", isPresented: $anotando) {
            TextField("Qué pasó", text: $texto)
            Button("Cancelar", role: .cancel) {}
            Button("Anotar") {
                let t = texto.trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty { bitacora.anotar("Nota: \(t)") }
            }
        } message: {
            Text("Se guarda con la hora y con cómo iba todo en ese momento.")
        }
    }
}
