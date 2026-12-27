// El show: cues, fundidos entre ellos y lo que hace cada control MIDI. Vive aparte del mapeo (show.json):
// un cue guarda qué lleva cada superficie y cómo se ve, nunca su geometría. Así, si se mueve el proyector,
// se reajustan las esquinas una vez y todos los cues siguen alineados.

/// Lo que un cue guarda de una superficie.
public struct EstadoDeCapa: Equatable, Sendable, Codable {
    public var contenido: Contenido
    public var oculta: Bool
    public var opacidad: Double
    public var mezcla: Mezcla
    public var parametros: [String: [Double]]
    public var efectos: [EfectoDeCapa]
    public var parametrosDelEfecto: [String: [Double]]
    /// `nil` en un cue guardado antes de que se guardara: la superficie se queda con el suyo.
    public var aspecto: Aspecto?
    /// Con quién estaba vinculada; `nil` en un cue guardado antes de que hubiera vínculos.
    public var union: Union?

    public struct Union: Equatable, Sendable, Codable {
        var vinculo: Int?
        var unida: Bool
    }

    /// Lo demás de cómo se ve: colores, acomodo, video y qué sonido mueve cada control.
    public struct Aspecto: Equatable, Sendable, Codable {
        public var matiz: Double
        public var colorConAudio: Senal?
        public var giroConAudio: Double
        public var tenido: Double
        public var colorDeTinte: [Double]
        public var acomodo: Acomodo?
        public var video: AjustesDeVideo?
        public var enlacesDeAudio: [String: Senal]
        public var enlacesDeAudioDelEfecto: [String: Senal]
        public var respuestas: [String: Respuesta]
        public var respuestasDelEfecto: [String: Respuesta]

        init(_ c: CapaDeMapeo) {
            (matiz, colorConAudio, giroConAudio) = (c.matiz, c.colorConAudio, c.giroConAudio)
            (tenido, colorDeTinte) = (c.tenido, c.colorDeTinte)
            (acomodo, video) = (c.acomodo, c.video)
            (enlacesDeAudio, enlacesDeAudioDelEfecto) = (c.enlacesDeAudio, c.enlacesDeAudioDelEfecto)
            (respuestas, respuestasDelEfecto) = (c.respuestas, c.respuestasDelEfecto)
        }

        func aplicar(a c: inout CapaDeMapeo) {
            (c.matiz, c.colorConAudio, c.giroConAudio) = (matiz, colorConAudio, giroConAudio)
            (c.tenido, c.colorDeTinte) = (tenido, colorDeTinte)
            (c.acomodo, c.video) = (acomodo, video)
            (c.enlacesDeAudio, c.enlacesDeAudioDelEfecto) = (enlacesDeAudio, enlacesDeAudioDelEfecto)
            (c.respuestas, c.respuestasDelEfecto) = (respuestas, respuestasDelEfecto)
        }
    }

    public init(_ c: CapaDeMapeo) {
        contenido = c.contenido
        oculta = c.oculta
        opacidad = c.opacidad
        mezcla = c.mezcla
        parametros = c.parametros
        efectos = c.efectos
        parametrosDelEfecto = c.parametrosDelEfecto
        aspecto = Aspecto(c)
        union = Union(vinculo: c.vinculo, unida: c.unida)
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        contenido = try c.decode(Contenido.self, forKey: .contenido)
        oculta = try c.decode(Bool.self, forKey: .oculta)
        opacidad = try c.decode(Double.self, forKey: .opacidad)
        mezcla = try c.decode(Mezcla.self, forKey: .mezcla)
        parametros = try c.decode([String: [Double]].self, forKey: .parametros)
        efectos = try c.decodeIfPresent([EfectoDeCapa].self, forKey: .efectos) ?? EfectoDeCapa.delFormatoViejo(decoder)
        parametrosDelEfecto = try c.decode([String: [Double]].self, forKey: .parametrosDelEfecto)
        aspecto = try c.decodeIfPresent(Aspecto.self, forKey: .aspecto)
        union = try c.decodeIfPresent(Union.self, forKey: .union)
    }

