// La pantalla del iPad: el editor a la izquierda; a la derecha, qué sale por el proyector, la lista de
// superficies, los ajustes de la elegida, el medidor y lo que el sistema dice de la salida y del iPad.
import MapikoCore
import Metal
import PhotosUI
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
    @State private var creandoGrupo = false
    @State private var foto: PhotosPickerItem?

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
            .alert("Grupo nuevo", isPresented: $creandoGrupo) {
                TextField("Nombre del grupo", text: $nombreNuevo)
                Button("Cancelar", role: .cancel) {}
                Button("Listo") {
                    let nombre = nombreNuevo.trimmingCharacters(in: .whitespaces)
                    if let id = proyecto.seleccion?.id, !nombre.isEmpty { agrupar(id, en: String(nombre.prefix(40))) }
                }
            }
            .onChange(of: proyecto.salida) { proyecto.guardar() }
            .onChange(of: proyecto.fondoOpacidad) { proyecto.guardar() }
            .onChange(of: foto) { cargarFoto() }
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
                if c.superficie.forma != .mascara, Self.esArchivo(c.contenido) {
                    recorte
                }
            }
            Section("Opciones") {
                Toggle("Ver el contenido en el iPad", isOn: $proyecto.vistaPrevia)
                Toggle("Soldar esquinas", isOn: $proyecto.soldar)
            }
            fotoDeFondo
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
                    Button("Línea") { agregar(.linea) }
                    Button("Máscara") { agregar(.mascara) }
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
                Text(c.grupo.map { "\(c.nombre) · \($0)" } ?? c.nombre)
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
        Section(c.superficie.forma == .mascara ? "Máscara elegida" : "Superficie elegida") {
            if c.superficie.forma == .mascara {
                ajustesDeMascara(c)
            } else {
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
            }
            if c.superficie.forma == .linea {
                Stepper {
                    LabeledContent("Grosor", value: "\(Int((c.superficie.grosor ?? 0).rounded())) px")
                } onIncrement: {
                    cambiarGrosor(c.id, 1)
                } onDecrement: {
                    cambiarGrosor(c.id, -1)
                }
            }
            if [.cuadro, .circulo].contains(c.superficie.forma) {
                Menu {
                    ForEach(tamanosDeMalla, id: \.self) { n in
                        Button(n == 0 ? "Sin malla" : "\(n)×\(n)") {
                            proyecto.cambiar { m in m.cambiarMalla(c.id, a: n) }
                        }
                    }
                } label: {
                    LabeledContent("Malla de ajuste", value: Self.nombreDeMalla(c.superficie.malla))
                }
            }
            if c.superficie.forma != .triangulo {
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
            Menu {
                Button("Sin grupo") { agrupar(c.id, en: nil) }
                ForEach(proyecto.mapeo.grupos, id: \.self) { g in
                    Button(g) { agrupar(c.id, en: g) }
                }
                Button("Grupo nuevo…") {
                    nombreNuevo = ""
                    creandoGrupo = true
                }
            } label: {
                LabeledContent("Grupo", value: c.grupo ?? "ninguno")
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

    /// Una máscara tapa de negro lo que tiene abajo. Sus puntos se mueven como esquinas; aquí se agregan,
    /// se quitan y se cambian de curva a pico.
    @ViewBuilder
    private func ajustesDeMascara(_ c: CapaDeMapeo) -> some View {
        Menu {
            Button("Lo de adentro") { invertir(c.id, false) }
            Button("Lo de afuera") { invertir(c.id, true) }
        } label: {
            LabeledContent("Tapa", value: c.invertida ? "lo de afuera" : "lo de adentro")
        }
        if case .esquina(let k) = proyecto.seleccion?.punto, c.superficie.pts.indices.contains(k) {
            let pico = c.superficie.picosCompletos[k]
            HStack {
                Button("Agregar punto") {
                    var nuevo: Int?
                    proyecto.cambiar { m in nuevo = m.agregarPunto(c.id, despuesDe: k) }
                    if let nuevo { proyecto.seleccion = Toque(c.id, .esquina(nuevo)) }
                }
                Spacer()
                Button(pico ? "Hacer curva" : "Hacer pico") {
                    proyecto.cambiar { m in m.alternarPico(c.id, k) }
                }
                Spacer()
                Button("Quitar", role: .destructive) {
                    proyecto.cambiar { m in m.quitarPunto(c.id, k) }
                    proyecto.seleccion = Toque(c.id)
                }
                .disabled(c.superficie.pts.count <= 3)
            }
            .buttonStyle(.borderless)
        } else {
            Text("Toca un punto de la máscara para agregar otro junto a él, quitarlo o hacerlo pico.")
                .foregroundStyle(.secondary)
        }
    }

    /// Qué parte de la imagen o del video va en la superficie, para repartir un video entre varias.
    private var recorte: some View {
        Section("Recorte de entrada") {
            deslizador("Izquierda", $proyecto.recorteElegido.x)
            deslizador("Arriba", $proyecto.recorteElegido.y)
            deslizador("Ancho", $proyecto.recorteElegido.ancho)
            deslizador("Alto", $proyecto.recorteElegido.alto)
            Button("Usar toda la imagen") { proyecto.recorteElegido = .completo }
                .disabled(proyecto.recorteElegido == .completo)
        }
    }

    private func deslizador(_ nombre: String, _ valor: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            LabeledContent(nombre, value: "\(Int((valor.wrappedValue * 100).rounded())) %")
            Slider(value: valor, in: 0...1)
        }
    }

    private var fotoDeFondo: some View {
        Section("Foto de fondo") {
            PhotosPicker(selection: $foto, matching: .images) {
                Text(proyecto.fondo == nil ? "Elegir foto…" : "Cambiar foto…")
            }
            if proyecto.fondo != nil {
                VStack(alignment: .leading, spacing: 2) {
                    LabeledContent("Opacidad", value: "\(Int((proyecto.fondoOpacidad * 100).rounded())) %")
                    Slider(value: $proyecto.fondoOpacidad, in: 0...1)
                }
                Button("Quitar foto", role: .destructive) { proyecto.quitarFondo() }
            }
            Text("Tómala parado junto al proyector, apuntando a la pared, para trazar encima. Solo se ve en el iPad.")
                .foregroundStyle(.secondary)
        }
    }

    private func cargarFoto() {
        guard let item = foto else { return }
        Task {
            do {
                if let datos = try await item.loadTransferable(type: Data.self) {
                    try proyecto.ponerFondo(datos)
                }
            } catch {
                self.error = error.localizedDescription
                hayError = true
            }
            foto = nil
        }
    }

    private func cambiarGrosor(_ id: Int, _ d: Double) {
        proyecto.cambiar(clave: "grosor \(id)") { m in
            if let i = m.indice(id) { m.capas[i].superficie.grosor = min(max((m.capas[i].superficie.grosor ?? 10) + d, 1), 400) }
        }
    }

    private func agrupar(_ id: Int, en grupo: String?) {
        proyecto.cambiar { m in
            if let i = m.indice(id) { m.capas[i].grupo = grupo }
        }
    }

    private func invertir(_ id: Int, _ valor: Bool) {
        proyecto.cambiar { m in
            if let i = m.indice(id) { m.capas[i].invertida = valor }
        }
    }

    private static func esArchivo(_ c: Contenido) -> Bool {
        switch c {
        case .imagen, .video: true
        case .alineacion, .blanco: false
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
