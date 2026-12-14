// Los controles de las entradas de un shader ISF o de un Material de MadMapper (las INPUTS de su encabezado):
// deslizadores, interruptores, menús, colores y botones. Lo que se mueve se guarda en la superficie, con deshacer.
import MapikoCore
import SwiftUI
import UIKit

struct ControlesDeShader: View {
    let capa: CapaDeMapeo
    /// Los del efecto de la superficie, o los de su contenido.
    let efecto: Bool
    let ruta: String
    /// Cuál de los efectos de la pila. Sus entradas se nombran con su clave (ver `EfectoDeCapa.clave`), así todo
    /// lo de abajo guarda y asigna sin confundirse con los otros efectos.
    var cual: EfectoDeCapa? = nil
    /// Su lugar en la pila y cuántos hay, para subirlo y bajarlo.
    var lugar: (Int, Int)? = nil
    /// Abre la galería para cambiarlo por otro.
    var alCambiar: (() -> Void)? = nil
    private let proyecto = Proyecto.compartido
    @State private var guardando = false
    @State private var nombreDelPreset = ""

    private var titulo: String {
        if let lugar, lugar.1 > 1 { return "Effect \(lugar.0 + 1): " + nombreDeShader(ruta) }
        return (efecto ? "Effect: " : "Shader: ") + nombreDeShader(ruta)
    }

    private func clave(_ nombre: String) -> String { cual?.clave(nombre) ?? nombre }

    /// Las entradas con el nombre que llevan en la superficie.
    private func conClaves(_ isf: ShaderISF) -> ShaderISF {
        guard cual != nil else { return isf }
        var r = isf
        r.entradas = isf.entradas.map { e in
            var e = e
            e.nombre = clave(e.nombre)
            return e
        }
        return r
    }

    @ViewBuilder
    private var pila: some View {
        if let cual, let lugar {
            HStack(spacing: 0) {
                if let alCambiar {
                    Button("Change", systemImage: "arrow.left.arrow.right", action: alCambiar)
                        .frame(maxWidth: .infinity)
                }
                Button("Up", systemImage: "arrow.up") { mover(cual.id, -1) }
                    .disabled(lugar.0 == 0)
                    .frame(maxWidth: .infinity)
                Button("Down", systemImage: "arrow.down") { mover(cual.id, 1) }
                    .disabled(lugar.0 == lugar.1 - 1)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderless)
            .labelStyle(.titleAndIcon)
            .font(.subheadline.weight(.semibold))
        }
    }

    /// La lista va en el orden en que se aplican: el de arriba primero y cada uno encima del anterior.
    private func mover(_ id: Int, _ paso: Int) {
        proyecto.cambiar { m in
            if let i = m.indice(capa.id) { m.capas[i].moverEfecto(id, paso) }
        }
    }