    public func aplicar(a c: inout CapaDeMapeo) {
        c.contenido = contenido
        c.oculta = oculta
        c.opacidad = opacidad
        c.mezcla = mezcla
        c.parametros = parametros
        // Los sonidos y respuestas de un efecto que el cue ya no lleva se olvidan.
        let ids = Set(efectos.map(\.id))
        let sigue = { (k: String) in ids.contains(EfectoDeCapa.partir(k).id) }
        c.efectos = efectos
        c.enlacesDeAudioDelEfecto = c.enlacesDeAudioDelEfecto.filter { sigue($0.key) }
        c.respuestasDelEfecto = c.respuestasDelEfecto.filter { sigue($0.key) }
        c.parametrosDelEfecto = parametrosDelEfecto
        aspecto?.aplicar(a: &c)
        // One Picture en un grupo no es del cue: solo se toca si hay un vínculo de por medio.
        if let union, union.vinculo != nil || c.vinculo != nil { (c.vinculo, c.unida) = (union.vinculo, union.unida) }
    }

    /// Cuánto se ve: oculta cuenta como opacidad 0.
    var visible: Double { oculta ? 0 : opacidad }
}

public struct Cue: Identifiable, Equatable, Sendable, Codable {
    public var id: Int
    public var nombre: String
    /// Por superficie. Una superficie que no está (se agregó después de guardar el cue) se queda como esté.
    public var capas: [Int: EstadoDeCapa]
    /// Segundos del fundido al entrar a este cue; 0 es un corte.
    public var fundido = 1.0
    /// Si tiene, pasa solo al siguiente cue tantos segundos después de entrar a este.
    public var duracion: Double?

    public init(id: Int, nombre: String, capas: [Int: EstadoDeCapa]) {
        (self.id, self.nombre, self.capas) = (id, nombre, capas)
    }

    /// Pone en el mapeo lo que guarda el cue. La geometría no se toca.
    public func aplicar(a m: inout Mapeo) {
        for i in m.capas.indices {
            capas[m.capas[i].id]?.aplicar(a: &m.capas[i])
        }
        if m.hayVinculos, capas.values.contains(where: { $0.union == nil }) { m.soltarDesiguales() }
    }
}

public struct Show: Equatable, Sendable, Codable {
    public var cues: [Cue] = []
    public var midi: [AsignacionMIDI] = []
    /// El cue donde se quedó el show, para reanudarlo al abrir la app.
    public var actual: Int?
    /// En modo show la geometría no se toca y el panel enseña solo los controles del show.
    public var modoShow = false
    /// Cuánto se sube el audio que oyen los shaders (1 es tal cual).
    public var gananciaDeAudio = 1.0
    /// Al aprender MIDI, la asignación vale solo para el controlador que mandó el mensaje.
    public var midiPorAparato = false
    /// Tiempos por minuto, para los osciladores.
    public var tempo = 120.0
    public var osciladores: [Oscilador] = []
    /// Las timelines del Show Sequencer.
    public var timelines: [Timeline] = []
    /// La timeline abierta y dónde iba su aguja, para reanudarla detenida ahí al abrir la app.
    public var abierta: Int?
    public var posicion = 0.0
    private var siguiente = 1

    public init() {}

    public func indice(_ id: Int) -> Int? {
        cues.firstIndex { $0.id == id }
    }

    /// Guarda cómo se ve ahora el mapeo en un cue nuevo, justo después del actual (o al final), y da su id.
    @discardableResult
    public mutating func capturar(_ m: Mapeo, nombre: String? = nil) -> Int {
        let id = siguiente
        siguiente += 1
        let cue = Cue(id: id, nombre: nombre ?? "Cue \(cues.count + 1)", capas: Self.estados(m))
        if let a = actual, let i = indice(a) { cues.insert(cue, at: i + 1) } else { cues.append(cue) }
        return id
    }

    /// El cue toma lo que se ve ahora, y conserva su nombre, su fundido y su duración.
    public mutating func actualizar(_ id: Int, con m: Mapeo) {
        guard let i = indice(id) else { return }
        cues[i].capas = Self.estados(m)
    }

    public mutating func borrar(_ id: Int) {
        cues.removeAll { $0.id == id }
        midi.removeAll { $0.accion == .cue(id) }
        for i in timelines.indices { timelines[i].olvidarCue(id) }
        if actual == id { actual = nil }
    }

