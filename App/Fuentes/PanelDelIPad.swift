// La pantalla del iPad: el editor a la izquierda; a la derecha, qué sale por el proyector, la lista de
// superficies, los ajustes de la elegida, el medidor y lo que el sistema dice de la salida y del iPad.
import MapikoCore
import Metal
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct PanelDelIPad: View {
    private let estado = EstadoSalida.compartido
    private let medidor = Medidor.compartido
    @Bindable private var proyecto = Proyecto.compartido
    @State private var importando = false
    @State private var hayError = false
    @State private var error = ""
    @State private var renombrando = false
    @State private var nombreNuevo = ""

    var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                EditorDeMapeo()
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(white: 0.08))
                Divider()
                lista
                    .frame(width: 360)
            }
            .navigationTitle("Mapiko")
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(isPresented: $importando, allowedContentTypes: [.image, .movie]) { resultado in
                do {
                    try proyecto.importar(resultado.get())
                } catch {
                    self.error = error.localizedDescription
                    hayError = true
                }
            }
            .alert("No se pudo importar", isPresented: $hayError) {
                Button("OK") {}
            } message: {
                Text(error)
            }
            .alert("Nombre de la superficie", isPresented: $renombrando) {
                TextField("Nombre", text: $nombreNuevo)
                Button("Cancelar", role: .cancel) {}
                Button("Listo") { renombrar() }
            }
            .onChange(of: proyecto.salida) { proyecto.guardar() }
        }
    }

    private var lista: some View {
        List {
            Section("Salida") {
                Picker("Salida", selection: $proyecto.salida) {
                    ForEach(ModoDeSalida.allCases, id: \.self) { Text($0.nombre) }
                }
                .pickerStyle(.segmented)
                if estado.info == nil {
                    Text("Sin proyector. Se puede mapear con la vista previa; al conectarlo, la salida se retoma sola.")
                        .foregroundStyle(.secondary)
                }
            }
            superficies
            if let c = proyecto.elegida {
                ajustes(c)
            }
            Section("Opciones") {
                Toggle("Ver el contenido en el iPad", isOn: $proyecto.vistaPrevia)
                Toggle("Soldar esquinas", isOn: $proyecto.soldar)
            }
            medicion
            Section("Proyector") {
                if let i = estado.info {
                    LabeledContent("Pixeles", value: Self.tam(i.pixeles))
                    LabeledContent("Puntos", value: "\(Self.tam(i.puntos)) a escala \(Double(i.escala))")
                    LabeledContent("Hz máximos", value: "\(i.hzMax)")
                    LabeledContent("Modo actual", value: i.modoActual)
                    LabeledContent("Modo preferido", value: i.modoPreferido)
                    LabeledContent("Modos que ofrece", value: i.modos.joined(separator: ", "))
                    LabeledContent("Compensación de overscan", value: i.overscan)
                } else {
                    Text("Si el adaptador ya está conectado y el proyector muestra la pantalla del iPad, activa la duplicación de pantalla en Ajustes > Pantalla y brillo.")
                        .foregroundStyle(.secondary)
                }
            }
            Section("iPad") {
                LabeledContent("iPadOS", value: UIDevice.current.systemVersion)
                // Se refresca cada 2 segundos para que la temperatura esté al día.
                TimelineView(.periodic(from: .now, by: 2)) { _ in
                    LabeledContent("Temperatura", value: Self.termico)
                }
                LabeledContent("Texturas BC (para HAP)", value: Self.bc)
                LabeledContent("MapikoCore", value: Self.nucleo)
            }
        }
    }

    // MARK: Superficies

    /// La de más arriba primero, como se ven en la pared.
    private var superficies: some View {
        Section {
            ForEach(proyecto.mapeo.capas.reversed()) { c in
                fila(c)
            }
        } header: {
            HStack {
                Text("Superficies")
                Spacer()
                Menu {
                    Button("Cuadro") { agregar(.cuadro) }
                    Button("Triángulo") { agregar(.triangulo) }
                    Button("Círculo") { agregar(.circulo) }
                } label: {
                    Label("Agregar", systemImage: "plus")
                }
                .textCase(nil)
            }
        }
    }

    private func fila(_ c: CapaDeMapeo) -> some View {
        let elegida = proyecto.seleccion?.id == c.id
        return HStack {
            Button {
                proyecto.seleccion = Toque(c.id)
            } label: {
                Text(c.nombre)
                    .fontWeight(elegida ? .semibold : .regular)
                    .foregroundStyle(c.oculta ? Color.secondary : Color.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                proyecto.cambiar { m in
                    if let i = m.indice(c.id) { m.capas[i].oculta.toggle() }
                }
            } label: {
                Image(systemName: c.oculta ? "eye.slash" : "eye")
            }
            Button {
                proyecto.cambiar { m in
                    if let i = m.indice(c.id) { m.capas[i].bloqueada.toggle() }
                }
            } label: {
                Image(systemName: c.bloqueada ? "lock.fill" : "lock.open")
            }
        }
        .buttonStyle(.borderless)
        .listRowBackground(elegida ? Color.accentColor.opacity(0.18) : nil)
    }

    private func agregar(_ forma: Forma) {
        var id = 0
        proyecto.cambiar { m in id = m.nueva(forma) }
        proyecto.seleccion = Toque(id)
    }

    // MARK: La superficie elegida

    private func ajustes(_ c: CapaDeMapeo) -> some View {
        Section("Superficie elegida") {
            Menu {
                Button(Contenido.alineacion.nombre) { asignar(.alineacion, a: c.id) }
                Button(Contenido.blanco.nombre) { asignar(.blanco, a: c.id) }
                ForEach(proyecto.medios, id: \.self) { m in
                    Button(m.nombre) { asignar(m, a: c.id) }
                }
            } label: {
                LabeledContent("Contenido", value: c.contenido.nombre)
            }
            Button("Importar imagen o video…") { importando = true }
            if c.superficie.forma != .triangulo {
                Menu {
                    ForEach(tamanosDeMalla, id: \.self) { n in
                        Button(n == 0 ? "Sin malla" : "\(n)×\(n)") {
                            proyecto.cambiar { m in m.cambiarMalla(c.id, a: n) }
                        }
                    }
                } label: {
                    LabeledContent("Malla de ajuste", value: Self.nombreDeMalla(c.superficie.malla))
                }
                Menu {
                    ForEach(Self.difuminados, id: \.valor) { d in
                        Button(d.nombre) {
                            proyecto.cambiar { m in
                                if let i = m.indice(c.id) { m.capas[i].difuminado = d.valor }
                            }
                        }
                    }
                } label: {
                    LabeledContent("Borde", value: Self.nombreDeBorde(c.difuminado))
                }
            }
            HStack {
                Button("Renombrar") {
                    nombreNuevo = c.nombre
                    renombrando = true
                }
                Spacer()
                Button {
                    proyecto.cambiar { m in m.mover(c.id, 1) }
                } label: {
                    Image(systemName: "arrow.up")
                }
                Button {
                    proyecto.cambiar { m in m.mover(c.id, -1) }
                } label: {
                    Image(systemName: "arrow.down")
                }
                Button {
                    var id: Int?
                    proyecto.cambiar { m in id = m.duplicar(c.id) }
                    if let id { proyecto.seleccion = Toque(id) }
                } label: {
                    Image(systemName: "plus.square.on.square")
                }
                Button(role: .destructive) {
                    proyecto.cambiar { m in m.borrar(c.id) }
                } label: {
                    Image(systemName: "trash")
                }
            }
            .buttonStyle(.borderless)
        }
    }

    private static let difuminados: [(nombre: String, valor: Double)] = [
        ("Duro", 0), ("Suave", 0.03), ("Difuminado", 0.08), ("Muy difuminado", 0.2),
    ]

    private static func nombreDeBorde(_ valor: Double) -> String {
        difuminados.first(where: { $0.valor == valor })?.nombre ?? "\(valor)"
    }

    private static func nombreDeMalla(_ m: Malla?) -> String {
        guard let m else { return "sin malla" }
        return "\(m.nx)×\(m.ny)"
    }

    private func asignar(_ contenido: Contenido, a id: Int) {
        proyecto.cambiar { m in
            if let i = m.indice(id) { m.capas[i].contenido = contenido }
        }
    }

    private func renombrar() {
        let nombre = nombreNuevo.trimmingCharacters(in: .whitespaces)
        guard let id = proyecto.seleccion?.id, !nombre.isEmpty else { return }
        proyecto.cambiar { m in
            if let i = m.indice(id) { m.capas[i].nombre = String(nombre.prefix(40)) }
        }
    }

    // MARK: Medidor y sistema

    private var medicion: some View {
        Section("Medidor") {
            LabeledContent("Cuadros por segundo", value: "\(medidor.fps) de \(medidor.hz)")
            LabeledContent("Cuadros perdidos", value: "\(medidor.perdidos)")
            LabeledContent("Pausas", value: "\(medidor.pausas)")
            LabeledContent("Tiempo por cuadro", value: String(format: "%.1f ms", medidor.msPorCuadro))
            LabeledContent("Contando desde", value: medidor.desde.formatted(date: .omitted, time: .shortened))
            Button("Reiniciar el contador") { medidor.reiniciar() }
        }
    }

    private static func tam(_ s: CGSize) -> String {
        "\(Int(s.width))×\(Int(s.height))"
    }

    private static var termico: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: "normal"
        case .fair: "tibio"
        case .serious: "serio"
        case .critical: "crítico"
        @unknown default: "desconocido"
        }
    }

    private static let bc: String = {
        guard let gpu = MTLCreateSystemDefaultDevice() else { return "sin GPU" }
        return gpu.supportsBCTextureCompression ? "sí" : "no"
    }()

    /// Prueba de que MapikoCore se compiló para el iPad: la misma homografía de las pruebas en Windows.
    private static let nucleo: String = {
        let q: [Punto] = [Punto(100, 120), Punto(900, 60), Punto(960, 700), Punto(80, 620)]
        guard let h = Homografia(q) else { return "falló" }
        let c = h.aplicar(0.5, 0.5)
        return "funciona · centro en (\(Int(c.x)), \(Int(c.y)))"
    }()
}