    var body: some View {
        Section(titulo) {
            if let motor = Motor.compartido?.isf {
                switch motor.encabezado(ruta, revision: proyecto.revision) {
                case .failure(let f):
                    Text(f.errorDescription ?? "Couldn't read").foregroundStyle(.red)
                case .success(let original):
                    let isf = conClaves(original)
                    let fx = original.entradaDeEfecto.map(clave)
                    pila
                    if let e = motor.errores[ruta] {
                        Text("Doesn't compile. \(e)")
                            .font(.footnote.monospaced())
                            .foregroundStyle(.red)
                            .textSelection(.enabled)
                    }
                    AvisoDeShaderPesado(ruta: ruta)
                    let valores = valoresPorDefecto(isf.entradas).merging(efecto ? capa.parametrosDelEfecto : capa.parametros) { _, b in b }
                    if isf.entradas.contains(where: { $0.tipo == .float && !$0.oculta }) {
                        menuDePresets(isf, valores)
                    }
                    if isf.entradas.contains(where: { senal(de: $0, enlaces: enlaces) != nil }) {
                        MedidoresDeAudio(motor: motor)
                    }
                    ForEach(isf.entradas.filter { !$0.oculta && $0.nombre != fx }, id: \.nombre) { e in
                        control(e, valores[e.nombre] ?? [0], motor: motor)
                    }
                    if isf.usaCamara {
                        ControlesDeCamara()
                    } else if isf.entradas.contains(where: { $0.tipo == .image && $0.nombre != fx }) {
                        Text("Image inputs still come through black.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Button(efecto ? "Remove Effect" : "Reset to Defaults", role: efecto ? .destructive : nil) {
                proyecto.cambiar { m in
                    guard let i = m.indice(capa.id) else { return }
                    if efecto {
                        if let cual { m.capas[i].quitarEfecto(cual.id) } else { m.capas[i].quitarEfectos() }
                    } else {
                        m.capas[i].parametros = [:]
                        m.capas[i].enlacesDeAudio = [:]
                        m.capas[i].respuestas = [:]
                    }
                }
            }
        }
    }

    private var enlaces: [String: Senal] { efecto ? capa.enlacesDeAudioDelEfecto : capa.enlacesDeAudio }

    /// Presets de movimiento: de un toque, cada slider con su sonido, su subida y bajada, cuánto lo mueve la
    /// música y su loop. Los de fábrica y los guardados (que sirven en cualquier shader con sliders del mismo nombre).
    private func menuDePresets(_ isf: ShaderISF, _ valores: [String: [Double]]) -> some View {
        let floats = Set(isf.entradas.filter { $0.tipo == .float }.map(\.nombre))
        // Los guardados llevan el nombre de cada slider sin el id del efecto, para servir en cualquier shader.
        let sinId = Set(floats.map { EfectoDeCapa.partir($0).nombre })
        let guardados = proyecto.presets.filter { !Set($0.ajustes.keys).isDisjoint(with: sinId) }
        let etiquetas = Dictionary(isf.entradas.map { ($0.nombre, $0.etiqueta ?? $0.nombre) }) { a, _ in a }
        return Menu {
            Section("Ready-Made") {
                ForEach(PresetDeFabrica.allCases, id: \.self) { p in
                    Button {
                        proyecto.aplicar(p.ajustes(entradas: isf.entradas, valores: valores, semilla: UInt64.random(in: 0...UInt64.max)),
                                         capa: capa.id, efecto: efecto, etiquetas: etiquetas)
                    } label: {
                        Text(p.nombre)
                        Text(p.descripcion)
                    }
                }
            }
            if !guardados.isEmpty {
                Section("Saved") {
                    ForEach(guardados) { g in
                        Button(g.nombre) {
                            let ajustes = Dictionary(g.ajustes.filter { sinId.contains($0.key) }.map { (clave($0.key), $0.value) }) { a, _ in a }
                            proyecto.aplicar(ajustes, capa: capa.id, efecto: efecto, etiquetas: etiquetas)
                        }
                    }
                    Menu("Delete a Saved Preset") {
                        ForEach(guardados) { g in
                            Button(g.nombre, role: .destructive) { proyecto.borrarPreset(g.id) }
                        }
                    }
                }
            }
            Button("Save Current Setup as Preset…", systemImage: "square.and.arrow.down") {
                nombreDelPreset = ""
                guardando = true
            }
        } label: {
            Label("Motion Presets", systemImage: "wand.and.stars")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Marca.lima)
        }
        .alert("Save Preset", isPresented: $guardando) {
            TextField("Name", text: $nombreDelPreset)
            Button("Save") {
                let nombre = nombreDelPreset.trimmingCharacters(in: .whitespaces)
                guard !nombre.isEmpty else { return }
                let actuales = proyecto.ajustesActuales(capa, efecto: efecto, entradas: isf.entradas)
                proyecto.guardarPreset(nombre, Dictionary(actuales.map { (EfectoDeCapa.partir($0.key).nombre, $0.value) }) { a, _ in a })
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Keeps the sound, rise and fall, music amount and loop of every slider of this shader, to use on any shader.")
        }
    }

    /// Un menú para que el audio mueva la entrada: kick, snare, hats, bass, melody o level. Las que se llaman
    /// como una señal (mat_kick…) ya la siguen solas.
    private func menuDeAudio(_ e: EntradaISF) -> some View {
        let actual = senal(de: e, enlaces: enlaces)
        let automatica = e.tipo == .float ? senalAutomatica(paraEntrada: e.nombre) : nil
        return Menu {
            Picker("Audio", selection: Binding(get: { actual ?? .ninguna }, set: { nueva in
                // Volver a la señal de su nombre no se guarda: así sigue el nombre si cambia.
                let guardada: Senal? = nueva == (automatica ?? .ninguna) ? nil : nueva
                proyecto.enlazarAudio(capa.id, efecto: efecto, e.nombre, guardada)
            })) {
                Text("Off").tag(Senal.ninguna)
                ForEach(Senal.allCases.filter { $0 != .ninguna }, id: \.self) { s in
                    Text(s.titulo + (s == automatica ? " (auto)" : "")).tag(s)
                }
            }
        } label: {
            Label(actual?.titulo ?? "Audio", systemImage: actual == nil ? "waveform.slash" : "waveform")
                .font(.caption.weight(.semibold))
                .foregroundStyle(actual == nil ? Color.secondary : Marca.lima)
        }
        .accessibilityLabel("Audio for \(e.etiqueta ?? e.nombre)")
    }

    private func poner(_ nombre: String, _ v: [Double]) {
        proyecto.cambiarParametro(capa.id, efecto: efecto, nombre, v)
    }

    @ViewBuilder
    private func control(_ e: EntradaISF, _ v: [Double], motor: MotorISF) -> some View {
        if proyecto.eligiendoControl {
            aprender(e)
        } else {
            ajustar(e, v, motor: motor)
        }
    }

    /// Con "Aprender MIDI", cada número que se puede mover es un botón para elegirlo.
    @ViewBuilder
    private func aprender(_ e: EntradaISF) -> some View {
        let etiqueta = e.etiqueta ?? e.nombre
        switch e.tipo {
        case .event:
            BotonDeAprender(.disparo(capa: capa.id, efecto: efecto, nombre: e.nombre), etiqueta)
        case .point2d, .floatrange, .color:
            let nombres: [String] = e.tipo == .color ? ["Red", "Green", "Blue", "Alpha"] : e.tipo == .point2d ? ["X", "Y"] : ["From", "To"]
            ForEach(0..<nombres.count, id: \.self) { k in
                BotonDeAprender(.parametro(capa: capa.id, efecto: efecto, nombre: e.nombre, componente: k), "\(etiqueta) · \(nombres[k])")
            }
        case .image, .audio, .audiofft, .curve:
            EmptyView()
        default:
            BotonDeAprender(.parametro(capa: capa.id, efecto: efecto, nombre: e.nombre, componente: 0), etiqueta)
            // Su loop, si tiene: prenderlo o apagarlo con un pad y su velocidad con una perilla.
            if let o = proyecto.show.osciladores.first(where: { $0.destino == .parametro(capa: capa.id, efecto: efecto, nombre: e.nombre, componente: 0) }) {
                BotonDeAprender(.oscilador(o.id), "\(etiqueta) · Loop On/Off")
                BotonDeAprender(.velocidad(o.id), "\(etiqueta) · Loop Speed")
            }
        }
    }

    @ViewBuilder
    private func ajustar(_ e: EntradaISF, _ v: [Double], motor: MotorISF) -> some View {
        let etiqueta = e.etiqueta ?? e.nombre
        switch e.tipo {
        case .float:
            deslizador(etiqueta, v, 0, e.minimo?.first ?? 0, e.maximo?.first ?? 1, audio: e) { poner(e.nombre, $0) }
        case .bool:
            Toggle(etiqueta, isOn: Binding(get: { (v.first ?? 0) != 0 }, set: { poner(e.nombre, [$0 ? 1 : 0]) }))
        case .event:
            Button(etiqueta) {
                let escena = proyecto.escenas.editada
                motor.disparar(cual.map { MotorISF.claveDeEfecto(capa.id, escena: escena, $0) }
                               ?? MotorISF.clave(capa.id, escena: escena, efecto: efecto, ruta: ruta), EfectoDeCapa.partir(e.nombre).nombre)
            }
        case .long:
            let valores = e.valores ?? []
            let actual = Int((v.first ?? 0).rounded())
            Menu {
                ForEach(Array(valores.enumerated()), id: \.offset) { k, x in
                    Button(Self.texto(e, k, x)) { poner(e.nombre, [Double(x)]) }
                }
            } label: {
                LabeledContent(etiqueta, value: valores.firstIndex(of: actual).map { Self.texto(e, $0, actual) } ?? "\(actual)")
            }
        case .int:
            let x = Int((v.first ?? 0).rounded())
            let lo = Int(e.minimo?.first ?? 0), hi = max(Int(e.maximo?.first ?? 10), lo)
            Stepper(value: Binding(get: { x }, set: { poner(e.nombre, [Double($0)]) }), in: lo...hi) {
                LabeledContent(etiqueta, value: "\(x)")
            }
        case .color:
            HStack {
                menuDeAudio(e)
                ColorPicker(etiqueta, selection: Binding(get: {
                Color(red: Self.at(v, 0), green: Self.at(v, 1), blue: Self.at(v, 2), opacity: v.count > 3 ? v[3] : 1)
            }, set: { c in
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                UIColor(c).getRed(&r, green: &g, blue: &b, alpha: &a)
                poner(e.nombre, [r, g, b, a].map { Double($0) })
            }))
            }
        case .point2d, .floatrange:
            let nombres = e.tipo == .point2d ? ["X", "Y"] : ["From", "To"]
            ForEach(0..<2, id: \.self) { k in
                deslizador("\(etiqueta) · \(nombres[k])", v, k, Self.at(e.minimo ?? [], k), e.maximo.map { Self.at($0, k) } ?? 1) { nuevo in
                    var w = v
                    while w.count < 2 { w.append(0) }
                    w[k] = nuevo[k]
                    poner(e.nombre, w)
                }
            }
        case .image, .audio, .audiofft, .curve:
            EmptyView()
        }
    }

    /// Un deslizador para el componente `k` de un valor.
    private func deslizador(_ etiqueta: String, _ v: [Double], _ k: Int, _ minimo: Double, _ maximo: Double,
                            audio: EntradaISF? = nil, _ cambiar: @escaping ([Double]) -> Void) -> some View {
        let (lo, hi) = minimo < maximo ? (minimo, maximo) : (0, 1)
        let x = min(max(Self.at(v, k), lo), hi)
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(etiqueta)
                Spacer()
                if let e = audio {
                    BotonDeLoop(destino: .parametro(capa: capa.id, efecto: efecto, nombre: e.nombre, componente: 0), etiqueta: etiqueta)
                    BotonDeRespuesta(etiqueta: etiqueta, respuesta: (efecto ? capa.respuestasDelEfecto : capa.respuestas)[e.nombre] ?? Respuesta()) {
                        proyecto.cambiarRespuesta(capa.id, efecto: efecto, e.nombre, $0)
                    }
                    menuDeAudio(e)
                }
                Text(String(format: "%.2f", x)).foregroundStyle(.secondary).monospacedDigit()
            }
            Deslizador(value: Binding(get: { x }, set: { nuevo in
                var w = v
                while w.count <= k { w.append(0) }
                w[k] = nuevo
                cambiar(w)
            }), in: lo...hi)
        }
    }

    private static func at(_ v: [Double], _ k: Int) -> Double {
        k < v.count ? v[k] : 0
    }

    private static func texto(_ e: EntradaISF, _ k: Int, _ x: Int) -> String {
        if let t = e.etiquetas, k < t.count { return t[k] }
        return "\(x)"
    }
}

extension Senal {
    var titulo: String {
        switch self {
        case .kick: "Kick"
        case .snare: "Snare"
        case .hats: "Hats"
        case .bajo: "Bass"
        case .melodia: "Melody"
        case .nivel: "Level"
        case .ninguna: "Off"
        }
    }
}

/// Lo que se oye ahora, una barra por señal, para ver qué está detectando antes de enlazarla.
private struct MedidoresDeAudio: View {
    let motor: MotorISF

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { _ in
            let v = motor.senalesDeAudio()
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Senal.allCases.filter { $0 != .ninguna }, id: \.self) { s in
                    VStack(spacing: 4) {
                        GeometryReader { g in
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 3).fill(.quaternary)
                                RoundedRectangle(cornerRadius: 3).fill(Marca.lima)
                                    .frame(height: g.size.height * min(max(v[s] ?? 0, 0), 1))
                            }
                        }
                        .frame(height: 36)
                        Text(s.titulo).font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Audio meters")
        }
        .padding(.vertical, 4)
    }
}

