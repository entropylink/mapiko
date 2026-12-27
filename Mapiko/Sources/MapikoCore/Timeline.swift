// La timeline del Show Sequencer: pistas con keyframes sobre la opacidad y las entradas del shader de cada
// superficie, una pista de cues y marcadores que pausan, repiten o saltan. Igual que un cue, nunca guarda la
// geometría. Lo que se ve en el segundo t sale solo de t: es lo mismo al reproducir que al arrastrar la aguja.

/// Cómo va un keyframe al siguiente. Son las cuatro de MadMapper.
public enum Interpolacion: String, CaseIterable, Sendable, Codable {
    /// Se queda en su valor y salta al siguiente.
    case ninguna
    case lineal
    /// Con asas. Sin tocarlas, sale y llega plano: arranca y frena suave.
    case bezier
    /// Curva automática que pasa suave por todos los keyframes.
    case curva
}

/// Un asa de la bezier, relativa a su keyframe: segundos y valor.
public struct Asa: Equatable, Sendable, Codable {
    public var dt: Double
    public var dv: Double

    public init(dt: Double, dv: Double) {
        (self.dt, self.dv) = (dt, dv)
    }
}

public struct Keyframe: Equatable, Sendable, Codable {
    public var t: Double
    public var valor: Double
    /// Cómo va de este keyframe al siguiente.
    public var interpolacion: Interpolacion
    /// `salida` apunta hacia el siguiente (dt ≥ 0) y `entrada` hacia el anterior (dt ≤ 0). Sin asa, va plana a
    /// un tercio del tramo.
    public var salida: Asa?
    public var entrada: Asa?

    public init(t: Double, valor: Double, interpolacion: Interpolacion = .lineal) {
        (self.t, self.valor, self.interpolacion) = (t, valor, interpolacion)
    }
}

/// Lo que mueve una pista.
public enum Destino: Hashable, Sendable, Codable {
    case opacidad(capa: Int)
    /// Un número de una entrada del shader: `componente` es 0 para un float, 0 o 1 para un punto, 0 a 3 para un color.
    case parametro(capa: Int, nombre: String, componente: Int)
    case efecto(capa: Int, nombre: String, componente: Int)

    public var capa: Int {
        switch self {
        case .opacidad(let c), .parametro(let c, _, _), .efecto(let c, _, _): c
        }
    }
}

public struct Pista: Identifiable, Equatable, Sendable, Codable {
    public var id: Int
    public var destino: Destino
    /// Ordenados por tiempo.
    public private(set) var keyframes: [Keyframe] = []
    public var silenciada = false

    public init(id: Int, destino: Destino) {
        (self.id, self.destino) = (id, destino)
    }

    /// Antes del primer keyframe vale lo del primero; después del último, lo del último. Sin keyframes, nada.
    public func valor(en t: Double) -> Double? {
        guard let primero = keyframes.first, let ultimo = keyframes.last else { return nil }
        guard t > primero.t else { return primero.valor }
        guard let i = keyframes.lastIndex(where: { $0.t <= t }), i + 1 < keyframes.count else { return ultimo.valor }
        let (a, b) = (keyframes[i], keyframes[i + 1])
        let tramo = b.t - a.t
        guard tramo > 0 else { return b.valor }
        let s = (t - a.t) / tramo
        switch a.interpolacion {
        case .ninguna:
            return a.valor
        case .lineal:
            return a.valor + (b.valor - a.valor) * s
        case .bezier:
            let sa = a.salida ?? Asa(dt: tramo / 3, dv: 0)
            let eb = b.entrada ?? Asa(dt: -tramo / 3, dv: 0)
            let x1 = a.t + min(max(sa.dt, 0), tramo), x2 = b.t + min(max(eb.dt, -tramo), 0)
            // El tiempo de la curva no avanza parejo: se busca el punto de la curva que cae en t.
            var (lo, hi) = (0.0, 1.0)
            for _ in 0..<40 {
                let medio = (lo + hi) / 2
                if cubica(a.t, x1, x2, b.t, medio) < t { lo = medio } else { hi = medio }
            }
            return cubica(a.valor, a.valor + sa.dv, b.valor + eb.dv, b.valor, (lo + hi) / 2)
        case .curva:
            // Hermite con las pendientes de Catmull-Rom; en las puntas, plana.
            let (m0, m1) = (pendiente(i) * tramo, pendiente(i + 1) * tramo)
            let (s2, s3) = (s * s, s * s * s)
            return (2 * s3 - 3 * s2 + 1) * a.valor + (s3 - 2 * s2 + s) * m0 + (-2 * s3 + 3 * s2) * b.valor + (s3 - s2) * m1
        }
    }