    /// Mueve un cue un lugar hacia arriba (-1) o hacia abajo (+1) en la lista.
    public mutating func mover(_ id: Int, _ dir: Int) {
        guard let i = indice(id), cues.indices.contains(i + dir) else { return }
        cues.swapAt(i, i + dir)
    }

    /// El que sigue al actual; sin actual, el primero. Después del último no hay.
    public var siguienteCue: Cue? {
        guard let a = actual, let i = indice(a) else { return cues.first }
        return i + 1 < cues.count ? cues[i + 1] : nil
    }

    public var cueAnterior: Cue? {
        guard let a = actual, let i = indice(a), i > 0 else { return nil }
        return cues[i - 1]
    }

    /// Un control MIDI hace una sola cosa, y una cosa la hace un solo control: la asignación nueva quita las viejas.
    /// Con `aparato`, solo cuenta lo que llega de ese controlador.
    public mutating func asignar(_ mensaje: MensajeMIDI, aparato: String? = nil, a accion: AccionMIDI) {
        midi.removeAll { $0.mensaje == mensaje && $0.aparato == aparato || $0.accion == accion }
        midi.append(AsignacionMIDI(mensaje: mensaje, accion: accion, aparato: aparato))
    }

    /// Una timeline vacía, al final de la lista; da su id.
    @discardableResult
    public mutating func nuevaTimeline() -> Int {
        let id = siguiente
        siguiente += 1
        timelines.append(Timeline(id: id, nombre: "Timeline \(timelines.count + 1)"))
        return id
    }

    public func indice(timeline id: Int) -> Int? {
        timelines.firstIndex { $0.id == id }
    }

    /// Un oscilador nuevo, sin destino todavía; da su id.
    @discardableResult
    public mutating func nuevoOscilador() -> Int {
        let id = siguiente
        siguiente += 1
        osciladores.append(Oscilador(id: id, nombre: "Oscillator \(osciladores.count + 1)"))
        return id
    }

    /// El oscilador que mueve `destino` (el loop de un slider); si no hay, uno nuevo: sube y baja en todo el
    /// rango, una vuelta cada 4 tiempos. Da su id.
    @discardableResult
    public mutating func oscilador(para destino: AccionMIDI, nombre: String) -> Int {
        if let o = osciladores.first(where: { $0.destino == destino }) { return o.id }
        let id = nuevoOscilador()
        let i = osciladores.count - 1
        osciladores[i].nombre = nombre
        osciladores[i].destino = destino
        osciladores[i].forma = .triangulo
        return id
    }

    /// Quita osciladores y lo que tuvieran asignado en MIDI.
    public mutating func quitarOsciladores(_ ids: Set<Int>) {
        osciladores.removeAll { ids.contains($0.id) }
        midi.removeAll { m in
            switch m.accion {
            case .oscilador(let o), .velocidad(let o): ids.contains(o)
            default: false
            }
        }
    }

    public static func estados(_ m: Mapeo) -> [Int: EstadoDeCapa] {
        Dictionary(uniqueKeysWithValues: m.capas.map { ($0.id, EstadoDeCapa($0)) })
    }

    /// Los show guardados antes de un campo nuevo se siguen abriendo.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cues = try c.decodeIfPresent([Cue].self, forKey: .cues) ?? []
        midi = try c.decodeIfPresent([AsignacionMIDI].self, forKey: .midi) ?? []
        actual = try c.decodeIfPresent(Int.self, forKey: .actual)
        modoShow = try c.decodeIfPresent(Bool.self, forKey: .modoShow) ?? false
        gananciaDeAudio = try c.decodeIfPresent(Double.self, forKey: .gananciaDeAudio) ?? 1
        midiPorAparato = try c.decodeIfPresent(Bool.self, forKey: .midiPorAparato) ?? false
        tempo = try c.decodeIfPresent(Double.self, forKey: .tempo) ?? 120
        osciladores = try c.decodeIfPresent([Oscilador].self, forKey: .osciladores) ?? []
        timelines = try c.decodeIfPresent([Timeline].self, forKey: .timelines) ?? []
        abierta = try c.decodeIfPresent(Int.self, forKey: .abierta)
        posicion = try c.decodeIfPresent(Double.self, forKey: .posicion) ?? 0
        let usados = cues.map(\.id) + timelines.map(\.id) + osciladores.map(\.id)
        siguiente = try c.decodeIfPresent(Int.self, forKey: .siguiente) ?? ((usados.max() ?? 0) + 1)
    }
}