/// Qué tan rápido sube y baja un deslizador: un botón junto a él abre los dos tiempos y unos atajos.
private struct BotonDeRespuesta: View {
    let etiqueta: String
    let respuesta: Respuesta
    let cambiar: (Respuesta) -> Void
    @State private var abierto = false

    /// 0…1 en el deslizador son 0…3 s, con más detalle en los tiempos cortos.
    private static let maximo = 3.0
    private static func segundos(_ x: Double) -> Double { maximo * x * x }
    private static func posicion(_ s: Double) -> Double { (min(max(s, 0), maximo) / maximo).squareRoot() }

    private static let atajos: [(String, Respuesta)] = [
        ("Instant", Respuesta()),
        ("Fast Up, Slow Down", Respuesta(subida: 0.02, bajada: 0.8)),
        ("Slow Up, Fast Down", Respuesta(subida: 0.8, bajada: 0.02)),
        ("Smooth", Respuesta(subida: 0.35, bajada: 0.35)),
        ("Dreamy", Respuesta(subida: 1.5, bajada: 1.5)),
    ]

    var body: some View {
        let activa = respuesta != Respuesta()
        Button { abierto = true } label: {
            Image(systemName: activa ? "point.topleft.down.to.point.bottomright.curvepath.fill" : "point.topleft.down.to.point.bottomright.curvepath")
                .font(.caption.weight(.semibold))
                .foregroundStyle(activa ? Marca.lima : Color.secondary)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Motion for \(etiqueta)")
        .popover(isPresented: $abierto) {
            VStack(alignment: .leading, spacing: 14) {
                Text(etiqueta).font(.headline)
                tiempo("Rise", respuesta.subida) { var r = respuesta; r.subida = $0; cambiar(r) }
                tiempo("Fall", respuesta.bajada) { var r = respuesta; r.bajada = $0; cambiar(r) }
                // Cuánto del camino hasta el máximo lo lleva la música: menos, para que no brinque de más.
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Music Amount")
                        Spacer()
                        Text("\(Int((respuesta.profundidad * 100).rounded())) %").foregroundStyle(.secondary).monospacedDigit()
                    }
                    Deslizador(value: Binding(get: { respuesta.profundidad }, set: { v in
                        var r = respuesta
                        r.profundidad = v
                        cambiar(r)
                    }), in: 0...1)
                }
                Divider()
                ForEach(Self.atajos, id: \.0) { nombre, atajo in
                    Button {
                        var r = atajo
                        r.profundidad = respuesta.profundidad
                        cambiar(r)
                    } label: {
                        HStack {
                            Text(nombre)
                            Spacer()
                            if atajo.subida == respuesta.subida && atajo.bajada == respuesta.bajada { Image(systemName: "checkmark") }
                        }
                    }
                }
            }
            .padding()
            .frame(width: 300)
        }
    }

    private func tiempo(_ titulo: String, _ s: Double, _ poner: @escaping (Double) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(titulo)
                Spacer()
                Text(s < 0.005 ? "Instant" : String(format: "%.2f s", s)).foregroundStyle(.secondary).monospacedDigit()
            }
            Deslizador(value: Binding(get: { Self.posicion(s) }, set: { poner(Self.segundos($0)) }), in: 0...1)
        }
    }
}

