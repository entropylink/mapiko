// La pantalla del iPad. Arriba, la barra con el estado del proyector, deshacer, Aprender MIDI, el proyecto y
// la entrada al show. A la izquierda, el lienzo. A la derecha, una columna con tres pestañas:
// Superficies (dónde va cada cosa), Contenido (qué lleva la elegida) y Show (cues, timeline, tempo, MIDI, audio).
// Lo del sistema (salida, proyector, medidor, iPad, bitácora) se abre desde el estado del proyector.
import MapikoCore
import Metal
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Las tres pestañas de la columna. Se recuerda la última (y se puede pedir al abrir con `-pestanaDelPanel`).
enum Pestana: String, CaseIterable {
    case superficies, contenido, show

    var nombre: String {
        switch self {
        case .superficies: "Superficies"
        case .contenido: "Contenido"
        case .show: "Show"
        }
    }
}

struct PanelDelIPad: View {
    @Bindable private var proyecto = Proyecto.compartido
    @AppStorage("pestanaDelPanel") private var pestana = Pestana.superficies
    @State private var importando = false
    @State private var hayError = false
    @State private var queFallo = ""
    @State private var error = ""
    @State private var renombrando = false
    @State private var nombreNuevo = ""
    @State private var creandoGrupo = false
    @State private var deFotos: PhotosPickerItem?
    /// Un video de Fotos puede tardar (si está en iCloud, primero se baja): mientras, se dice que viene.
    @State private var trayendoDeFotos = false
    @State private var viendoShaders = false
    @State private var viendoEfectos = false
    @State private var avisandoVideo = false
    @State private var exportando = false
    /// Un solo selector de Archivos para todo: SwiftUI ignora un segundo .fileImporter en la misma vista
    /// (por eso "De Archivos" no hacía nada). `abriendoShow` dice para qué se abrió.
    @State private var abriendoShow = false
    @State private var showPorAbrir: URL?
    @State private var confirmandoShow = false
    @State private var viendoEstado = false
    @State private var antesDelShow = false
    @State private var sinCues = false

    var body: some View {
        NavigationStack {
            conCambios(conArchivos(conAvisos(principal)))
        }
    }

    private var principal: some View {
            HStack(spacing: 0) {
                // En modo show la geometría no se toca, ni la timeline (se maneja con GO desde el panel).
                VStack(spacing: 0) {
                    EditorDeMapeo()
                        .disabled(proyecto.show.modoShow)
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Marca.lienzo)
                    if proyecto.timeline != nil {
                        Divider()
                        EditorDeTimeline()
                            .disabled(proyecto.show.modoShow)
                            .frame(height: 260)
                    }
                }
                Divider()
                Group {
                    if proyecto.show.modoShow {
                        PanelDelShow()
                    } else {
                        columna
                    }
                }
                .frame(width: 360)
                .background(Marca.fondo)
            }
            .task { EntradaMIDI.compartido.arrancar() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Marca.alto, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar { barra }
    }