// MARK: Fundido

/// El mapeo a la mitad de un fundido: `desde` es como se veía cada superficie al empezar y `m` como debe
/// quedar; `k` va de 0 a 1.
///
/// Con el mismo contenido y el mismo efecto, la superficie es una sola y sus valores (opacidad y entradas del
/// shader) se interpolan. Con contenido distinto se dibuja dos veces: abajo la de antes y encima la nueva. Sus
/// opacidades salen de pedir que, con la mezcla normal, el resultado sea exactamente (1-k)·antes + k·después.
/// La copia de antes lleva un id negativo propio, para que el motor no la confunda con la nueva.
public func mapeoEnFundido(_ m: Mapeo, desde: [Int: EstadoDeCapa], k: Double) -> Mapeo {
    let k = min(max(k, 0), 1)
    var r = m
    r.capas = []
    for c in m.capas {
        guard let a = desde[c.id] else {
            r.capas.append(c)
            continue
        }
        let b = EstadoDeCapa(c)
        if a == b {
            r.capas.append(c)
            continue
        }
        let (oa, ob) = (a.visible, b.visible)
        if c.superficie.forma == .mascara || (a.contenido == b.contenido && a.efectos == b.efectos) {
            var n = c
            n.oculta = false
            n.opacidad = oa + (ob - oa) * k
            if n.superficie.forma != .mascara {
                n.parametros = interpolar(a.parametros, b.parametros, k)
                n.parametrosDelEfecto = interpolar(a.parametrosDelEfecto, b.parametrosDelEfecto, k)
                if k >= 0.5 { n.mezcla = b.mezcla } else { n.mezcla = a.mezcla }
                if let x = a.aspecto, let y = b.aspecto {
                    // El matiz da la vuelta: va por el lado corto.
                    n.matiz = x.matiz + (y.matiz - x.matiz - (y.matiz - x.matiz).rounded()) * k
                    n.tenido = x.tenido + (y.tenido - x.tenido) * k
                    if x.colorDeTinte.count == y.colorDeTinte.count {
                        n.colorDeTinte = zip(x.colorDeTinte, y.colorDeTinte).map { $0 + ($1 - $0) * k }
                    }
                }
            }
            r.capas.append(n)
            continue
        }
        var antes = c
        a.aplicar(a: &antes)
        antes.id = idDeSalida(c.id)
        antes.oculta = false
        antes.opacidad = opacidadQueSale(oa, ob, k)
        var nueva = c
        nueva.oculta = false
        nueva.opacidad = ob * k
        r.capas.append(antes)
        r.capas.append(nueva)
    }
    return r
}

/// El id de la copia de antes de una superficie durante un fundido.
public func idDeSalida(_ id: Int) -> Int {
    -id - 1
}

/// La opacidad de la capa de abajo para que, con la nueva encima a `ob·k`, el resultado sea el fundido exacto.
public func opacidadQueSale(_ oa: Double, _ ob: Double, _ k: Double) -> Double {
    let resto = 1 - ob * k
    return resto < 1e-9 ? 0 : min(max((1 - k) * oa / resto, 0), 1)
}

/// Las entradas del shader a la mitad: las que están en los dos lados con el mismo largo se interpolan; las
/// demás toman el valor nuevo (o el viejo, si el nuevo no la tiene).
private func interpolar(_ a: [String: [Double]], _ b: [String: [Double]], _ k: Double) -> [String: [Double]] {
    var r = a.merging(b) { _, nuevo in nuevo }
    for (n, va) in a {
        guard let vb = b[n], va.count == vb.count else { continue }
        r[n] = zip(va, vb).map { $0 + ($1 - $0) * k }
    }
    return r
}

// MARK: MIDI

/// Un control MIDI: una nota o un control continuo (CC), en un canal (0 a 15).
public struct MensajeMIDI: Hashable, Sendable, Codable {
    public enum Tipo: String, Sendable, Codable {
        case nota, control
    }

    public var tipo: Tipo
    public var canal: Int
    public var numero: Int

    public init(_ tipo: Tipo, canal: Int, numero: Int) {
        (self.tipo, self.canal, self.numero) = (tipo, canal, numero)
    }