/// El loop de un slider: lo mueve solo (sube, baja, o sube y baja) a la velocidad que se elija, sin música.
/// La música, el MIDI y la subida y bajada del slider siguen funcionando encima.
private struct BotonDeLoop: View {
    let destino: AccionMIDI
    let etiqueta: String
    @State private var abierto = false
    private let proyecto = Proyecto.compartido

    var body: some View {
        let o = proyecto.show.osciladores.first { $0.destino == destino }
        let activo = o?.encendido ?? false
        Button { abierto = true } label: {
            Image(systemName: "repeat")
                .font(.caption.weight(.semibold))
                .foregroundStyle(activo ? Marca.lima : Color.secondary)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Loop for \(etiqueta)")
        .popover(isPresented: $abierto) {
            VStack(alignment: .leading, spacing: 12) {
                Text(etiqueta).font(.headline)
                if let o {
                    RenglonDeOscilador(oscilador: o, conDestino: false)
                    Button("Remove Loop", role: .destructive) { proyecto.borrarOscilador(o.id) }
                } else {
                    Text("Moves this slider by itself in a loop: up, down, or up and down, at the speed you pick. From and To set how far it goes. Music and MIDI still work on top.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Button("Start Loop") {
                        proyecto.cambiarShow { $0.oscilador(para: destino, nombre: "Loop · \(etiqueta)") }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .frame(width: 340)
        }
    }
}

/// Si el shader es pesado, cuánto le pide a la GPU y qué hacer. Se mide mientras se dibuja (ver Vigilante).
struct AvisoDeShaderPesado: View {
    let ruta: String

    var body: some View {
        let v = Vigilante.compartido
        let peso = v.peso(ruta)
        if peso != .ligero {
            let porcentaje = Int(((v.costoDeShader(ruta) ?? 0) * 100).rounded())
            Label {
                Text(peso == .muyPesado
                     ? "Very heavy shader: at full quality it would need \(porcentaje) % of the GPU. Mapiko lowers its resolution, and it will still heat up the iPad in a long show. A lighter (2D) shader is better for hours."
                     : "Heavy shader: at full quality it would need \(porcentaje) % of the GPU, so Mapiko lowers its resolution a little. Fine for a while; for hours, try Cool Mode.")
                    .font(.footnote)
            } icon: {
                Image(systemName: "flame.fill")
            }
            .foregroundStyle(peso == .muyPesado ? Color.red : Color.orange)
        }
    }
}

/// La etiqueta de las tarjetas de la galería, para escoger shaders ligeros sin abrirlos.
struct EtiquetaDePeso: View {
    let ruta: String

    var body: some View {
        let peso = Vigilante.compartido.peso(ruta)
        if peso != .ligero {
            Label(peso == .muyPesado ? "Very Heavy" : "Heavy", systemImage: "flame.fill")
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(peso == .muyPesado ? Color.red : Color.orange, in: Capsule())
                .foregroundStyle(.white)
                .padding(5)
        }
    }
}

/// Los shaders que leen la cámara: cuál se usa y el espejo.
struct ControlesDeCamara: View {
    var body: some View {
        @Bindable var c = Camara.compartida
        Label {
            Text(estado(c)).font(.footnote)
        } icon: {
            Image(systemName: c.falla != nil || c.sinPermiso ? "video.slash" : "video")
        }
        .foregroundStyle(c.falla != nil || c.sinPermiso ? Color.orange : Color.secondary)
        Picker("Camera", selection: $c.escogida) {
            Text("Automatic (USB first)").tag(String?.none)
            ForEach(c.disponibles, id: \.id) { v in
                Text(v.externa ? "\(v.nombre) (USB)" : v.nombre).tag(Optional(v.id))
            }
        }
        Button("Look for Cameras Again", systemImage: "arrow.clockwise") { c.escoger() }
        Toggle("Mirror Camera", isOn: $c.espejo)
    }

    private func estado(_ c: Camara) -> String {
        if c.sinPermiso { return "No camera permission. Allow it in Settings > Mapiko." }
        if let f = c.falla { return f }
        if c.nombre.isEmpty { return "Starting the camera…" }
        return c.externa ? "Camera: \(c.nombre)." : "Camera: \(c.nombre). Connect a USB camera (like the Brio) to aim it at the stage."
    }
}
