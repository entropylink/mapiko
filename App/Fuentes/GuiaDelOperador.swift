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
                        paso("Proyector conectado", salida.info != nil,
                             "Conecta el adaptador. Si el proyector enseña la pantalla del iPad, activa la duplicación en Ajustes > Pantalla y brillo.")
                        paso("Cargador conectado", [UIDevice.BatteryState.charging, .full].contains(UIDevice.current.batteryState),
                             "Un show con proyector y shaders gasta la batería en poco tiempo.")
                        paso("Espacio libre", (Bitacora.espacioLibre() ?? 0) >= 2 << 30,
                             "Quedan \(Bitacora.espacioLibre().map(Bitacora.megas) ?? "?"). Con menos de 2 GB, el guardado y los videos convertidos pueden fallar: borra algo o pasa los medios al SSD.")
                        paso("Temperatura normal", vigilante.termico == .nominal || vigilante.termico == .fair,
                             "Con calor, Mapiko pausa la vista previa y baja la resolución de los shaders. Dale aire al iPad y quítale la funda.")
                        if !proyecto.show.midi.isEmpty {
                            paso("Controlador MIDI conectado", midi.fuentes > 0,
                                 "Hay controles MIDI asignados pero no hay ningún controlador conectado.")
                        }
                        if audio.encendida {
                            paso("Audio con permiso", !audio.sinPermiso && audio.falla == nil,
                                 audio.sinPermiso ? "Dale permiso del micrófono en Ajustes > Apps > Mapiko." : (audio.falla ?? ""))
                        }
                    } header: {
                        Text("Mapiko lo revisa")
                    }
                    Section {
                        paso("Acceso guiado", UIAccessibility.isGuidedAccessEnabled,
                             "Deja el iPad dentro de Mapiko: nadie sale por accidente a otra app. Actívalo en Ajustes > Accesibilidad > Acceso guiado y empiézalo apretando tres veces el botón de arriba.")
                        recordatorio("No molestar", "bell.slash",
                                     "Desde el Centro de control, activa No molestar (o una Concentración): una llamada o un aviso no deben tapar nada. Las notificaciones no salen en el proyector, pero sí en el iPad.")
                        recordatorio("Bloqueo automático en Nunca", "lock.open",
                                     "Ajustes > Pantalla y brillo > Bloqueo automático > Nunca. Mapiko no deja que se bloquee mientras hay proyector o está en modo show, pero si se desconecta el cable el iPad volvería a bloquearse.")
                        recordatorio("Prueba el show completo", "checkmark.seal",
                                     "Corre todos los cues una vez en el lugar, con el proyector y el controlador, antes de que llegue el público.")
                    } header: {
                        Text("Lo haces tú")
                    }
                }
            }
            .navigationTitle("Antes del show")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { alTerminar(false) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Entrar a modo show") { alTerminar(true) }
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
                Text("Mapiko no tiene permiso para el micrófono. Dáselo en Ajustes > Apps > Mapiko.")
                    .foregroundStyle(.red)
            } else if let f = audio.falla {
                Text(f).foregroundStyle(.red)
            } else if !audio.encendida {
                Text("Se enciende solo cuando un shader pide audio, como Spectrum o Waveform de MadMapper.")
                    .foregroundStyle(.secondary)
            } else {
                LabeledContent("Entra por", value: audio.origen.isEmpty ? "—" : audio.origen)
                TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                    // De -60 dB a 0 dB.
                    let nivel = audio.cuadro(ganancia: ganancia).nivel
                    ProgressView(value: min(max((20 * log10(Double(max(nivel, 1e-6))) + 60) / 60, 0), 1)) {
                        Text("Nivel")
                    }
                }
            }
            let db = 20 * log10(ganancia)
            VStack(alignment: .leading, spacing: 2) {
                LabeledContent("Ganancia", value: "\(Int(db.rounded())) dB")
                // Al arrastrar no se escribe show.json en cada paso; se escribe al soltar.
                Deslizador(value: Binding(get: { db }, set: { v in
                    proyecto.cambiarShow(guardar: false) { $0.gananciaDeAudio = pow(10, v / 20) }
                }), in: -20...40) { arrastrando in
                    if !arrastrando { proyecto.cambiarShow { _ in } }
                }
            }
            Text("Con una interfaz USB conectada, iPadOS la usa en lugar del micrófono.")
                .foregroundStyle(.secondary)
        }
    }
}
