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
    public var efecto: String?
    public var parametrosDelEfecto: [String: [Double]]

    public init(_ c: CapaDeMapeo) {
        contenido = c.contenido
        oculta = c.oculta
        opacidad = c.opacidad
        mezcla = c.mezcla
        parametros = c.parametros
        efecto = c.efecto
        parametrosDelEfecto = c.parametrosDelEfecto
    }

    public func aplicar(a c: inout CapaDeMapeo) {
        c.contenido = contenido
        c.oculta = oculta
        c.opacidad = opacidad
        c.mezcla = mezcla
        c.parametros = parametros
        c.efecto = efecto
        c.parametrosDelEfecto = parametrosDelEfecto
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
    public mutating func asignar(_ mensaje: MensajeMIDI, a accion: AccionMIDI) {
        midi.removeAll { $0.mensaje == mensaje || $0.accion == accion }
        midi.append(AsignacionMIDI(mensaje: mensaje, accion: accion))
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
        timelines = try c.decodeIfPresent([Timeline].self, forKey: .timelines) ?? []
        abierta = try c.decodeIfPresent(Int.self, forKey: .abierta)
        posicion = try c.decodeIfPresent(Double.self, forKey: .posicion) ?? 0
        siguiente = try c.decodeIfPresent(Int.self, forKey: .siguiente) ?? (((cues.map(\.id) + timelines.map(\.id)).max() ?? 0) + 1)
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
        if c.superficie.forma == .mascara || (a.contenido == b.contenido && a.efecto == b.efecto) {
            var n = c
            n.oculta = false
            n.opacidad = oa + (ob - oa) * k
            if n.superficie.forma != .mascara {
                n.parametros = interpolar(a.parametros, b.parametros, k)
                n.parametrosDelEfecto = interpolar(a.parametrosDelEfecto, b.parametrosDelEfecto, k)
                if k >= 0.5 { n.mezcla = b.mezcla } else { n.mezcla = a.mezcla }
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
        "\(tipo == .nota ? "Nota" : "CC") \(numero) · canal \(canal + 1)"
    }
}

/// Lo que llegó por MIDI: qué control y su valor (0 a 127). Soltar una nota llega como valor 0.
public struct EventoMIDI: Equatable, Sendable {
    public var mensaje: MensajeMIDI
    public var valor: Int

    public init(_ mensaje: MensajeMIDI, valor: Int) {
        (self.mensaje, self.valor) = (mensaje, valor)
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

    /// Las que se disparan al apretar; la opacidad sigue el valor.
    public var esBoton: Bool {
        if case .opacidad = self { return false }
        return true
    }
}

public struct AsignacionMIDI: Hashable, Sendable, Codable {
    public var mensaje: MensajeMIDI
    public var accion: AccionMIDI

    public init(mensaje: MensajeMIDI, accion: AccionMIDI) {
        (self.mensaje, self.accion) = (mensaje, accion)
    }
}

/// Decide qué hace cada evento que llega. Un botón se dispara solo al apretarlo (al pasar de menos de 64 a 64
/// o más), así un pad que manda 127 y luego 0, o una perilla que se queda arriba, no lo repiten.
public struct DespachadorMIDI: Sendable {
    private var valores: [MensajeMIDI: Int] = [:]

    public init() {}

    /// Las acciones que tocan, con su valor de 0 a 1 para las continuas.
    public mutating func acciones(_ e: EventoMIDI, _ asignaciones: [AsignacionMIDI]) -> [(accion: AccionMIDI, valor: Double)] {
        let antes = valores[e.mensaje] ?? 0
        valores[e.mensaje] = e.valor
        return asignaciones.filter { $0.mensaje == e.mensaje }.compactMap { a in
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
