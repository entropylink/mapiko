// Straighten the Wall: si el proyector no está de frente, lo que proyecta sale como trapecio. Aquí se corrige una sola
// vez, viendo una rejilla en la pared, y lo usan todas las superficies con Don't Distort (ver Plano.swift).
import MapikoCore
import SwiftUI

struct HojaDeLaPared: View {
    @Bindable private var proyecto = Proyecto.compartido
    @Environment(\.dismiss) private var cerrar
    @State private var salidaAntes: ModoDeSalida?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Look at the wall, not at the iPad. Move the sliders until the squares are square and the circles are round. If they already are, you don't need this.")
                    if proyecto.congelado {
                        Text("The projector is frozen. Unfreeze it to see the grid.").foregroundStyle(.orange)
                    }
                }
                Section {
                    fila("Left / Right", $proyecto.pared.lados, -Pared.maximo...Pared.maximo, "%.1f°")
                    fila("Up / Down", $proyecto.pared.altura, -Pared.maximo...Pared.maximo, "%.1f°")
                    fila("Width", $proyecto.pared.ancho, 0.6...1.6, "%.2f×")
                    fila("Level", $proyecto.pared.nivel, -10...10, "%.1f°")
                } footer: {
                    Text("Left / Right: when one side of the grid is taller. Up / Down: when the top is wider or narrower than the bottom. You do it once per place, and every surface with Don't Distort uses it. The surfaces themselves don't move.")
                }
                Section {
                    Button("Reset") { proyecto.pared = Pared() }
                        .disabled(proyecto.pared == Pared())
                }
            }
            .listaDeMapiko()
            .navigationTitle("Straighten the Wall")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { cerrar() } }
            }
        }
        .onAppear {
            salidaAntes = proyecto.salida
            proyecto.salida = .mapeo
            Motor.enderezando = true
        }
        .onDisappear {
            Motor.enderezando = false
            if let s = salidaAntes { proyecto.salida = s }
            proyecto.guardar()
        }
    }

    private func fila(_ nombre: String, _ valor: Binding<Double>, _ rango: ClosedRange<Double>, _ formato: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            LabeledContent(nombre) { Text(String(format: formato, valor.wrappedValue)).monospacedDigit() }
            Deslizador(value: valor, in: rango)
        }
    }
}
