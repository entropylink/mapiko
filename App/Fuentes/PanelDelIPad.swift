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
        case .superficies: "Surfaces"
        case .contenido: "Content"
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
    /// La pintura abierta en Live Paint, a pantalla completa.
    @State private var pintando: PinturaAbierta?
    @State private var mapeandoConIA = false
    @State private var enderezando = false
    @State private var creandoConClaude = false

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
                    if !proyecto.show.modoShow {
                        TiraDeSuperficies().background(Marca.lienzo)
                    }
                    Divider()
                    TiraDeEscenas()
                    if proyecto.timeline != nil {
                        Divider()
                        EditorDeTimeline()
                            .disabled(proyecto.show.modoShow)
                            .frame(height: 260)
                    }
                }
                Divider()
                Group {
                    if let c = proyecto.elegida, viendoShaders || viendoEfectos, !proyecto.show.modoShow {
                        GaleriaDeShaders(efecto: viendoEfectos,
                                         elegido: viendoEfectos ? c.efectos.first { $0.id == proyecto.efectoEnGaleria }?.ruta : Self.rutaDeShader(c.contenido),
                                         alElegir: { elegir($0, en: c.id) },
                                         alCerrar: { viendoShaders = false; viendoEfectos = false; proyecto.efectoEnGaleria = nil })
                    } else if proyecto.show.modoShow {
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
            .alert("This video may stutter", isPresented: $avisandoVideo, presenting: proyecto.videoConAvisos) { v in
                if v.convertible {
                    Button("Convert") { proyecto.convertir(v.nombre) }
                }
                Button(v.convertible ? "Use As Is" : "OK", role: .cancel) {}
            } message: { v in
                let lineas = v.avisos.map(\.texto)
                Text((lineas + (v.convertible ? ["Converting it to HEVC at the projector's resolution makes it light."] : []))
                    .joined(separator: "\n\n"))
            }
            .sheet(isPresented: $exportando) {
                Exportador(url: Proyecto.carpeta) { exportando = false }
            }
            .sheet(isPresented: $enderezando) { HojaDeLaPared() }
            .sheet(isPresented: $mapeandoConIA) { HojaDeMapeoConIA() }
            .sheet(isPresented: $creandoConClaude) { HojaDeShaderConClaude() }
            .fullScreenCover(item: $pintando) { p in
                PantallaDePintura(nombre: p.id, superficie: p.superficie) {
                    Miniaturas.compartido.olvidar(Pinturas.compartido.url(p.id))
                    pintando = nil
                }
            }
            .sheet(isPresented: $antesDelShow) {
                GuiaDelOperador { entrar in
                    antesDelShow = false
                    guard entrar else { return }
                    proyecto.seleccion = nil
                    proyecto.cambiarShow { $0.modoShow = true }
                }
            }
            .alert("The show needs a cue", isPresented: $sinCues) {
                Button("Save Current Look as a Cue") {
                    proyecto.guardarCue()
                    antesDelShow = true
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("A cue saves what each surface shows and how it looks. During the show, GO moves from one cue to the next.")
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
                        avisar("Couldn't Open the Show", error)
                    }
                } else {
                    // Archivos incluye el SSD o la memoria conectada al iPad. Una carpeta o un .fs con sus archivos es un shader.
                    switch resultado {
                    case .success(let urls): proyecto.importarDeArchivos(urls)
                    case .failure(let error): avisar("Couldn't Import", error)
                    }
                }
            }
            .confirmationDialog("Open this show?", isPresented: $confirmandoShow, titleVisibility: .visible,
                                presenting: showPorAbrir) { url in
                Button("Open \(url.deletingPathExtension().lastPathComponent)") {
                    Task {
                        do {
                            try await proyecto.abrirShow(url)
                        } catch {
                            avisar("Couldn't Open the Show", error)
                        }
                    }
                }
            } message: { _ in
                Text("The current show isn't deleted: it stays in Files > On My iPad > Mapiko > Anteriores.")
            }
            .onOpenURL { url in
                guard url.pathExtension == "mapiko" else { return }
                showPorAbrir = url
                confirmandoShow = true
            }
            .alert("Surface Name", isPresented: $renombrando) {
                TextField("Name", text: $nombreNuevo)
                Button("Cancel", role: .cancel) {}
                Button("Done") { renombrar() }
            }
            .alert("New Group", isPresented: $creandoGrupo) {
                TextField("Group name", text: $nombreNuevo)
                Button("Cancel", role: .cancel) {}
                Button("Done") {
                    let nombre = nombreNuevo.trimmingCharacters(in: .whitespaces)
                    if let id = proyecto.seleccion?.id, !nombre.isEmpty { agrupar(id, en: String(nombre.prefix(40))) }
                }
            }
    }

    private func conCambios(_ v: some View) -> some View {
        v
            .onChange(of: proyecto.salida) { proyecto.guardar() }
            // El efecto que cambia la galería es de una superficie: con otra, se agrega uno nuevo.
            .onChange(of: proyecto.seleccion?.id) { proyecto.efectoEnGaleria = nil }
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
                queFallo = "Something Went Wrong"
                error = f
                hayError = true
            }
            .onAppear {
                // Para las capturas de la nube (simulador): abrir en horizontal y con una superficie ya elegida.
                guard UserDefaults.standard.bool(forKey: "captura") else { return }
                if let c = proyecto.mapeo.capas.last { proyecto.seleccion = Toque(c.id) }
                if let v = UserDefaults.standard.string(forKey: "vinculos") { proyecto.ejemploDeVinculos(unida: v == "unida") }
                switch UserDefaults.standard.string(forKey: "escena") {
                case "plano", "pared":
                    proyecto.ejemploSinDeformar()
                    enderezando = UserDefaults.standard.string(forKey: "escena") == "pared"
                case "pintura":
                    proyecto.seleccion = nil
                    pintar()
                    if let n = pintando?.id { Pinturas.compartido.poner(.ejemplo, en: n, guardar: true) }
                case "lienzo":
                    proyecto.seleccion = nil
                    pintar()
                default: break
                }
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
                LogoDeMapiko()
                if proyecto.show.modoShow {
                    Text("Live")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Marca.lima, in: Capsule())
                        .foregroundStyle(Marca.fondo)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .sharedBackgroundVisibility(.hidden)
        ToolbarItem(placement: .principal) {
            Button { viendoEstado = true } label: { EstadoDelProyector() }
                .buttonStyle(.plain)
                .popover(isPresented: $viendoEstado) {
                    PanelDeEstado()
                        .frame(width: 400, height: 620)
                }
                .help("Output, projector, meter, iPad and log")
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if !proyecto.show.modoShow {
                Button { proyecto.deshacer() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                    .disabled(!proyecto.puedeDeshacer)
                    .keyboardShortcut("z", modifiers: .command)
                Button { proyecto.rehacer() } label: { Label("Redo", systemImage: "arrow.uturn.forward") }
                    .disabled(!proyecto.puedeRehacer)
                    .keyboardShortcut("z", modifiers: [.command, .shift])
            }
            Toggle(isOn: Binding(get: { Vigilante.compartido.modoFrio }, set: { Vigilante.compartido.modoFrio = $0 })) {
                Label("Cool Mode", systemImage: "thermometer.snowflake")
            }
            .toggleStyle(.button)
            .tint(Marca.cian)
            .help("Cool Mode for long shows: everything at 30 fps, less GPU for shaders, and in Show Mode the iPad screen dims after a minute without touching it, so the iPad stays cooler")
            Toggle(isOn: $proyecto.vistaPrevia) {
                Label("Preview", systemImage: proyecto.vistaPrevia ? "eye" : "eye.slash")
            }
            .toggleStyle(.button)
            .help("Show the content on the iPad. Turn it off during a show to keep the iPad cooler: the controls keep working and the projector keeps running")
            Toggle(isOn: $proyecto.aprendiendoMIDI) {
                Label("MIDI Learn", systemImage: "pianokeys")
            }
            .toggleStyle(.button)
            .tint(Marca.cian)
            .help("MIDI Learn: tap a Mapiko control, then move one on your controller")
            if !proyecto.show.modoShow {
                Button { pintar() } label: {
                    Label("Paint", systemImage: "paintbrush.pointed.fill")
                        .labelStyle(.titleAndIcon)
                }
                .tint(Marca.lima)
                .help("Live Paint: a blank canvas you paint on while it's projected. It's one more surface, so you can move and resize it")
                menuDelProyecto
                Button {
                    if proyecto.show.cues.isEmpty { sinCues = true } else { antesDelShow = true }
                } label: {
                    Label("Show", systemImage: "play.fill")
                        .labelStyle(.titleAndIcon)
                        .foregroundStyle(Marca.fondo)
                }
                .buttonStyle(.borderedProminent)
                .help("Enter show mode: GO, cues and opacities, with geometry locked")
            }
        }
    }

    /// Versiones del mapeo y el paquete de show (la carpeta del proyecto completa, en un solo archivo .mapiko).
    private var menuDelProyecto: some View {
        Menu {
            Section("Mapping versions (one saved at each launch)") {
                Button("Save Version Now", systemImage: "clock.badge.checkmark") { proyecto.guardarVersion() }
                Menu("Revert to Version", systemImage: "clock.arrow.circlepath") {
                    ForEach(proyecto.versiones, id: \.self) { v in
                        Button(proyecto.fecha(de: v)) { proyecto.volverA(v) }
                    }
                }
                .disabled(proyecto.versiones.isEmpty)
            }
            Section("The show as one .mapiko file (mapping, media and photo)") {
                Button("Save a Copy of the Show…", systemImage: "square.and.arrow.up") {
                    proyecto.guardarTodo()
                    exportando = true
                }
                Button("Open a Show…", systemImage: "folder") {
                    abriendoShow = true
                    importando = true
                }
            }
        } label: {
            Label("Project", systemImage: "folder")
        }
        .help("Versions, save a copy and open a show")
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
                        Text("Importing from Photos… a video in iCloud takes a while to download").font(.subheadline)
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .background(Marca.fila, in: .rect(cornerRadius: 10))
                }
                if let n = proyecto.copiando {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Copying \(n)…").font(.subheadline).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .background(Marca.fila, in: .rect(cornerRadius: 10))
                }
                if let d = proyecto.descomprimiendo {
                    ProgressView(value: d.avance) {
                        Text("Opening \(d.nombre).zip…").font(.subheadline).lineLimit(1)
                    } currentValueLabel: {
                        Text("\(Int((d.avance * 100).rounded())) %").monospacedDigit()
                    }
                    .padding(12)
                    .background(Marca.fila, in: .rect(cornerRadius: 10))
                }
                if let c = proyecto.conversion {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: c.avance) {
                            Text("Converting \(c.nombre)").font(.subheadline).lineLimit(1)
                        } currentValueLabel: {
                            Text("\(Int((c.avance * 100).rounded())) %").monospacedDigit()
                        }
                    }
                    .padding(12)
                    .background(Marca.fila, in: .rect(cornerRadius: 10))
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, proyecto.aprendiendoMIDI || proyecto.conversion != nil || proyecto.descomprimiendo != nil || proyecto.copiando != nil || trayendoDeFotos ? 8 : 0)
            switch pestana {
            case .superficies: pestanaSuperficies
            case .contenido: pestanaContenido
            case .show: pestanaShow
            }
        }
    }

    private var textoDeAprender: String {
        if let a = proyecto.porAprender {
            return "Now move or press the MIDI control for: \(nombreDeAccion(a))."
        }
        return "Tap a Mapiko control (an opacity, a cue, a shader control…), then move one on your controller."
    }

    // MARK: Superficies

    private var pestanaSuperficies: some View {
        List {
            Section {
                agregar
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            } header: {
                Text("Add")
            }
            Section {
                if proyecto.mapeo.capas.isEmpty {
                    Text("No surfaces yet. Add one above.")
                        .foregroundStyle(Marca.tenue)
                }
                // La de más arriba primero, como se ven en la pared.
                ForEach(proyecto.mapeo.capas.reversed()) { c in
                    fila(c)
                }
                // Dejar presionada una fila y arrastrarla la cambia de lugar. La lista va de arriba hacia abajo,
                // al revés del orden de dibujo.
                .onMove { desde, hacia in
                    var ids = proyecto.mapeo.capas.reversed().map(\.id)
                    ids.move(fromOffsets: desde, toOffset: hacia)
                    proyecto.cambiar { $0.ordenar(ids.reversed()) }
                }
            } header: {
                Text("On the Wall (\(proyecto.mapeo.capas.count))")
            } footer: {
                Text("Tap one to select it. Touch and hold one, then drag it up or down to change what's in front. The eye hides it and the lock keeps it from being moved by accident.")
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
            botonDeForma("Quad", "square", .cuadro)
            botonDeForma("Triangle", "triangle", .triangulo)
            botonDeForma("Circle", "circle", .circulo)
            botonDeForma("Line", "line.diagonal", .linea)
            botonDeForma("Mask", "scissors", .mascara)
            Button { mapeandoConIA = true } label: {
                VStack(spacing: 6) {
                    Image(systemName: "wand.and.stars").font(.title3)
                    Text("AI Map").font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                }
                .foregroundStyle(Marca.fondo)
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(Marca.lima, in: .rect(cornerRadius: 10))
                .contentShape(.rect(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("AI Map: find the pieces with the camera and map them")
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
        .accessibilityLabel("Add \(nombre.lowercased())")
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
            .accessibilityLabel(c.oculta ? "Show \(c.nombre)" : "Hide \(c.nombre)")
            Button {
                proyecto.cambiar { m in
                    if let i = m.indice(c.id) { m.capas[i].bloqueada.toggle() }
                }
            } label: {
                Image(systemName: c.bloqueada ? "lock.fill" : "lock.open")
                    .foregroundStyle(c.bloqueada ? Marca.lima : Marca.tenue)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(c.bloqueada ? "Unlock \(c.nombre)" : "Lock \(c.nombre)")
        }
        .buttonStyle(.borderless)
        .listRowBackground(elegida ? Marca.elegido : nil)
        .swipeActions {
            Button("Delete", systemImage: "trash", role: .destructive) {
                proyecto.cambiar { m in m.borrar(c.id) }
            }
            Button("Duplicate", systemImage: "plus.square.on.square") { duplicar(c.id) }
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
        Section("Shape of \(c.nombre)") {
            if c.superficie.forma == .mascara {
                ajustesDeMascara(c)
            }
            if c.superficie.forma == .linea {
                Stepper {
                    LabeledContent("Thickness", value: "\(Int((c.superficie.grosor ?? 0).rounded())) px")
                } onIncrement: {
                    cambiarGrosor(c.id, 1)
                } onDecrement: {
                    cambiarGrosor(c.id, -1)
                }
            }
            if [.cuadro, .circulo].contains(c.superficie.forma) {
                Menu {
                    ForEach(tamanosDeMalla, id: \.self) { n in
                        Button(n == 0 ? "No Mesh" : "\(n)×\(n)") {
                            proyecto.cambiar { m in m.cambiarMalla(c.id, a: n) }
                        }
                    }
                } label: {
                    Opcion("Warp Mesh", value: Self.nombreDeMalla(c.superficie.malla))
                }
            }
            if c.superficie.forma != .triangulo {
                // De borde duro (0) a muy difuminado. La perilla va al cuadrado: lo fino queda en la primera mitad.
                VStack(alignment: .leading, spacing: 2) {
                    LabeledContent("Edge Softness") {
                        Text(c.difuminado == 0 ? "Hard" : "\(Int((Self.perillaDeBorde(c.difuminado) * 100).rounded())) %")
                            .monospacedDigit()
                    }
                    Deslizador(value: Binding(get: { Self.perillaDeBorde(c.difuminado) }, set: { x in
                        let d = x < 0.02 ? 0 : x * x * Self.bordeMaximo
                        proyecto.cambiarElegidas(clave: "difuminado", conContenido: false) { $0.difuminado = d }
                    }), in: 0...1)
                }
            }
            if c.superficie.sePuedeRedondear {
                deslizador("Round Corners", Binding(
                    get: { c.superficie.redondeo ?? 0 },
                    set: { v in
                        proyecto.cambiarElegidas(clave: "redondeo", conContenido: false) {
                            $0.superficie.redondeo = v > 0.005 ? v : nil
                        }
                    }))
            } else if c.superficie.forma == .cuadro, c.superficie.malla != nil {
                Text("Remove the warp mesh to round its corners.")
                    .foregroundStyle(Marca.tenue)
            }
            if c.superficie.forma == .triangulo {
                Text("Drag its three corners on the canvas, or fine-tune them with the arrows below.")
                    .foregroundStyle(Marca.tenue)
            }
            // Toda la pantalla de un toque: un cuadro queda con sus esquinas en las de la salida; lo demás se estira.
            if c.superficie.forma != .linea {
                Button {
                    proyecto.cambiar { m in m.aPantalla(c.id) }
                } label: {
                    Label("Scale to Screen", systemImage: "arrow.up.left.and.arrow.down.right")
                }
                .disabled(c.bloqueada)
            }
            // La figura que le puso AI Map: si sobra, se quita y queda el cuadro completo.
            if c.superficie.figura != nil {
                Button {
                    proyecto.cambiar { m in
                        if let i = m.indice(c.id) { m.capas[i].superficie.figura = nil }
                    }
                } label: {
                    Label("Remove the AI Cutout (Show the Whole Quad)", systemImage: "scissors")
                }
            }
            // Con la misma forma: una figura pasa a máscara (guarda su contenido para cuando regrese) y una
            // máscara a figura (de tres puntos, triángulo; de más, cuadro).
            Button {
                proyecto.cambiar { m in m.convertir(c.id) }
                proyecto.seleccion = Toque(c.id)
            } label: {
                Label(c.superficie.forma == .mascara ? "Turn into a Surface" : "Turn into a Mask",
                      systemImage: c.superficie.forma == .mascara ? "square.on.square" : "scissors")
            }
        }
    }

    /// Nombre, grupo, orden, duplicar y borrar, con palabras y no solo íconos.
    private func organizar(_ c: CapaDeMapeo) -> some View {
        Section("Arrange") {
            Button {
                nombreNuevo = c.nombre
                renombrando = true
            } label: {
                Opcion("Name", value: c.nombre)
            }
            Menu {
                Button("No Group") { agrupar(c.id, en: nil) }
                ForEach(proyecto.mapeo.grupos, id: \.self) { g in
                    Button(g) { agrupar(c.id, en: g) }
                }
                Button("New Group…") {
                    nombreNuevo = ""
                    creandoGrupo = true
                }
            } label: {
                Opcion("Group", value: c.grupo ?? "none")
            }
            if let g = c.grupo, c.vinculo == nil, c.superficie.forma != .mascara {
                // One Picture: lo que muestra el grupo se ve como una sola imagen sobre todas sus superficies.
                Toggle(isOn: Binding(get: { c.unida }, set: { si in
                    proyecto.cambiar { m in
                        for i in m.capas.indices where m.capas[i].grupo == g && m.capas[i].vinculo == nil && m.capas[i].superficie.forma != .mascara {
                            m.capas[i].unida = si
                        }
                    }
                })) {
                    Label("One Picture Across the Group", systemImage: "rectangle.split.3x3")
                }
            }
            HStack(spacing: 8) {
                accion("Raise", "arrow.up") { proyecto.cambiar { m in m.mover(c.id, 1) } }
                accion("Lower", "arrow.down") { proyecto.cambiar { m in m.mover(c.id, -1) } }
                accion("Duplicate", "plus.square.on.square") { duplicar(c.id) }
                accion("Delete", "trash", rol: .destructive) { proyecto.cambiar { m in m.borrar(c.id) } }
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
            Button("Inside") { invertir(c.id, false) }
            Button("Outside") { invertir(c.id, true) }
        } label: {
            Opcion("Covers", value: c.invertida ? "outside" : "inside")
        }
        if case .esquina(let k) = proyecto.seleccion?.punto, c.superficie.pts.indices.contains(k) {
            let pico = !proyecto.mapeo.esCurva(c.id, .esquina(k))
            HStack(spacing: 8) {
                accion("Add Point", "plus.circle") {
                    var nuevo: Int?
                    proyecto.cambiar { m in nuevo = m.agregarPunto(c.id, despuesDe: k) }
                    if let nuevo { proyecto.seleccion = Toque(c.id, .esquina(nuevo)) }
                }
                accion(pico ? "Make Curve" : "Make Corner", pico ? "point.topleft.down.to.point.bottomright.curvepath" : "square") {
                    proyecto.cambiar { m in m.alternarCurva(c.id, .esquina(k)) }
                }
                accion("Remove", "minus.circle", rol: .destructive) {
                    proyecto.cambiar { m in m.quitarPunto(c.id, k) }
                    proyecto.seleccion = Toque(c.id)
                }
                .disabled(c.superficie.pts.count <= 3)
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
        } else {
            Text("Tap a + between two points on the canvas to add one. Tap a point to remove it, make it a corner or move its handles.")
                .foregroundStyle(Marca.tenue)
        }
    }

    // MARK: Contenido

    @ViewBuilder
    private var pestanaContenido: some View {
        if let c = proyecto.elegida, c.superficie.forma != .mascara {
            List {
                contenido(c)
                ControlesDeVideo(capa: c)
                if c.contenido.seAcomoda {
                    acomodo(c)
                }
                color(c)
                if case .shader(let ruta) = c.contenido {
                    ControlesDeShader(capa: c, efecto: false, ruta: ruta)
                }
                if Self.llevaEfecto(c.contenido) {
                    ForEach(Array(c.efectos.enumerated()), id: \.element.id) { i, e in
                        ControlesDeShader(capa: c, efecto: true, ruta: e.ruta, cual: e, lugar: (i, c.efectos.count)) {
                            proyecto.efectoEnGaleria = e.id
                            viendoShaders = false
                            viendoEfectos = true
                        }
                    }
                }
                if Self.esArchivo(c.contenido) {
                    recorte
                }
            }
            .listaDeMapiko()
        } else if proyecto.elegida != nil {
            ContentUnavailableView("A mask has no content", systemImage: "scissors",
                                   description: Text("It blacks out whatever is below it in the list. Adjust its shape in Surfaces, or turn it into a surface there to give it content."))
                .frame(maxHeight: .infinity)
        } else {
            ContentUnavailableView("Select a Surface", systemImage: "hand.tap",
                                   description: Text("Tap it on the canvas or in the Surfaces tab to choose what it shows."))
                .frame(maxHeight: .infinity)
        }
    }

    private func contenido(_ c: CapaDeMapeo) -> some View {
        Section(proyecto.idsElegidos.count > 1 ? "Content of \(proyecto.idsElegidos.count) surfaces" : "Content of \(c.nombre)") {
            Menu {
                Button(Contenido.nada.nombre) { asignar(.nada, a: c.id) }
                Button(Contenido.alineacion.nombre) { asignar(.alineacion, a: c.id) }
                Button(Contenido.blanco.nombre) { asignar(.blanco, a: c.id) }
                Menu("Generators") {
                    ForEach(Generador.allCases, id: \.self) { g in
                        Button(g.nombre) { asignar(.generador(g), a: c.id) }
                    }
                }
                Button("Gallery…", systemImage: "square.grid.2x2") { viendoShaders = true }
                if !proyecto.medios.isEmpty {
                    Section("Imported") {
                        ForEach(proyecto.medios, id: \.self) { m in
                            Button(m.nombre) { asignar(m, a: c.id) }
                        }
                    }
                }
            } label: {
                Opcion("Content", value: c.contenido.nombre)
            }
            Button { viendoShaders = true } label: {
                Opcion("Gallery", value: "videos, images and shaders")
            }
            ControlesDeVinculo(capa: c)
            Button { pintar() } label: {
                Label(Self.esPintura(c.contenido) ? "Paint on It" : "Live Paint", systemImage: "paintbrush.pointed.fill")
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .tint(Marca.lima)
            .foregroundStyle(Marca.fondo)
            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            Button { creandoConClaude = true } label: {
                Label("Create a Shader with Claude", systemImage: "sparkles")
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.bordered)
            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            HStack(spacing: 8) {
                Button {
                    abriendoShow = false
                    importando = true
                } label: {
                    Label("From Files", systemImage: "folder").frame(maxWidth: .infinity, minHeight: 36)
                }
                PhotosPicker(selection: $deFotos, matching: .any(of: [.images, .videos])) {
                    Label("From Photos", systemImage: "photo.on.rectangle").frame(maxWidth: .infinity, minHeight: 36)
                }
            }
            .buttonStyle(.bordered)
            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            Aprendible(.opacidad(c.id), "Opacity") {
                deslizador("Opacity", $proyecto.opacidadElegida)
            }
            if !c.mezcla.esMascara {
                Menu {
                    ForEach(Mezcla.allCases.filter { !$0.esMascara }, id: \.self) { mz in
                        Button(mz.nombre) {
                            proyecto.cambiarElegidas { $0.mezcla = mz }
                        }
                    }
                } label: {
                    Opcion("Blend", value: c.mezcla.nombre)
                }
            }
            // Cualquier contenido como máscara de lo que tiene abajo en la lista: lo negro tapa, lo blanco deja pasar.
            Menu {
                Button("Off") { proyecto.cambiarElegidas { if $0.mezcla.esMascara { $0.mezcla = .normal } } }
                Button(Mezcla.mascara.nombre) { proyecto.cambiarElegidas { $0.mezcla = .mascara } }
                Button(Mezcla.mascaraDeColor.nombre) { proyecto.cambiarElegidas { $0.mezcla = .mascaraDeColor } }
            } label: {
                Opcion("Use as Mask", value: c.mezcla.esMascara ? c.mezcla.nombre : "Off")
            }
            if c.mezcla.esMascara {
                Toggle("Invert Mask", isOn: Binding(get: { c.invertida },
                                                    set: { v in proyecto.cambiarElegidas { $0.invertida = v } }))
                Text(c.invertida
                     ? "White hides what's below it in the list, black lets it through."
                     : c.mezcla == .mascara
                     ? "Black hides what's below it in the list, white lets it through. Outside this surface nothing changes."
                     : "Each color lets that color through: red shows only the red of what's below. Black hides it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if Self.llevaEfecto(c.contenido) {
                Button {
                    proyecto.efectoEnGaleria = nil
                    viendoShaders = false
                    viendoEfectos = true
                } label: {
                    Opcion(c.efectos.isEmpty ? "Add Effect" : "Add Another Effect",
                           value: c.efectos.isEmpty ? "none" : c.efectos.map { nombreDeShader($0.ruta) }.joined(separator: " + "))
                }
                Button("Random Effects", systemImage: "dice") { efectosAlAzar() }
                    .foregroundStyle(Marca.lima)
                if !c.efectos.isEmpty {
                    Button("Remove All Effects", systemImage: "xmark.circle", role: .destructive) {
                        proyecto.cambiarElegidas { $0.quitarEfectos() }
                    }
                }
            }
            // Un shader pesado (los 3D) calienta el iPad: se dibuja más chico y a menos cuadros, y MetalFX lo agranda.
            if Self.esShader(c.contenido) || !c.efectos.isEmpty {
                Menu {
                    Button("Off") { proyecto.cambiarElegidas { $0.ahorro = nil } }
                    ForEach(Ahorro.allCases, id: \.self) { a in
                        Button("\(a.nombre) (\(a.detalle))") { proyecto.cambiarElegidas { $0.ahorro = a } }
                    }
                } label: {
                    Opcion("Heat Saver", value: c.ahorro.map { "\($0.nombre) · \($0.detalle)" } ?? "Off")
                }
                Text("Draws this surface's shader and effects smaller and less often, then scales them up: Max is about 1/64 of the work. Best for heavy 3D shaders. Cool Mode (the snowflake at the top) slows down everything at once.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private static func esShader(_ c: Contenido) -> Bool {
        if case .shader = c { return true }
        return false
    }

    /// Una base de un toque: de uno a tres efectos al azar, en lugar de los que había, cada uno con sus sliders
    /// movidos al azar y un sonido (kick, snare, hats, bass, melody o el nivel) por uno de los presets. Otro
    /// toque, otra combinación.
    private func efectosAlAzar() {
        let opciones = (Proyecto.incluidos + proyecto.biblioteca).filter(\.efecto)
        guard !opciones.isEmpty else { return }
        proyecto.cambiarElegidas { $0.quitarEfectos() }
        let preset = [PresetDeFabrica.mezcla, .suaveAlAzar, .golpes].randomElement() ?? .mezcla
        var puestos: [String] = []
        for s in opciones.shuffled().prefix(Int.random(in: 1...3)) {
            proyecto.efectoEnGaleria = nil
            ponerIncluido(s)
            guard let k = proyecto.efectoEnGaleria, let e = proyecto.elegida?.efectos.first(where: { $0.id == k }),
                  case .success(let isf)? = Motor.compartido?.isf.encabezado(e.ruta, revision: proyecto.revision) else { continue }
            let semilla = UInt64.random(in: 0...UInt64.max)
            let valores = valoresAlAzar(isf.entradas, semilla: semilla)
            proyecto.cambiarElegidas { c in
                for (n, v) in valores { c.parametrosDelEfecto[e.clave(n)] = v }
            }
            let ajustes = Dictionary(preset.ajustes(entradas: isf.entradas, valores: valores, semilla: semilla).map { (e.clave($0.key), $0.value) }) { a, _ in a }
            let etiquetas = Dictionary(isf.entradas.map { (e.clave($0.nombre), $0.etiqueta ?? $0.nombre) }) { a, _ in a }
            for id in proyecto.idsElegidos {
                proyecto.aplicar(ajustes, capa: id, efecto: true, etiquetas: etiquetas)
            }
            puestos.append(s.nombre)
        }
        proyecto.efectoEnGaleria = nil
        Bitacora.compartido.anotar("Random Effects: \(puestos.joined(separator: " + ")) with \(preset.nombre).")
    }

    /// El color de todo lo que muestra la superficie: teñido, con el tono girado, y moviéndose con la música.
    /// Lo que se cambia aquí va a todas las superficies elegidas.
    private func color(_ c: CapaDeMapeo) -> some View {
        Section {
            Aprendible(.ajusteDeCapa(capa: c.id, .tenido), "\(c.nombre) Tint") {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Colorize")
                    Spacer()
                    ColorPicker("Tint", selection: Binding(get: {
                        Color(red: c.colorDeTinte.first ?? 1, green: c.colorDeTinte.count > 1 ? c.colorDeTinte[1] : 0,
                              blue: c.colorDeTinte.count > 2 ? c.colorDeTinte[2] : 0)
                    }, set: { nuevo in
                        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                        UIColor(nuevo).getRed(&r, green: &g, blue: &b, alpha: &a)
                        proyecto.cambiarElegidas(clave: "tinte \(c.id)") { $0.colorDeTinte = [r, g, b].map { min(max(Double($0), 0), 1) } }
                    }), supportsOpacity: false)
                    .labelsHidden()
                    Text("\(Int((c.tenido * 100).rounded())) %").monospacedDigit().foregroundStyle(.secondary)
                }
                Deslizador(value: Binding(get: { c.tenido }, set: { v in
                    proyecto.cambiarElegidas(clave: "tenido \(c.id)") { $0.tenido = v }
                }), in: 0...1)
            }
            }
            Aprendible(.ajusteDeCapa(capa: c.id, .matiz), "\(c.nombre) Hue") {
            VStack(alignment: .leading, spacing: 2) {
                LabeledContent("Hue Shift") {
                    Text("\(Int((c.matiz * 360).rounded()))°").monospacedDigit()
                }
                Deslizador(value: Binding(get: { c.matiz }, set: { v in
                    proyecto.cambiarElegidas(clave: "matiz \(c.id)") { $0.matiz = v }
                }), in: 0...1)
            }
            }
            Picker("Changes With", selection: Binding(get: { c.colorConAudio ?? .ninguna }, set: { s in
                proyecto.cambiarElegidas { $0.colorConAudio = s == .ninguna ? nil : s }
            })) {
                Text("Nothing").tag(Senal.ninguna)
                ForEach(Senal.allCases.filter { $0 != .ninguna }, id: \.self) { s in Text(s.titulo).tag(s) }
            }
            if c.colorConAudio != nil {
                VStack(alignment: .leading, spacing: 2) {
                    LabeledContent("How Far It Turns") {
                        Text("\(Int((c.giroConAudio * 360).rounded()))°").monospacedDigit()
                    }
                    Deslizador(value: Binding(get: { c.giroConAudio }, set: { v in
                        proyecto.cambiarElegidas(clave: "giro \(c.id)") { $0.giroConAudio = v }
                    }), in: 0...1)
                }
            }
        } header: {
            Text("Color")
        } footer: {
            Text("Colorize tints whatever the surface shows, so black-and-white effects change color too. Hue Shift turns the colors; with a sound picked, they turn with it up to How Far It Turns.")
        }
    }

    /// Cómo entra el contenido en la figura: llenarla sin deformarse, verse entero o estirarse, y además acercarlo,
    /// correrlo y girarlo. Va a todas las superficies elegidas. Una One Picture solo se acomoda con Don't Distort.
    private func acomodo(_ c: CapaDeMapeo) -> some View {
        let a = c.acomodo ?? Acomodo()
        func poner(_ clave: String, _ cambio: @escaping (inout Acomodo) -> Void) {
            let ids = Set(proyecto.idsElegidos.flatMap(proyecto.mapeo.acomodadasCon))
            proyecto.cambiarElegidas(clave: clave.isEmpty ? nil : "\(clave) \(c.id)", en: ids) { capa in
                var n = capa.acomodo ?? Acomodo()
                cambio(&n)
                capa.acomodo = n == Acomodo() ? nil : n
            }
        }
        func fila(_ nombre: String, _ texto: String, _ valor: Double, _ rango: ClosedRange<Double>,
                  _ clave: String, _ cambio: @escaping (inout Acomodo, Double) -> Void) -> some View {
            VStack(alignment: .leading, spacing: 2) {
                LabeledContent(nombre) { Text(texto).monospacedDigit() }
                Deslizador(value: Binding(get: { valor }, set: { v in poner(clave) { cambio(&$0, v) } }), in: rango)
            }
        }
        return Section {
            Toggle(isOn: Binding(get: { c.plana }, set: { si in proyecto.cambiar { $0.aplanar(proyecto.idsElegidos, si) } })) {
                VStack(alignment: .leading, spacing: 2) {
                    Label("Don't Distort", systemImage: "squareshape.split.3x3").font(.headline)
                    Text("Squares stay square, even if the corners aren't exact.")
                        .font(.subheadline)
                        .foregroundStyle(Marca.tenue)
                }
            }
            .tint(Marca.lima)
            if c.plana {
                Button("Straighten the Wall…", systemImage: "perspective") { enderezando = true }
            } else if c.zonaUnida == nil {
                Picker("Fit", selection: Binding(get: { a.ajuste }, set: { aj in poner("") { $0.ajuste = aj } })) {
                    Text("Fill").tag(Ajuste.llenar)
                    Text("Fit").tag(Ajuste.caber)
                    Text("Stretch").tag(Ajuste.estirar)
                }
                .pickerStyle(.segmented)
            }
            if c.plana || c.zonaUnida == nil {
            // El zoom va de ¼ a 4 en escala logarítmica: el centro del deslizador es 1.
            Aprendible(.ajusteDeCapa(capa: c.id, .zoom), "\(c.nombre) Zoom") {
                fila("Zoom", String(format: "%.2f×", a.zoom), log2(a.zoom), -2...2, "zoom") { $0.zoom = pow(2, ($1 * 20).rounded() / 20) }
            }
            fila("Move Sideways", "\(Int((a.x * 100).rounded())) %", a.x, -1...1, "acomodo x") { $0.x = $1 }
            fila("Move Up/Down", "\(Int((a.y * 100).rounded())) %", a.y, -1...1, "acomodo y") { $0.y = $1 }
            fila("Rotate", "\(Int(a.giro.rounded()))°", a.giro, -180...180, "acomodo giro") { n, v in
                // Cerca de un múltiplo de 45° se queda en él.
                let r = (v / 45).rounded() * 45
                n.giro = abs(v - r) < 4 ? r : v
            }
            HStack {
                Button("Center") { poner("") { $0.x = 0; $0.y = 0 } }
                    .disabled(a.x == 0 && a.y == 0)
                Spacer()
                Button("Reset") { poner("") { $0 = Acomodo(ajuste: $0.ajuste == .plano ? .plano : .estirar) } }
                    .disabled(a == Acomodo(ajuste: c.plana ? .plano : .estirar))
            }
            .buttonStyle(.borderless)
            }
        } header: {
            Text("Fit in Shape")
        } footer: {
            Text(c.plana ? "The picture lies flat on the wall and the surface is only a window. If the projector isn't facing the wall straight on, use Straighten the Wall once. Move Content, under the canvas, lets you drag and pinch it."
                 : "Fill covers the shape without distorting the content; Fit shows all of it; Stretch makes it match the shape exactly, corner by corner.")
        }
    }

    /// Qué parte de la imagen o del video va en la superficie, para repartir un video entre varias.
    private var recorte: some View {
        Section("Input Crop") {
            deslizador("Left", $proyecto.recorteElegido.x)
            deslizador("Top", $proyecto.recorteElegido.y)
            deslizador("Width", $proyecto.recorteElegido.ancho)
            deslizador("Height", $proyecto.recorteElegido.alto)
            Button("Use Full Image") { proyecto.recorteElegido = .completo }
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
        let donde = proyecto.paraDonde
        trayendoDeFotos = true
        Task {
            do {
                guard let a = try await item.loadTransferable(type: ArchivoDeFotos.self) else {
                    let tipos = item.supportedContentTypes.map(\.identifier).joined(separator: ", ")
                    throw Falla("Photos didn't provide the file (\(tipos)). Save it to Files and import it from there.")
                }
                defer { try? FileManager.default.removeItem(at: a.url.deletingLastPathComponent()) }
                try await proyecto.importar(a.url, a: donde)
                Bitacora.compartido.anotar("Imported from Photos: \(a.url.lastPathComponent).")
            } catch {
                avisar("Couldn't Import", error)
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

    /// Lo que se dibuja en una textura (imagen, video o shader) se puede acomodar dentro de la figura.
    private static func esArchivo(_ c: Contenido) -> Bool {
        switch c {
        case .imagen, .video: true
        case .nada, .alineacion, .blanco, .generador, .shader, .pintura: false
        }
    }

    /// Un efecto va encima de una imagen, un video o un shader.
    private static func llevaEfecto(_ c: Contenido) -> Bool {
        switch c {
        case .imagen, .video, .shader, .pintura: true
        case .nada, .alineacion, .blanco, .generador: false
        }
    }

    private static func rutaDeShader(_ c: Contenido) -> String? {
        if case .shader(let r) = c { r } else { nil }
    }

    /// Lo que se eligió en la galería de shaders (o de efectos) para la superficie `id`.
    private func elegir(_ e: GaleriaDeShaders.Eleccion, en id: Int) {
        switch e {
        case .delProyecto(let ruta): proyecto.ponerShader(ruta)
        case .incluido(let s): ponerIncluido(s)
        case .medio(let m): asignar(m, a: id)
        case .ninguno:
            if let k = proyecto.efectoEnGaleria {
                proyecto.cambiarElegidas { $0.quitarEfecto(k) }
                proyecto.efectoEnGaleria = nil
            }
        }
    }

    private func ponerIncluido(_ s: ShaderIncluido) {
        do {
            try proyecto.ponerIncluido(s)
        } catch {
            avisar("Couldn't Apply the Shader", error)
        }
    }

    /// Lo más difuminado: 40 % del alto del lienzo en una máscara, 40 % hacia adentro en un cuadro o un círculo.
    private static let bordeMaximo = 0.4

    private static func perillaDeBorde(_ d: Double) -> Double {
        min(max((d / bordeMaximo).squareRoot(), 0), 1)
    }

    private static func nombreDeMalla(_ m: Malla?) -> String {
        guard let m else { return "no mesh" }
        return "\(m.nx)×\(m.ny)"
    }

    private static func esPintura(_ c: Contenido) -> Bool {
        if case .pintura = c { true } else { false }
    }

    /// Live Paint: si la superficie elegida ya tiene una pintura, sigue con ella; si no, un lienzo nuevo con la forma de
    /// la salida, en su propia superficie. Antes tomaba la forma de la elegida, y en una flaca no había dónde pintar.
    private func pintar() {
        let pinturas = Pinturas.compartido
        let l = proyecto.mapeo.lienzo
        let aspecto = l.y > 0 ? l.x / l.y : 16.0 / 9.0
        if let c = proyecto.elegida, case .pintura(let n) = c.contenido, let p = pinturas.pintura(n) {
            // Una vacía de antes, larga o flaca: se le da el lienzo completo.
            if p.trazos.isEmpty, abs(p.aspecto - aspecto) > 0.01 {
                pinturas.poner(Pintura(aspecto: aspecto, fondo: p.fondo), en: n, guardar: true)
                proyecto.cambiar { $0.crecerLienzo(de: .pintura(n), viejo: p.aspecto, a: aspecto) }
            }
            pintando = PinturaAbierta(id: n, superficie: c.nombre)
            return
        }
        let n = pinturas.nueva(aspecto: aspecto)
        var id = 0
        proyecto.cambiar { m in id = m.nuevoLienzo(.pintura(n), nombre: n) }
        proyecto.seleccion = Toque(id)
        pintando = PinturaAbierta(id: n, superficie: n)
    }

    /// En todas las superficies elegidas.
    private func asignar(_ contenido: Contenido, a id: Int) {
        proyecto.cambiarElegidas { $0.contenido = contenido }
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
                Text("Projector · \(Int(info.pixeles.width))×\(Int(info.pixeles.height)) · \(medidor.fps) fps")
                    .monospacedDigit()
            } else {
                Text("No Projector")
            }
            if proyecto.salida == .patron {
                Text("Pattern")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Marca.tenue.opacity(0.25), in: Capsule())
            }
            TermometroDelIPad(vigilante: vigilante)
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

/// El calor del iPad en la barra: el termómetro sube con los cuatro niveles de iPadOS (normal, tibio, serio,
/// crítico) y una flecha dice si va calentándose o enfriándose.
private struct TermometroDelIPad: View {
    let vigilante: Vigilante

    var body: some View {
        let t = vigilante.termico
        HStack(spacing: 1) {
            Image(systemName: t == .nominal ? "thermometer.low" : t == .fair ? "thermometer.medium" : "thermometer.high")
            if vigilante.tendenciaTermica != 0 {
                Image(systemName: vigilante.tendenciaTermica > 0 ? "arrow.up" : "arrow.down")
                    .font(.caption2.weight(.bold))
            }
        }
        .foregroundStyle(t == .nominal ? Marca.tenue : t == .fair ? Color.yellow : t == .serious ? Color.orange : Color.red)
        .accessibilityLabel("iPad temperature: \(vigilante.textoTermico)")
    }
}

/// Lo del sistema, en un solo lugar: qué sale por el proyector, lo que dice la salida, el medidor, el iPad y la bitácora.
private struct PanelDeEstado: View {
    @Bindable private var proyecto = Proyecto.compartido
    private let estado = EstadoSalida.compartido
    private let medidor = Medidor.compartido
    @Environment(\.openWindow) private var abrirVentana

    var body: some View {
        List {
            #if targetEnvironment(macCatalyst)
            Section {
                Button("Open Projector Window", systemImage: "macwindow.on.rectangle") {
                    abrirVentana(id: VentanaDeSalida.id)
                }
            } header: {
                Text("Projector")
            } footer: {
                Text("Drag the window to the projector's screen and press Control-Command-F (or its green button) to fill it. Close it to stop the output.")
            }
            #endif
            Section {
                Picker("Output", selection: $proyecto.salida) {
                    ForEach(ModoDeSalida.allCases, id: \.self) { Text($0.nombre) }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("What the projector shows")
            } footer: {
                if estado.info == nil, !ProcessInfo.processInfo.isMacCatalystApp {
                    Text("No projector. You can map using the preview, and output resumes on its own when one is connected. If the projector shows the iPad screen, turn on screen mirroring in Settings > Display & Brightness and reopen Mapiko.")
                }
            }
            if let i = estado.info {
                Section("Projector") {
                    LabeledContent("Pixels", value: Self.tam(i.pixeles))
                    LabeledContent("Points", value: "\(Self.tam(i.puntos)) at scale \(Double(i.escala))")
                    LabeledContent("Max Hz", value: "\(i.hzMax)")
                    LabeledContent("Current Mode", value: i.modoActual)
                    LabeledContent("Preferred Mode", value: i.modoPreferido)
                    LabeledContent("Available Modes", value: i.modos.joined(separator: ", "))
                    LabeledContent("Overscan Compensation", value: i.overscan)
                }
            }
            Section("Meter") {
                LabeledContent("Frames per Second", value: "\(medidor.fps) of \(medidor.hz)")
                LabeledContent("Dropped Frames", value: "\(medidor.perdidos)")
                LabeledContent("Pauses", value: "\(medidor.pausas)")
                LabeledContent("Frame Time", value: String(format: "%.1f ms", medidor.msPorCuadro))
                LabeledContent("Counting Since", value: medidor.desde.formatted(date: .omitted, time: .shortened))
                Button("Reset Counter") { medidor.reiniciar() }
            }
            .monospacedDigit()
            Section("iPad") {
                LabeledContent("iPadOS", value: UIDevice.current.systemVersion)
                LabeledContent("Temperature", value: Vigilante.compartido.textoTermico)
                LabeledContent("GPU in Use", value: "\(Int((Vigilante.compartido.usoDeGPU * 100).rounded())) %")
                LabeledContent("Heat Control", value: Vigilante.compartido.textoDelRitmo)
                if !Vigilante.compartido.medidas.isEmpty {
                    Text(Vigilante.compartido.medidas).foregroundStyle(.orange)
                }
                if Vigilante.compartido.avisosDeMemoria > 0 {
                    LabeledContent("Low Memory Warnings", value: "\(Vigilante.compartido.avisosDeMemoria)")
                }
                LabeledContent("BC Textures (for HAP)", value: Self.bc)
                LabeledContent("MapikoCore", value: Self.nucleo)
            }
            SeccionDeBitacora()
        }
        .listaDeMapiko()
    }

    private static func tam(_ s: CGSize) -> String {
        "\(Int(s.width))×\(Int(s.height))"
    }

    private static let bc: String = {
        guard let gpu = MTLCreateSystemDefaultDevice() else { return "no GPU" }
        return gpu.supportsBCTextureCompression ? "yes" : "no"
    }()

    /// Prueba de que MapikoCore se compiló para el iPad: la misma homografía de las pruebas en Windows.
    private static let nucleo: String = {
        let q: [Punto] = [Punto(100, 120), Punto(900, 60), Punto(960, 700), Punto(80, 620)]
        guard let h = Homografia(q) else { return "failed" }
        let c = h.aplicar(0.5, 0.5)
        return "works · center at (\(Int(c.x)), \(Int(c.y)))"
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

/// Una pintura abierta en Live Paint y la superficie donde se ve.
private struct PinturaAbierta: Identifiable {
    let id: String
    let superficie: String
}