    /// Para enseñarlo: "Nota 36 · canal 1", "CC 7 · canal 10".
    public var texto: String {
        "\(tipo == .nota ? "Note" : "CC") \(numero) · channel \(canal + 1)"
    }
}

/// Lo que llegó por MIDI: qué control, su valor (0 a 127) y de qué controlador. Soltar una nota llega como
/// valor 0.
public struct EventoMIDI: Equatable, Sendable {
    public var mensaje: MensajeMIDI
    public var valor: Int
    /// El nombre del controlador, como lo da iPadOS ("Oxygen Pro Mini USB MIDI").
    public var aparato: String?

    public init(_ mensaje: MensajeMIDI, valor: Int, aparato: String? = nil) {
        (self.mensaje, self.valor, self.aparato) = (mensaje, valor, aparato)
    }
}

/// Un mensaje de MIDI 1.0 dentro de un paquete universal (UMP de 32 bits, tipo 2), que es como lo entrega
/// CoreMIDI. Los demás tipos y mensajes no le importan a Mapiko.
public func eventoMIDI(ump: UInt32) -> EventoMIDI? {
    guard ump >> 28 == 2 else { return nil }
    let estado = Int((ump >> 16) & 0xFF), d1 = Int((ump >> 8) & 0x7F), d2 = Int(ump & 0x7F)
    let canal = estado & 0x0F
    switch estado >> 4 {
    case 0x9: return EventoMIDI(MensajeMIDI(.nota, canal: canal, numero: d1), valor: d2)
    case 0x8: return EventoMIDI(MensajeMIDI(.nota, canal: canal, numero: d1), valor: 0)
    case 0xB: return EventoMIDI(MensajeMIDI(.control, canal: canal, numero: d1), valor: d2)
    default: return nil
    }
}

public enum AccionMIDI: Hashable, Sendable, Codable {
    case go, anterior, apagon, congelar
    case cue(Int)
    /// La opacidad de una superficie, con una perilla o un fader.
    case opacidad(Int)
    /// Una entrada del shader de una superficie (o de su efecto). `componente` es cuál número mueve: 0 en un
    /// float, 0 o 1 en un punto, 0 a 3 (rojo, verde, azul, alfa) en un color.
    case parametro(capa: Int, efecto: Bool, nombre: String, componente: Int)
    /// Una entrada "event" de un shader: un botón que dispara algo una vez.
    case disparo(capa: Int, efecto: Bool, nombre: String)
    /// La timeline abierta: reproducir o pausar, volver al principio, encender o apagar "Grabar".
    case reproducir, alPrincipio, grabar
    /// Lleva la aguja a un marcador (abriendo su timeline si hace falta).
    case marcador(timeline: Int, id: Int)
    /// Tap tempo: cada golpe cuenta.
    case tap
    /// El tempo con una perilla, de 40 a 200.
    case tempo
    /// Prende o apaga un oscilador.
    case oscilador(Int)
    /// La velocidad de un oscilador, con una perilla.
    case velocidad(Int)
    /// Manda una escena al aire.
    case escena(Int)
    /// La escena que sigue o la de antes de la que está al aire, en el orden de la tira.
    case escenaSiguiente, escenaAnterior
    /// Un botón del video de una superficie: siguiente, anterior, reiniciar, adelantar, atrasar o pausa.
    case ordenDeVideo(capa: Int, OrdenDeVideo)
    /// Algo de una superficie con una perilla: velocidad o posición del video, tono, tinte o zoom.
    case ajusteDeCapa(capa: Int, AjusteDeCapa)
    /// Esconde o enseña una superficie.
    case mostrar(Int)
    /// Prende o apaga el Modo Frío y la vista previa del iPad.
    case modoFrio, vistaPrevia

    /// Las que se disparan al apretar; la opacidad, las entradas de los shaders y el tempo siguen el valor.
    public var esBoton: Bool {
        switch self {
        case .opacidad, .parametro, .tempo, .velocidad, .ajusteDeCapa: false
        default: true
        }
    }
}

public enum OrdenDeVideo: String, CaseIterable, Hashable, Sendable, Codable {
    case siguiente, anterior, reiniciar, adelantar, atrasar, pausa
}

