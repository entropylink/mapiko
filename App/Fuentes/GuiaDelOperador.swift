// La guía del operador: lo que hay que dejar listo en el iPad antes de un show. Sale al entrar a modo show.
// Lo que la app puede revisar sola lleva palomita o tache; lo demás (No molestar) solo se puede recordar.
import MapikoCore
import SwiftUI
import UIKit

struct GuiaDelOperador: View {
    /// Al terminar: entrar a modo show, o cerrar sin entrar.
    let alTerminar: (_ entrar: Bool) -> Void
    private let proyecto = Proyecto.compartido
    private let salida = EstadoSalida.compartido
    private let midi = EntradaMIDI.compartido
    private let audio = EntradaDeAudio.compartido
    private let vigilante = Vigilante.compartido

    var body: some View {
        NavigationStack {
            // Se vuelve a revisar cada segundo: el Acceso guiado, la batería o el proyector cambian por fuera.
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                List {
                    Section {
                        paso("Projector connected", salida.info != nil,
                             "Connect the adapter. If the projector shows the iPad screen, turn on mirroring in Settings > Display & Brightness.")
                        paso("Charger connected", [UIDevice.BatteryState.charging, .full].contains(UIDevice.current.batteryState),
                             "A show with a projector and shaders drains the battery quickly.")
                        paso("Free space", (Bitacora.espacioLibre() ?? 0) >= 2 << 30,
                             "\(Bitacora.espacioLibre().map(Bitacora.megas) ?? "?") left. With less than 2 GB, saving and converted videos may fail: delete something or move your media to the SSD.")
                        paso("Normal temperature", vigilante.termico == .nominal || vigilante.termico == .fair,
                             "When hot, Mapiko pauses the preview and lowers shader resolution. Give the iPad some air and take off its case.")
                        if !proyecto.show.midi.isEmpty {
                            paso("MIDI controller connected", midi.fuentes > 0,
                                 "MIDI controls are assigned, but no controller is connected.")
                        }
                        if audio.encendida {
                            paso("Audio permission granted", !audio.sinPermiso && audio.falla == nil,
                                 audio.sinPermiso ? "Allow microphone access in Settings > Apps > Mapiko." : (audio.falla ?? ""))
                        }
                    } header: {
                        Text("Mapiko checks")
                    }
                    Section {
                        paso("Guided Access", UIAccessibility.isGuidedAccessEnabled,
                             "Keeps the iPad inside Mapiko so no one leaves for another app by accident. Turn it on in Settings > Accessibility > Guided Access and start it by triple-clicking the top button.")
                        recordatorio("Do Not Disturb", "bell.slash",
                                     "From Control Center, turn on Do Not Disturb (or a Focus) so a call or alert doesn't cover anything. Notifications don't appear on the projector, but they do on the iPad.")
                        recordatorio("Auto-Lock set to Never", "lock.open",
                                     "Settings > Display & Brightness > Auto-Lock > Never. Mapiko keeps the iPad from locking while a projector is connected or in show mode, but if the cable comes loose it could lock again.")
                        recordatorio("Run through the whole show", "checkmark.seal",
                                     "Run every cue once at the venue, with the projector and controller, before the audience arrives.")
                    } header: {
                        Text("Your turn")
                    }
                }
            }
            .navigationTitle("Before the Show")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { alTerminar(false) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enter Show Mode") { alTerminar(true) }
                }
            }
        }
        .onAppear { UIDevice.current.isBatteryMonitoringEnabled = true }
    }

    private func paso(_ titulo: String, _ listo: Bool, _ ayuda: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo)
                if !listo, !ayuda.isEmpty {
                    Text(ayuda).font(.footnote).foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: listo ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(listo ? .green : .orange)
        }
    }

    private func recordatorio(_ titulo: String, _ icono: String, _ ayuda: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo)
                Text(ayuda).font(.footnote).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: icono)
        }
    }
}

/// La sección "Audio": de dónde entra, cuánto suena y la ganancia, que se guarda con el show.
struct SeccionDeAudio: View {
    private let proyecto = Proyecto.compartido
    private let audio = EntradaDeAudio.compartido

    var body: some View {
        let ganancia = proyecto.show.gananciaDeAudio
        Section("Audio") {
            if audio.sinPermiso {
                Text("Mapiko doesn't have microphone access. Allow it in Settings > Apps > Mapiko.")
                    .foregroundStyle(.red)
            } else if let f = audio.falla {
                Text(f).foregroundStyle(.red)
            } else if !audio.encendida {
                Text("Turns on only when a shader asks for audio, like MadMapper's Spectrum or Waveform.")
                    .foregroundStyle(.secondary)
            } else {
                LabeledContent("Input", value: audio.origen.isEmpty ? "—" : audio.origen)
                TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                    // De -60 dB a 0 dB.
                    let nivel = audio.cuadro(ganancia: ganancia).nivel
                    ProgressView(value: min(max((20 * log10(Double(max(nivel, 1e-6))) + 60) / 60, 0), 1)) {
                        Text("Level")
                    }
                }
            }
            let db = 20 * log10(ganancia)
            VStack(alignment: .leading, spacing: 2) {
                LabeledContent("Gain", value: "\(Int(db.rounded())) dB")
                // Al arrastrar no se escribe show.json en cada paso; se escribe al soltar.
                Deslizador(value: Binding(get: { db }, set: { v in
                    proyecto.cambiarShow(guardar: false) { $0.gananciaDeAudio = pow(10, v / 20) }
                }), in: -20...40) { arrastrando in
                    if !arrastrando { proyecto.cambiarShow { _ in } }
                }
            }
            Text("With a USB interface connected, iPadOS uses it instead of the microphone.")
                .foregroundStyle(.secondary)
        }
    }
}