    private func pendiente(_ i: Int) -> Double {
        guard i > 0, i + 1 < keyframes.count else { return 0 }
        let (a, b) = (keyframes[i - 1], keyframes[i + 1])
        return b.t > a.t ? (b.valor - a.valor) / (b.t - a.t) : 0
    }

    /// Pone un keyframe. Si ya hay uno a menos de `tolerancia` segundos, cambia su valor y deja lo demás.
    /// Devuelve dónde quedó.
    @discardableResult
    public mutating func poner(_ k: Keyframe, tolerancia: Double = 1.0 / 30) -> Int {
        if let i = keyframes.firstIndex(where: { abs($0.t - k.t) < tolerancia }) {
            keyframes[i].valor = k.valor
            return i
        }
        let i = keyframes.firstIndex { $0.t > k.t } ?? keyframes.count
        keyframes.insert(k, at: i)
        return i
    }

    /// Cambia un keyframe (moverlo de tiempo lo reacomoda) y devuelve dónde quedó.
    @discardableResult
    public mutating func cambiar(_ i: Int, _ cambio: (inout Keyframe) -> Void) -> Int {
        guard keyframes.indices.contains(i) else { return i }
        var k = keyframes.remove(at: i)
        cambio(&k)
        k.t = max(k.t, 0)
        let j = keyframes.firstIndex { $0.t > k.t } ?? keyframes.count
        keyframes.insert(k, at: j)
        return j
    }

    public mutating func borrar(_ i: Int) {
        guard keyframes.indices.contains(i) else { return }
        keyframes.remove(at: i)
    }
}

/// Una canción o un sonido en la timeline: empieza a los `inicio` segundos y suena por la salida de audio
/// (el proyector por HDMI, o la bocina del iPad), con su volumen y un ecualizador de cuatro bandas.
public struct PistaDeAudio: Identifiable, Equatable, Sendable, Codable {
    public var id: Int
    /// El nombre del archivo en la carpeta de medios.
    public var archivo: String
    public var inicio: Double
    /// Lo que dura el archivo, en segundos.
    public var duracion: Double
    /// De 0 a 1.
    public var volumen = 1.0
    /// Decibeles de cada banda, de -12 a 12: graves, medios bajos, medios altos y agudos.
    public var eq: [Double] = [0, 0, 0, 0]
    public var silenciada = false

    /// Dónde está el centro de cada banda del ecualizador, en Hz.
    public static let bandas: [Double] = [100, 500, 2000, 8000]

    public init(id: Int, archivo: String, inicio: Double, duracion: Double) {
        (self.id, self.archivo, self.inicio, self.duracion) = (id, archivo, inicio, duracion)
    }

    /// El segundo del archivo que suena en el segundo `t` de la timeline; nada si ahí no suena.
    public func enArchivo(_ t: Double) -> Double? {
        let x = t - inicio
        return x >= 0 && x < duracion ? x : nil
    }
}

/// En la pista de cues: a los `t` segundos entra el cue, con su fundido.
public struct ClaveDeCue: Equatable, Sendable, Codable {
    public var t: Double
    public var cue: Int

    public init(t: Double, cue: Int) {
        (self.t, self.cue) = (t, cue)
    }
}

public enum AccionDeMarcador: Hashable, Sendable, Codable {
    /// No hace nada: solo marca un lugar.
    case seguir
    /// Se detiene ahí hasta el siguiente GO.
    case pausa
    /// Regresa al marcador anterior (o al principio) y sigue.
    case bucle
    /// Salta al marcador con ese id y sigue.
    case irA(Int)
}

public struct Marcador: Identifiable, Equatable, Sendable, Codable {
    public var id: Int
    public var t: Double
    public var nombre: String
    public var accion: AccionDeMarcador