    /// Los avisos y las hojas que se abren encima.
    private func conAvisos(_ v: some View) -> some View {
        v
            .alert(queFallo, isPresented: $hayError) {
                Button("OK") {}
            } message: {
                Text(error)
            }
            .alert("Este video puede ir trabado", isPresented: $avisandoVideo, presenting: proyecto.videoConAvisos) { v in
                if v.convertible {
                    Button("Convertir") { proyecto.convertir(v.nombre) }
                }
                Button(v.convertible ? "Usar así" : "OK", role: .cancel) {}
            } message: { v in
                let lineas = v.avisos.map(\.texto)
                Text((lineas + (v.convertible ? ["Convertirlo a HEVC del tamaño del proyector lo deja ligero."] : []))
                    .joined(separator: "\n\n"))
            }
            .sheet(isPresented: $exportando) {
                Exportador(url: Proyecto.carpeta) { exportando = false }
            }
            .sheet(isPresented: $antesDelShow) {
                GuiaDelOperador { entrar in
                    antesDelShow = false
                    guard entrar else { return }
                    proyecto.seleccion = nil
                    proyecto.cambiarShow { $0.modoShow = true }
                }
            }
            .alert("Para el show hace falta un cue", isPresented: $sinCues) {
                Button("Guardar uno con lo de ahora") {
                    proyecto.guardarCue()
                    antesDelShow = true
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Un cue guarda qué lleva cada superficie y cómo se ve. En el show, GO pasa de un cue al siguiente.")
            }
    }

    /// Abrir un show (desde Archivos o tocando un .mapiko) y los nombres que se escriben.
    private func conArchivos(_ v: some View) -> some View {
        v
            .fileImporter(isPresented: $importando,
                          allowedContentTypes: abriendoShow ? [.showDeMapiko, .folder] : [.data, .folder],
                          allowsMultipleSelection: !abriendoShow) { resultado in
                if abriendoShow {
                    switch resultado {
                    case .success(let urls):
                        guard let url = urls.first else { return }
                        showPorAbrir = url
                        confirmandoShow = true
                    case .failure(let error):
                        avisar("No se pudo abrir el show", error)
                    }
                } else {
                    // Archivos incluye el SSD o la memoria conectada al iPad. Una carpeta o un .fs con sus archivos es un shader.
                    do {
                        try proyecto.importar(resultado.get())
                    } catch {
                        avisar("No se pudo importar", error)
                    }
                }
            }
            .confirmationDialog("¿Abrir este show?", isPresented: $confirmandoShow, titleVisibility: .visible,
                                presenting: showPorAbrir) { url in
                Button("Abrir \(url.deletingPathExtension().lastPathComponent)") {
                    do {
                        try proyecto.abrirShow(url)
                    } catch {
                        avisar("No se pudo abrir el show", error)
                    }
                }
            } message: { _ in
                Text("El show de ahora no se borra: queda en Archivos > En mi iPad > Mapiko > Anteriores.")
            }
            .onOpenURL { url in
                guard url.pathExtension == "mapiko" else { return }
                showPorAbrir = url
                confirmandoShow = true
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
    }

    private func conCambios(_ v: some View) -> some View {
        v
            .onChange(of: proyecto.salida) { proyecto.guardar() }
            .onChange(of: deFotos) { importarDeFotos() }
            .onChange(of: proyecto.aprendiendoMIDI) {
                proyecto.porAprender = nil
                proyecto.destinoDe = nil
            }
            .onChange(of: proyecto.videoConAvisos) { avisandoVideo = proyecto.videoConAvisos != nil }
            .onChange(of: avisandoVideo) { if !avisandoVideo { proyecto.videoConAvisos = nil } }
            .onChange(of: proyecto.falla) {
                guard let f = proyecto.falla else { return }
                proyecto.falla = nil
                queFallo = "Algo no salió"
                error = f
                hayError = true
            }
            .onAppear {
                // Para las capturas de la nube (simulador): abrir en horizontal y con una superficie ya elegida.
                guard UserDefaults.standard.bool(forKey: "captura") else { return }
                if let c = proyecto.mapeo.capas.last { proyecto.seleccion = Toque(c.id) }
                for case let escena as UIWindowScene in UIApplication.shared.connectedScenes
                where escena.session.role == .windowApplication {
                    escena.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
                }
            }
    }

    // MARK: La barra de arriba

    @ToolbarContentBuilder
    private var barra: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            HStack(spacing: 10) {
                Text("MAPIKO")
                    .font(.headline.weight(.heavy))
                    .tracking(3)
                    .foregroundStyle(Marca.lima)
                    .fixedSize()
                if proyecto.show.modoShow {
                    Text("En función")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Marca.lima, in: Capsule())
                        .foregroundStyle(Marca.fondo)
                }
            }
            .accessibilityElement(children: .combine)
        }
        ToolbarItem(placement: .principal) {
            Button { viendoEstado = true } label: { EstadoDelProyector() }
                .buttonStyle(.plain)
                .popover(isPresented: $viendoEstado) {
                    PanelDeEstado()
                        .frame(width: 400, height: 620)
                }
                .help("Salida, proyector, medidor, iPad y bitácora")
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if !proyecto.show.modoShow {
                Button { proyecto.deshacer() } label: { Label("Deshacer", systemImage: "arrow.uturn.backward") }
                    .disabled(!proyecto.puedeDeshacer)
                    .keyboardShortcut("z", modifiers: .command)
                Button { proyecto.rehacer() } label: { Label("Rehacer", systemImage: "arrow.uturn.forward") }
                    .disabled(!proyecto.puedeRehacer)
                    .keyboardShortcut("z", modifiers: [.command, .shift])
            }
            Toggle(isOn: $proyecto.aprendiendoMIDI) {
                Label("Aprender MIDI", systemImage: "pianokeys")
            }
            .toggleStyle(.button)
            .tint(Marca.cian)
            .help("Aprender MIDI: toca un control de Mapiko y luego mueve el del controlador")
            if !proyecto.show.modoShow {
                menuDelProyecto
                Button {
                    if proyecto.show.cues.isEmpty { sinCues = true } else { antesDelShow = true }
                } label: {
                    Label("Show", systemImage: "play.fill")
                        .labelStyle(.titleAndIcon)
                        .foregroundStyle(Marca.fondo)
                }
                .buttonStyle(.borderedProminent)
                .help("Entrar a modo show: GO, cues y opacidades, con la geometría bloqueada")
            }
        }
    }

    /// Versiones del mapeo y el paquete de show (la carpeta del proyecto completa, en un solo archivo .mapiko).
    private var menuDelProyecto: some View {
        Menu {
            Section("Versiones del mapeo (una al abrir la app)") {
                Button("Guardar versión ahora", systemImage: "clock.badge.checkmark") { proyecto.guardarVersion() }
                Menu("Volver a una versión", systemImage: "clock.arrow.circlepath") {
                    ForEach(proyecto.versiones, id: \.self) { v in
                        Button(proyecto.fecha(de: v)) { proyecto.volverA(v) }
                    }
                }
                .disabled(proyecto.versiones.isEmpty)
            }
            Section("El show en un archivo .mapiko (mapeo, medios y foto)") {
                Button("Guardar copia del show…", systemImage: "square.and.arrow.up") { exportando = true }
                Button("Abrir un show…", systemImage: "folder") {
                    abriendoShow = true
                    importando = true
                }
            }
        } label: {
            Label("Proyecto", systemImage: "folder")
        }
        .help("Versiones, guardar copia y abrir un show")
    }

    // MARK: La columna

    private var columna: some View {
        VStack(spacing: 0) {
            Picker("Panel", selection: $pestana) {
                ForEach(Pestana.allCases, id: \.self) { Text($0.nombre) }
            }
            .pickerStyle(.segmented)
            .controlSize(.large)
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 4)
            VStack(spacing: 8) {
                if proyecto.aprendiendoMIDI {
                    Aviso(icono: "pianokeys", texto: textoDeAprender, color: Marca.cian)
                }
                if trayendoDeFotos {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Trayendo de Fotos… un video en iCloud tarda en bajar").font(.subheadline)
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .background(Marca.fila, in: .rect(cornerRadius: 10))
                }
                if let c = proyecto.conversion {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: c.avance) {
                            Text("Convirtiendo \(c.nombre)").font(.subheadline).lineLimit(1)
                        } currentValueLabel: {
                            Text("\(Int((c.avance * 100).rounded())) %").monospacedDigit()
                        }
                    }
                    .padding(12)
                    .background(Marca.fila, in: .rect(cornerRadius: 10))
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, proyecto.aprendiendoMIDI || proyecto.conversion != nil || trayendoDeFotos ? 8 : 0)
            switch pestana {
            case .superficies: pestanaSuperficies
            case .contenido: pestanaContenido
            case .show: pestanaShow
            }
        }
    }

    private var textoDeAprender: String {
        if let a = proyecto.porAprender {
            return "Ahora mueve o aprieta el control MIDI para: \(nombreDeAccion(a))."
        }
        return "Toca un control de Mapiko (una opacidad, un cue, un control de shader…) y luego mueve el del controlador."
    }

    // MARK: Superficies

    private var pestanaSuperficies: some View {
        List {
            Section {
                agregar
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            } header: {
                Text("Agregar")
            }
            Section {
                if proyecto.mapeo.capas.isEmpty {
                    Text("Todavía no hay superficies. Agrega una arriba.")
                        .foregroundStyle(Marca.tenue)
                }
                // La de más arriba primero, como se ven en la pared.
                ForEach(proyecto.mapeo.capas.reversed()) { c in
                    fila(c)
                }
            } header: {
                Text("En la pared (\(proyecto.mapeo.capas.count))")
            } footer: {
                Text("Toca una para elegirla. El ojo la oculta y el candado evita moverla por accidente.")
            }
            if let c = proyecto.elegida {
                forma(c)
                organizar(c)
            }
        }
        .listaDeMapiko()
    }

    /// Las cinco formas a la vista, no escondidas en un menú.
    private var agregar: some View {
        HStack(spacing: 6) {
            botonDeForma("Cuadro", "square", .cuadro)
            botonDeForma("Triángulo", "triangle", .triangulo)
            botonDeForma("Círculo", "circle", .circulo)
            botonDeForma("Línea", "line.diagonal", .linea)
            botonDeForma("Máscara", "scissors", .mascara)
        }
    }

    private func botonDeForma(_ nombre: String, _ icono: String, _ forma: Forma) -> some View {
        Button { agregar(forma) } label: {
            VStack(spacing: 6) {
                Image(systemName: icono).font(.title3)
                Text(nombre).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(Marca.alto, in: .rect(cornerRadius: 10))
            .contentShape(.rect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Agregar \(nombre.lowercased())")
    }

    private func fila(_ c: CapaDeMapeo) -> some View {
        let elegida = proyecto.seleccion?.id == c.id
        return HStack(spacing: 4) {
            Button {
                proyecto.seleccion = Toque(c.id)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: Self.icono(c.superficie.forma))
                        .font(.body.weight(.medium))
                        .foregroundStyle(elegida ? Marca.lima : Marca.tenue)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(c.nombre)
                            .fontWeight(elegida ? .semibold : .regular)
                            .foregroundStyle(c.oculta ? Marca.tenue : .white)
                            .lineLimit(1)
                        Text(c.grupo.map { "\(c.contenido.nombre) · \($0)" } ?? c.contenido.nombre)
                            .font(.caption)
                            .foregroundStyle(Marca.tenue)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(.rect)
            }
            Button {
                proyecto.cambiar { m in
                    if let i = m.indice(c.id) { m.capas[i].oculta.toggle() }
                }
            } label: {
                Image(systemName: c.oculta ? "eye.slash" : "eye")
                    .foregroundStyle(c.oculta ? Marca.tenue : .white)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(c.oculta ? "Mostrar \(c.nombre)" : "Ocultar \(c.nombre)")
            Button {
                proyecto.cambiar { m in
                    if let i = m.indice(c.id) { m.capas[i].bloqueada.toggle() }
                }
            } label: {
                Image(systemName: c.bloqueada ? "lock.fill" : "lock.open")
                    .foregroundStyle(c.bloqueada ? Marca.lima : Marca.tenue)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(c.bloqueada ? "Quitar candado a \(c.nombre)" : "Poner candado a \(c.nombre)")
        }
        .buttonStyle(.borderless)
        .listRowBackground(elegida ? Marca.elegido : nil)
        .swipeActions {
            Button("Borrar", systemImage: "trash", role: .destructive) {
                proyecto.cambiar { m in m.borrar(c.id) }
            }
            Button("Duplicar", systemImage: "plus.square.on.square") { duplicar(c.id) }
        }
    }

    private func agregar(_ forma: Forma) {
        var id = 0
        proyecto.cambiar { m in id = m.nueva(forma) }
        proyecto.seleccion = Toque(id)
    }

    private func duplicar(_ id: Int) {
        var nueva: Int?
        proyecto.cambiar { m in nueva = m.duplicar(id) }
        if let nueva { proyecto.seleccion = Toque(nueva) }
    }

    private static func icono(_ f: Forma) -> String {
        switch f {
        case .cuadro: "square"
        case .triangulo: "triangle"
        case .circulo: "circle"
        case .linea: "line.diagonal"
        case .mascara: "scissors"
        }
    }

    /// Lo que cambia la figura de la elegida: malla, borde, grosor o, en una máscara, sus puntos.
    @ViewBuilder
    private func forma(_ c: CapaDeMapeo) -> some View {
        Section("Forma de \(c.nombre)") {
            if c.superficie.forma == .mascara {
                ajustesDeMascara(c)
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
                    Opcion("Malla de ajuste", value: Self.nombreDeMalla(c.superficie.malla))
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
                    Opcion("Borde", value: Self.nombreDeBorde(c.difuminado))
                }
            }
            if c.superficie.forma == .triangulo {
                Text("Arrastra sus tres esquinas en el lienzo, o afínalas con las flechas de abajo.")
                    .foregroundStyle(Marca.tenue)
            }
        }
    }

    /// Nombre, grupo, orden, duplicar y borrar, con palabras y no solo íconos.
    private func organizar(_ c: CapaDeMapeo) -> some View {
        Section("Organizar") {
            Button {
                nombreNuevo = c.nombre
                renombrando = true
            } label: {
                Opcion("Nombre", value: c.nombre)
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
                Opcion("Grupo", value: c.grupo ?? "ninguno")
            }
            HStack(spacing: 8) {
                accion("Subir", "arrow.up") { proyecto.cambiar { m in m.mover(c.id, 1) } }
                accion("Bajar", "arrow.down") { proyecto.cambiar { m in m.mover(c.id, -1) } }
                accion("Duplicar", "plus.square.on.square") { duplicar(c.id) }
                accion("Borrar", "trash", rol: .destructive) { proyecto.cambiar { m in m.borrar(c.id) } }
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
        }
    }

    private func accion(_ nombre: String, _ icono: String, rol: ButtonRole? = nil, _ hacer: @escaping () -> Void) -> some View {
        Button(role: rol, action: hacer) {
            VStack(spacing: 4) {
                Image(systemName: icono)
                Text(nombre).font(.caption2.weight(.medium))
            }
            .frame(maxWidth: .infinity, minHeight: 50)
        }
        .buttonStyle(.bordered)
        .tint(rol == .destructive ? .red : .white)
    }

    /// Una máscara tapa de negro lo que tiene abajo. Sus puntos se mueven como esquinas; aquí se agregan,
    /// se quitan y se cambian de curva a pico.
    @ViewBuilder
    private func ajustesDeMascara(_ c: CapaDeMapeo) -> some View {
        Menu {
            Button("Lo de adentro") { invertir(c.id, false) }
            Button("Lo de afuera") { invertir(c.id, true) }
        } label: {
            Opcion("Tapa", value: c.invertida ? "lo de afuera" : "lo de adentro")
        }
        if case .esquina(let k) = proyecto.seleccion?.punto, c.superficie.pts.indices.contains(k) {
            let pico = !proyecto.mapeo.esCurva(c.id, .esquina(k))
            HStack(spacing: 8) {
                accion("Agregar punto", "plus.circle") {
                    var nuevo: Int?
                    proyecto.cambiar { m in nuevo = m.agregarPunto(c.id, despuesDe: k) }
                    if let nuevo { proyecto.seleccion = Toque(c.id, .esquina(nuevo)) }
                }
                accion(pico ? "Hacer curva" : "Hacer pico", pico ? "point.topleft.down.to.point.bottomright.curvepath" : "square") {
                    proyecto.cambiar { m in m.alternarCurva(c.id, .esquina(k)) }
                }
                accion("Quitar", "minus.circle", rol: .destructive) {
                    proyecto.cambiar { m in m.quitarPunto(c.id, k) }
                    proyecto.seleccion = Toque(c.id)
                }
                .disabled(c.superficie.pts.count <= 3)
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
        } else {
            Text("Toca un + entre dos puntos en el lienzo para agregar otro. Toca un punto para quitarlo, hacerlo pico o moverle las asas.")
                .foregroundStyle(Marca.tenue)
        }
    }

    // MARK: Contenido

    @ViewBuilder
    private var pestanaContenido: some View {
        if let c = proyecto.elegida, c.superficie.forma != .mascara {
            List {
                contenido(c)
                if case .shader(let ruta) = c.contenido {
                    ControlesDeShader(capa: c, efecto: false, ruta: ruta)
                }
                if let ruta = c.efecto, Self.llevaEfecto(c.contenido) {
                    ControlesDeShader(capa: c, efecto: true, ruta: ruta)
                }
                if Self.esArchivo(c.contenido) {
                    recorte
                }
            }
            .listaDeMapiko()
            .sheet(isPresented: $viendoShaders) {
                let actual: String? = if case .shader(let r) = c.contenido { r } else { nil }
                GaleriaDeShaders(efecto: false, elegido: actual) { elegir($0, en: c.id) }
            }
            .sheet(isPresented: $viendoEfectos) {
                GaleriaDeShaders(efecto: true, elegido: c.efecto) { elegir($0, en: c.id) }
            }
        } else if proyecto.elegida != nil {
            ContentUnavailableView("Una máscara no lleva contenido", systemImage: "scissors",
                                   description: Text("Tapa de negro lo que tiene abajo en la lista. Su forma se ajusta en Superficies."))
                .frame(maxHeight: .infinity)
        } else {
            ContentUnavailableView("Elige una superficie", systemImage: "hand.tap",
                                   description: Text("Tócala en el lienzo o en la pestaña Superficies para escoger qué lleva."))
                .frame(maxHeight: .infinity)
        }
    }

    private func contenido(_ c: CapaDeMapeo) -> some View {
        Section("Lo que lleva \(c.nombre)") {
            Menu {
                Button(Contenido.alineacion.nombre) { asignar(.alineacion, a: c.id) }
                Button(Contenido.blanco.nombre) { asignar(.blanco, a: c.id) }
                Menu("Generadores") {
                    ForEach(Generador.allCases, id: \.self) { g in
                        Button(g.nombre) { asignar(.generador(g), a: c.id) }
                    }
                }
                Button("Shaders…", systemImage: "sparkles") { viendoShaders = true }
                if !proyecto.medios.isEmpty {
                    Section("Importados") {
                        ForEach(proyecto.medios, id: \.self) { m in
                            Button(m.nombre) { asignar(m, a: c.id) }
                        }
                    }
                }
            } label: {
                Opcion("Contenido", value: c.contenido.nombre)
            }
            Button { viendoShaders = true } label: {
                Opcion("Shader", value: { if case .shader(let r) = c.contenido { return nombreDeShader(r) } else { return "elegir viéndolos" } }())
            }
            HStack(spacing: 8) {
                Button {
                    abriendoShow = false
                    importando = true
                } label: {
                    Label("De Archivos", systemImage: "folder").frame(maxWidth: .infinity, minHeight: 36)
                }
                PhotosPicker(selection: $deFotos, matching: .any(of: [.images, .videos])) {
                    Label("De Fotos", systemImage: "photo.on.rectangle").frame(maxWidth: .infinity, minHeight: 36)
                }
            }
            .buttonStyle(.bordered)
            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            Aprendible(.opacidad(c.id), "Opacidad") {
                deslizador("Opacidad", $proyecto.opacidadElegida)
            }
            Menu {
                ForEach(Mezcla.allCases, id: \.self) { mz in
                    Button(mz.nombre) {
                        proyecto.cambiar { m in
                            if let i = m.indice(c.id) { m.capas[i].mezcla = mz }
                        }
                    }
                }
            } label: {
                Opcion("Mezcla", value: c.mezcla.nombre)
            }
            if Self.llevaEfecto(c.contenido) {
                Button { viendoEfectos = true } label: {
                    Opcion("Efecto encima", value: c.efecto.map(nombreDeShader) ?? "ninguno")
                }
            }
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
            LabeledContent(nombre) {
                Text("\(Int((valor.wrappedValue * 100).rounded())) %").monospacedDigit()
            }
            Deslizador(value: valor, in: 0...1)
        }
    }

    // MARK: Show

    private var pestanaShow: some View {
        List {
            SeccionDeCues()
            SeccionDeTimelines()
            SeccionDeTempo()
            SeccionDeMIDI()
            SeccionDeAudio()
        }
        .listaDeMapiko()
    }

    // MARK: Ayudantes

    /// Imagen o video de la app Fotos, importado igual que uno de Archivos.
    private func importarDeFotos() {
        guard let item = deFotos else { return }
        trayendoDeFotos = true
        Task {
            do {
                guard let a = try await item.loadTransferable(type: ArchivoDeFotos.self) else {
                    let tipos = item.supportedContentTypes.map(\.identifier).joined(separator: ", ")
                    throw Falla("Fotos no entregó el archivo (\(tipos)). Guárdalo en Archivos e impórtalo desde ahí.")
                }
                defer { try? FileManager.default.removeItem(at: a.url.deletingLastPathComponent()) }
                try proyecto.importar(a.url)
                Bitacora.compartido.anotar("Importado de Fotos: \(a.url.lastPathComponent).")
            } catch {
                avisar("No se pudo importar", error)
            }
            trayendoDeFotos = false
            deFotos = nil
        }
    }

    private func avisar(_ titulo: String, _ e: any Error) {
        // También a la bitácora: así se puede saber desde la PC por qué no entró un video o un shader.
        Bitacora.compartido.anotar("\(titulo): \(e.localizedDescription)")
        queFallo = titulo
        error = e.localizedDescription
        hayError = true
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
        case .alineacion, .blanco, .generador, .shader: false
        }
    }

    /// Un efecto va encima de una imagen, un video o un shader.
    private static func llevaEfecto(_ c: Contenido) -> Bool {
        switch c {
        case .imagen, .video, .shader: true
        case .alineacion, .blanco, .generador: false
        }
    }

    /// Los shaders que trae la app, en dos menús: los ejemplos de Mapiko y los Materials de fábrica de MadMapper.
    @ViewBuilder
    /// Lo que se eligió en la galería de shaders (o de efectos) para la superficie `id`.
    private func elegir(_ e: GaleriaDeShaders.Eleccion, en id: Int) {
        switch e {
        case .delProyecto(let ruta): proyecto.ponerShader(ruta)
        case .incluido(let s): ponerIncluido(s)
        case .ninguno:
            proyecto.cambiar { m in
                if let i = m.indice(id) { m.capas[i].efecto = nil }
            }
        }
    }

    private func ponerIncluido(_ s: ShaderIncluido) {
        do {
            try proyecto.ponerIncluido(s)
        } catch {
            avisar("No se pudo poner el shader", error)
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
}

/// La píldora del centro de la barra: si hay proyector, a qué resolución y a cuántos cuadros va, y si hay calor.
private struct EstadoDelProyector: View {
    private let estado = EstadoSalida.compartido
    private let medidor = Medidor.compartido
    private let proyecto = Proyecto.compartido
    private let vigilante = Vigilante.compartido

    var body: some View {
        let info = estado.info
        HStack(spacing: 8) {
            Circle()
                .fill(info == nil ? Marca.tenue : Marca.lima)
                .frame(width: 9, height: 9)
            if let info {
                Text("Proyector · \(Int(info.pixeles.width))×\(Int(info.pixeles.height)) · \(medidor.fps) fps")
                    .monospacedDigit()
            } else {
                Text("Sin proyector")
            }
            if proyecto.salida == .patron {
                Text("Patrón")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Marca.tenue.opacity(0.25), in: Capsule())
            }
            if !vigilante.medidas.isEmpty {
                Image(systemName: "thermometer.high").foregroundStyle(.orange)
            }
            Image(systemName: "chevron.down").font(.caption2.weight(.bold)).foregroundStyle(Marca.tenue)
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .frame(minHeight: 36)
        .background(Marca.fila, in: Capsule())
        .contentShape(Capsule())
    }
}

/// Lo del sistema, en un solo lugar: qué sale por el proyector, lo que dice la salida, el medidor, el iPad y la bitácora.
private struct PanelDeEstado: View {
    @Bindable private var proyecto = Proyecto.compartido
    private let estado = EstadoSalida.compartido
    private let medidor = Medidor.compartido

    var body: some View {
        List {
            Section {
                Picker("Salida", selection: $proyecto.salida) {
                    ForEach(ModoDeSalida.allCases, id: \.self) { Text($0.nombre) }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Qué sale por el proyector")
            } footer: {
                if estado.info == nil {
                    Text("No hay proyector. Se puede mapear con la vista previa y, al conectarlo, la salida se retoma sola. Si el proyector enseña la pantalla del iPad, activa la duplicación de pantalla en Ajustes > Pantalla y brillo y vuelve a abrir Mapiko.")
                }
            }
            if let i = estado.info {
                Section("Proyector") {
                    LabeledContent("Pixeles", value: Self.tam(i.pixeles))
                    LabeledContent("Puntos", value: "\(Self.tam(i.puntos)) a escala \(Double(i.escala))")
                    LabeledContent("Hz máximos", value: "\(i.hzMax)")
                    LabeledContent("Modo actual", value: i.modoActual)
                    LabeledContent("Modo preferido", value: i.modoPreferido)
                    LabeledContent("Modos que ofrece", value: i.modos.joined(separator: ", "))
                    LabeledContent("Compensación de overscan", value: i.overscan)
                }
            }
            Section("Medidor") {
                LabeledContent("Cuadros por segundo", value: "\(medidor.fps) de \(medidor.hz)")
                LabeledContent("Cuadros perdidos", value: "\(medidor.perdidos)")
                LabeledContent("Pausas", value: "\(medidor.pausas)")
                LabeledContent("Tiempo por cuadro", value: String(format: "%.1f ms", medidor.msPorCuadro))
                LabeledContent("Contando desde", value: medidor.desde.formatted(date: .omitted, time: .shortened))
                Button("Reiniciar el contador") { medidor.reiniciar() }
            }
            .monospacedDigit()
            Section("iPad") {
                LabeledContent("iPadOS", value: UIDevice.current.systemVersion)
                // Se refresca cada 2 segundos para que la temperatura esté al día.
                TimelineView(.periodic(from: .now, by: 2)) { _ in
                    LabeledContent("Temperatura", value: Self.termico)
                }
                if !Vigilante.compartido.medidas.isEmpty {
                    Text(Vigilante.compartido.medidas).foregroundStyle(.orange)
                }
                if Vigilante.compartido.avisosDeMemoria > 0 {
                    LabeledContent("Avisos de poca memoria", value: "\(Vigilante.compartido.avisosDeMemoria)")
                }
                LabeledContent("Texturas BC (para HAP)", value: Self.bc)
                LabeledContent("MapikoCore", value: Self.nucleo)
            }
            SeccionDeBitacora()
        }
        .listaDeMapiko()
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

/// Un video o una imagen que llega de Fotos. El archivo que da Fotos se borra al terminar la entrega, así que
/// se copia antes a una carpeta temporal propia.
private nonisolated struct ArchivoDeFotos: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { try copia($0.file) }
        FileRepresentation(importedContentType: .image) { try copia($0.file) }
    }

    private static func copia(_ archivo: URL) throws -> ArchivoDeFotos {
        let carpeta = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        let destino = carpeta.appending(path: archivo.lastPathComponent)
        try FileManager.default.copyItem(at: archivo, to: destino)
        return ArchivoDeFotos(url: destino)
    }
}

/// Guarda una copia de la carpeta del proyecto donde se elija (Archivos, el SSD, iCloud), sin cargarla en memoria.
private struct Exportador: UIViewControllerRepresentable {
    let url: URL
    let listo: () -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let vc = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinador {
        Coordinador(listo: listo)
    }

    final class Coordinador: NSObject, UIDocumentPickerDelegate {
        let listo: () -> Void

        init(listo: @escaping () -> Void) {
            self.listo = listo
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            listo()
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            listo()
        }
    }
}

/// Un renglón que abre un menú: el nombre en blanco, lo elegido en gris y las flechitas de "se puede cambiar".
/// Sin esto, iOS pinta el renglón entero del color de acento y la lista se llena de lima.
private struct Opcion: View {
    let nombre: String
    let value: String

    init(_ nombre: String, value: String) {
        (self.nombre, self.value) = (nombre, value)
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(nombre).foregroundStyle(.white)
            Spacer(minLength: 12)
            Text(value).foregroundStyle(Marca.tenue).lineLimit(1)
            Image(systemName: "chevron.up.chevron.down")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Marca.tenue)
        }
        .contentShape(.rect)
    }
}
