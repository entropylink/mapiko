// Lo mismo en varias superficies, sincronizado: el botón de Content y la hoja donde se eligen. Lo que hace el
// vínculo está en MapikoCore/Vinculos.swift.

import MapikoCore
import SwiftUI

/// Los renglones de Content: sin vínculo, el botón para ponerlo en más superficies; con vínculo, con cuántas va y
/// cómo se ve.
struct ControlesDeVinculo: View {
    let capa: CapaDeMapeo
    @State private var eligiendo = UserDefaults.standard.string(forKey: "vinculos") == "hoja"
    private let proyecto = Proyecto.compartido

    var body: some View {
        let juntas = proyecto.mapeo.vinculadas(capa.id)
        let elegidas = proyecto.idsElegidos.count
        if juntas.count > 1 {
            VStack(alignment: .leading, spacing: 12) {
                Label("Linked · \(juntas.count) surfaces in sync", systemImage: "link")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Marca.lima)
                Picker("How it shows", selection: Binding(get: { capa.unida }, set: { si in
                    proyecto.cambiar { m in if let i = m.indice(capa.id) { m.capas[i].unida = si } }
                })) {
                    Text("Same on Each").tag(false)
                    Text("One Picture").tag(true)
                }
                .pickerStyle(.segmented)
                HStack(spacing: 8) {
                    Button { eligiendo = true } label: {
                        Text("Surfaces…").frame(maxWidth: .infinity, minHeight: 30)
                    }
                    Menu {
                        Button("Unlink \(capa.nombre)") { proyecto.cambiar { $0.desvincular([capa.id]) } }
                        Button("Unlink All \(juntas.count)") { proyecto.cambiar { $0.desvincular(Set(juntas)) } }
                    } label: {
                        Text("Unlink").frame(maxWidth: .infinity, minHeight: 30)
                    }
                }
                .buttonStyle(.bordered)
                Text("What you change on one changes on all of them: content, sliders, sound, effects and color. Opacity and blend stay with each one.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
            .sheet(isPresented: $eligiendo) { HojaDeVinculo(capa: capa) }
        } else {
            // Con varias elegidas ya se sabe cuáles: se vinculan de una vez. La hoja es para cuando falta elegirlas.
            Button { if elegidas > 1 { proyecto.vincularElegidas() } else { eligiendo = true } } label: {
                Label(elegidas > 1 ? "Link These \(elegidas) Surfaces" : "Put on More Surfaces", systemImage: "link")
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.bordered)
            .disabled(capa.contenido == .nada)
            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            .sheet(isPresented: $eligiendo) { HojaDeVinculo(capa: capa) }
        }
    }
}

/// En qué superficies va lo mismo que en `capa`, y si cada una lo muestra completo o entre todas forman una imagen.
/// Sin `capa` (no hay ninguna elegida), se marcan todas las que van juntas y muestran lo de la primera que tenga algo.
struct HojaDeVinculo: View {
    let capa: CapaDeMapeo?
    @Environment(\.dismiss) private var cerrar
    @State private var elegidas: Set<Int>
    @State private var unida: Bool
    private let proyecto = Proyecto.compartido

    init(capa: CapaDeMapeo?) {
        self.capa = capa
        let p = Proyecto.compartido
        _elegidas = State(initialValue: capa.map { Set(p.mapeo.vinculadas($0.id) + p.idsElegidos).subtracting([$0.id]) } ?? [])
        _unida = State(initialValue: capa.map { $0.vinculo != nil && $0.unida } ?? false)
    }

    var body: some View {
        let otras = proyecto.mapeo.capas.reversed().filter { $0.id != capa?.id && $0.superficie.forma != .mascara }
        let marcadas = otras.filter { elegidas.contains($0.id) }
        let puestas = marcadas.count
        let fuente = capa ?? marcadas.first { $0.contenido != .nada } ?? marcadas.first
        let total = puestas + (capa == nil ? 0 : 1)
        NavigationStack {
            List {
                Section("How It Shows") {
                    modo(false, "Same on Each", "square.grid.2x2",
                         "Every surface shows the whole picture, all moving at the same time.")
                    modo(true, "One Picture", "rectangle.split.3x1",
                         "One big picture runs across all of them. Each shows the part where it sits on the wall.")
                }
                Section {
                    if otras.isEmpty {
                        Text(capa == nil ? "No surfaces yet. Add some in the Surfaces tab first." : "There's only this surface. Add more in the Surfaces tab first.")
                            .foregroundStyle(Marca.tenue)
                    }
                    ForEach(otras) { c in renglon(c) }
                } header: {
                    HStack {
                        Text(fuente.map { "Show \($0.contenido.nombre) On" } ?? "Which Ones")
                        Spacer()
                        if otras.count > 1 {
                            Button(puestas == otras.count ? "Select None" : "Select All") {
                                elegidas = puestas == otras.count ? [] : Set(otras.map(\.id))
                            }
                            .font(.subheadline.weight(.semibold))
                            .textCase(nil)
                        }
                    }
                } footer: {
                    Text("They take the content, effects, sound and color of \(fuente?.nombre ?? "the first one that shows something"), and keep their shape. Undo brings back what they had.")
                }
            }
            .listaDeMapiko()
            .navigationTitle("Same on Several Surfaces")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(total < 2 ? "Link" : "Link \(total)") {
                        if let fuente { proyecto.vincular(Set(marcadas.map(\.id)), con: fuente.id, unida: unida) }
                        cerrar()
                    }
                    .disabled(total < 2)
                }
            }
        }
    }

    private func modo(_ una: Bool, _ nombre: String, _ icono: String, _ detalle: String) -> some View {
        Button { unida = una } label: {
            HStack(spacing: 14) {
                Image(systemName: icono).font(.title2).frame(width: 34)
                    .foregroundStyle(unida == una ? Marca.lima : Marca.tenue)
                VStack(alignment: .leading, spacing: 2) {
                    Text(nombre).font(.headline).foregroundStyle(.white)
                    Text(detalle).font(.subheadline).foregroundStyle(Marca.tenue)
                }
                Spacer(minLength: 8)
                marca(unida == una)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(unida == una ? .isSelected : [])
    }

    private func renglon(_ c: CapaDeMapeo) -> some View {
        let puesta = elegidas.contains(c.id)
        return Button {
            if puesta { elegidas.remove(c.id) } else { elegidas.insert(c.id) }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: c.oculta ? "eye.slash" : c.superficie.forma.icono).frame(width: 34)
                    .foregroundStyle(Marca.tenue)
                Text(c.nombre).foregroundStyle(.white)
                Spacer(minLength: 8)
                Text(c.contenido.nombre).foregroundStyle(Marca.tenue).lineLimit(1)
                marca(puesta)
            }
            .frame(minHeight: 32)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(puesta ? .isSelected : [])
    }

    private func marca(_ si: Bool) -> some View {
        Image(systemName: si ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .foregroundStyle(si ? Marca.lima : Marca.tenue)
    }
}