    public init(id: Int, t: Double, nombre: String, accion: AccionDeMarcador = .seguir) {
        (self.id, self.t, self.nombre, self.accion) = (id, t, nombre, accion)
    }
}

public struct Timeline: Identifiable, Equatable, Sendable, Codable {
    public var id: Int
    public var nombre: String
    /// Al llegar al final se detiene. Para que se repita, un marcador de bucle al final.
    public var duracion = 60.0
    public var pistas: [Pista] = []
    /// La pista de cues, ordenada por tiempo.
    public private(set) var cues: [ClaveDeCue] = []
    public var marcadores: [Marcador] = []
    public var audios: [PistaDeAudio] = []
    private var siguiente = 1

    public init(id: Int, nombre: String) {
        (self.id, self.nombre) = (id, nombre)
    }

    /// Las timelines guardadas antes de un campo nuevo se siguen abriendo.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        nombre = try c.decode(String.self, forKey: .nombre)
        duracion = try c.decodeIfPresent(Double.self, forKey: .duracion) ?? 60
        pistas = try c.decodeIfPresent([Pista].self, forKey: .pistas) ?? []
        cues = try c.decodeIfPresent([ClaveDeCue].self, forKey: .cues) ?? []
        marcadores = try c.decodeIfPresent([Marcador].self, forKey: .marcadores) ?? []
        audios = try c.decodeIfPresent([PistaDeAudio].self, forKey: .audios) ?? []
        let usados = pistas.map(\.id) + marcadores.map(\.id) + audios.map(\.id)
        siguiente = try c.decodeIfPresent(Int.self, forKey: .siguiente) ?? ((usados.max() ?? 0) + 1)
    }

    // MARK: Reproducir

    /// Avanza `dt` segundos desde `t`, haciendo lo que digan los marcadores que cruza. Devuelve la posición
    /// nueva, si sigue reproduciendo y el último marcador que actuó. Un marcador justo en `t` no actúa: así,
    /// detenida en una pausa, el GO sigue adelante.
    public func avanzar(desde t: Double, _ dt: Double) -> (t: Double, sigue: Bool, marcador: Marcador?) {
        var (pos, resto) = (t, max(dt, 0))
        var actuo: Marcador?
        // Con bucles muy cortos y un dt grande, se corta aquí; la app avanza de a poco.
        for _ in 0..<100 {
            let cruzado = marcadores
                .filter { $0.accion != .seguir && $0.t > pos && $0.t <= pos + resto }
                .min { $0.t < $1.t }
            guard let m = cruzado else { break }
            resto -= m.t - pos
            pos = m.t
            actuo = m
            switch m.accion {
            case .seguir:
                break
            case .pausa:
                return (pos, false, m)
            case .bucle:
                pos = marcadores.filter { $0.t < m.t }.map(\.t).max() ?? 0
            case .irA(let id):
                if let destino = marcadores.first(where: { $0.id == id }) { pos = destino.t }
            }
        }
        pos += resto
        return pos >= duracion ? (duracion, false, actuo) : (pos, true, actuo)
    }

    /// Cómo se ve el mapeo en el segundo `t`. Primero los cues (con su fundido desde el cue anterior de la
    /// pista), luego las pistas de valores encima. Antes de la primera clave de cue, el mapeo queda como está.
    public func aplicar(a m: Mapeo, en t: Double, cues lista: [Cue]) -> Mapeo {
        var r = m
        if let i = cues.lastIndex(where: { $0.t <= t }), let cue = lista.first(where: { $0.id == cues[i].cue }) {
            var b = m
            cue.aplicar(a: &b)
            let k = cue.fundido > 0 ? (t - cues[i].t) / cue.fundido : 1
            if k < 1 {
                var a = m
                if i > 0, let antes = lista.first(where: { $0.id == cues[i - 1].cue }) { antes.aplicar(a: &a) }
                r = mapeoEnFundido(b, desde: Show.estados(a), k: k)
            } else {
                r = b
            }
        }
        let sinPistas = r
        // Un cue guardado antes de mover un control no trae su valor: la pista parte del que tiene el mapeo.
        func con(_ v: Double, _ k: Int, _ delCue: [Double]?, _ delMapeo: [Double]?) -> [Double]? {
            guard var x = delCue ?? delMapeo, x.indices.contains(k) else { return delCue }
            x[k] = v
            return x
        }
        for p in pistas where !p.silenciada {
            guard let v = p.valor(en: t), let i = r.indice(p.destino.capa) else { continue }
            let c = m.capa(p.destino.capa)
            switch p.destino {
            case .opacidad:
                r.capas[i].opacidad = min(max(v, 0), 1)
            case .parametro(_, let nombre, let k):
                r.capas[i].parametros[nombre] = con(v, k, r.capas[i].parametros[nombre], c?.parametros[nombre])
            case .efecto(_, let nombre, let k):
                r.capas[i].parametrosDelEfecto[nombre] =
                    con(v, k, r.capas[i].parametrosDelEfecto[nombre], c?.parametrosDelEfecto[nombre])
            }
        }
        r.igualarVinculadas(desde: sinPistas)
        return r
    }

    // MARK: Editar

    public func indice(pista id: Int) -> Int? {
        pistas.firstIndex { $0.id == id }
    }

    /// Para grabar: pone el valor en la pista de ese destino (la crea si no hay) a los `t` segundos.
    public mutating func grabar(_ destino: Destino, _ valor: Double, en t: Double, interpolacion: Interpolacion = .lineal) {
        let i: Int
        if let j = pistas.firstIndex(where: { $0.destino == destino }) {
            i = j
        } else {
            pistas.append(Pista(id: nuevoId(), destino: destino))
            i = pistas.count - 1
        }
        pistas[i].poner(Keyframe(t: t, valor: valor, interpolacion: interpolacion))
    }

    /// Pone un cue a los `t` segundos; si ya había una clave ahí, la cambia.
    public mutating func ponerCue(_ cue: Int, en t: Double) {
        if let i = cues.firstIndex(where: { abs($0.t - t) < 1.0 / 30 }) {
            cues[i].cue = cue
            return
        }
        cues.insert(ClaveDeCue(t: t, cue: cue), at: cues.firstIndex { $0.t > t } ?? cues.count)
    }

    /// Cambia una clave de cue (moverla de tiempo la reacomoda) y devuelve dónde quedó.
    @discardableResult
    public mutating func cambiarCue(_ i: Int, _ cambio: (inout ClaveDeCue) -> Void) -> Int {
        guard cues.indices.contains(i) else { return i }
        var c = cues.remove(at: i)
        cambio(&c)
        c.t = max(c.t, 0)
        let j = cues.firstIndex { $0.t > c.t } ?? cues.count
        cues.insert(c, at: j)
        return j
    }

    public mutating func quitarCue(_ i: Int) {
        guard cues.indices.contains(i) else { return }
        cues.remove(at: i)
    }

    /// Cuando se borra un cue del show, se va de la pista.
    public mutating func olvidarCue(_ id: Int) {
        cues.removeAll { $0.cue == id }
    }

    /// Pone un archivo de audio que empieza a los `t` segundos y da su id. Si la timeline es más corta que el
    /// audio, se alarga para que quepa.
    @discardableResult
    public mutating func agregarAudio(_ archivo: String, duracion: Double, en t: Double) -> Int {
        let id = nuevoId()
        audios.append(PistaDeAudio(id: id, archivo: archivo, inicio: t, duracion: duracion))
        self.duracion = max(self.duracion, (t + duracion).rounded(.up))
        return id
    }

    @discardableResult
    public mutating func agregarMarcador(en t: Double, accion: AccionDeMarcador = .seguir) -> Int {
        let id = nuevoId()
        marcadores.append(Marcador(id: id, t: t, nombre: "Marker \(marcadores.count + 1)", accion: accion))
        return id
    }

    /// Un marcador borrado deja de ser destino de los saltos que apuntaban a él.
    public mutating func borrarMarcador(_ id: Int) {
        marcadores.removeAll { $0.id == id }
        for i in marcadores.indices where marcadores[i].accion == .irA(id) {
            marcadores[i].accion = .seguir
        }
    }

    private mutating func nuevoId() -> Int {
        defer { siguiente += 1 }
        return siguiente
    }
}

private func cubica(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ s: Double) -> Double {
    let u = 1 - s
    return u * u * u * a + 3 * u * u * s * b + 3 * u * s * s * c + s * s * s * d
}