public enum AjusteDeCapa: String, CaseIterable, Hashable, Sendable, Codable {
    /// Del video: velocidad de ¼ a 4 (1 a la mitad) y en qué parte va, de principio a fin.
    case velocidadDeVideo, posicionDeVideo
    /// El giro del tono (una vuelta entera), cuánto se tiñe y el zoom del contenido (¼ a 4, 1 a la mitad).
    case matiz, tenido, zoom

    /// Si un oscilador puede moverlo: lo que es parte del mapeo, no el lugar del video.
    public var conOscilador: Bool { self != .posicionDeVideo }
}

public struct AsignacionMIDI: Hashable, Sendable, Codable {
    public var mensaje: MensajeMIDI
    public var accion: AccionMIDI
    /// Si tiene, solo cuenta lo que llega de ese controlador; si no, de cualquiera.
    public var aparato: String?

    public init(mensaje: MensajeMIDI, accion: AccionMIDI, aparato: String? = nil) {
        (self.mensaje, self.accion, self.aparato) = (mensaje, accion, aparato)
    }

    /// Si este evento la dispara.
    public func cuenta(_ e: EventoMIDI) -> Bool {
        mensaje == e.mensaje && (aparato == nil || aparato == e.aparato)
    }
}

/// El valor que una perilla o un fader (`x`, de 0 a 1) le da a una entrada de un shader, dentro de su mínimo y
/// su máximo. `actual` es el valor de ahora: en un punto o un color cambia solo el componente asignado. Un
/// "event" no tiene valor (se dispara como botón) y un "long" elige entre sus opciones.
public func valorMIDI(_ x: Double, para e: EntradaISF, componente k: Int, actual: [Double]) -> [Double]? {
    let x = min(max(x, 0), 1)
    func entre(_ k: Int) -> Double {
        let lo = e.minimo.map { k < $0.count ? $0[k] : 0 } ?? 0
        let hi = e.maximo.map { k < $0.count ? $0[k] : 1 } ?? 1
        return lo < hi ? lo + x * (hi - lo) : x
    }
    var v = actual
    if v.isEmpty { v = e.defecto ?? [] }
    switch e.tipo {
    case .float:
        return [entre(0)]
    case .int:
        return [entre(0).rounded()]
    case .bool:
        return [x >= 0.5 ? 1 : 0]
    case .long:
        guard let opciones = e.valores, !opciones.isEmpty else { return nil }
        return [Double(opciones[min(Int(x * Double(opciones.count)), opciones.count - 1)])]
    case .point2d, .floatrange:
        guard k < 2 else { return nil }
        while v.count < 2 { v.append(0) }
        v[k] = entre(k)
        return v
    case .color:
        guard k < 4 else { return nil }
        while v.count < 4 { v.append(v.count == 3 ? 1 : 0) }
        v[k] = x
        return v
    case .event, .image, .audio, .audiofft, .curve:
        return nil
    }
}

/// Decide qué hace cada evento que llega. Un botón se dispara solo al apretarlo (al pasar de menos de 64 a 64
/// o más), así un pad que manda 127 y luego 0, o una perilla que se queda arriba, no lo repiten.
public struct DespachadorMIDI: Sendable {
    private struct Clave: Hashable, Sendable {
        var aparato: String?
        var mensaje: MensajeMIDI
    }

    private var valores: [Clave: Int] = [:]

    public init() {}

    /// Las acciones que tocan, con su valor de 0 a 1 para las continuas.
    public mutating func acciones(_ e: EventoMIDI, _ asignaciones: [AsignacionMIDI]) -> [(accion: AccionMIDI, valor: Double)] {
        let clave = Clave(aparato: e.aparato, mensaje: e.mensaje)
        let antes = valores[clave] ?? 0
        valores[clave] = e.valor
        return asignaciones.filter { $0.cuenta(e) }.compactMap { a in
            if a.accion.esBoton {
                return e.valor >= 64 && antes < 64 || (e.mensaje.tipo == .nota && e.valor > 0 && antes == 0)
                    ? (a.accion, 1) : nil
            }
            return (a.accion, Double(e.valor) / 127)
        }
    }

    /// Para MIDI Learn: el control se aprende al apretarlo o moverlo, no al soltarlo.
    public static func sirveParaAprender(_ e: EventoMIDI) -> Bool {
        e.mensaje.tipo == .control || e.valor > 0
    }
}
