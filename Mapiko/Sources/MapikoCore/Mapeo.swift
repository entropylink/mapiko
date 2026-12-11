// El mapeo completo: varias superficies en orden, con su contenido, y las reglas del editor
// (qué toca un dedo, cómo se arrastra una esquina soldada, deshacer). Es el port de prototipo/app.js,
// sin nada de interfaz, para probarlo en Windows.

/// Lo que lleva una superficie. Los archivos se nombran por su nombre dentro de la carpeta de medios.
public enum Contenido: Equatable, Hashable, Sendable, Codable {
    case alineacion
    case blanco
    case imagen(String)
    case video(String)
}

public struct CapaDeMapeo: Identifiable, Equatable, Sendable, Codable {
    public var id: Int
    public var nombre: String
    public var superficie: Superficie
    public var contenido: Contenido
    public var oculta = false
    public var bloqueada = false
    /// Borde difuminado, en fracción del contenido (0 = borde duro, 0.25 = un cuarto hacia adentro).
    public var difuminado = 0.0

    public init(id: Int, nombre: String, superficie: Superficie, contenido: Contenido = .alineacion) {
        (self.id, self.nombre, self.superficie, self.contenido) = (id, nombre, superficie, contenido)
    }
}

/// Un punto que se puede arrastrar: una esquina, o un punto (i, j) de la malla de ajuste.
public enum PuntoDeControl: Equatable, Hashable, Sendable, Codable {
    case esquina(Int)
    case malla(Int, Int)
}

/// Lo que tocó el dedo: una superficie y, si cayó sobre uno, un punto suyo. Sin punto, se mueve entera.
public struct Toque: Equatable, Hashable, Sendable, Codable {
    public var id: Int
    public var punto: PuntoDeControl?

    public init(_ id: Int, _ punto: PuntoDeControl? = nil) {
        (self.id, self.punto) = (id, punto)
    }
}

public struct Esquina: Equatable, Hashable, Sendable, Codable {
    public var id: Int
    public var k: Int

    public init(_ id: Int, _ k: Int) {
        (self.id, self.k) = (id, k)
    }
}

/// Tamaños de malla que ofrece el editor (0 = sin malla), los mismos del prototipo.
public let tamanosDeMalla = [0, 3, 4, 5, 6, 8]

public struct Mapeo: Equatable, Sendable, Codable {
    /// Tamaño en pixeles del proyector al que se refieren las coordenadas.
    public private(set) var lienzo: Punto
    /// De abajo hacia arriba: la última se dibuja encima.
    public var capas: [CapaDeMapeo] = []
    /// Esquinas que caen juntas se mueven juntas, y al soltar una cerca de otra se pega.
    public var soldar = true
    private var siguiente = 1

    public init(lienzo: Punto) {
        self.lienzo = lienzo
    }

    public func indice(_ id: Int) -> Int? {
        capas.firstIndex { $0.id == id }
    }

    public func capa(_ id: Int) -> CapaDeMapeo? {
        indice(id).map { capas[$0] }
    }

    /// Agrega una superficie nueva encima de todas, escalonada para que no caiga sobre la anterior.
    @discardableResult
    public mutating func nueva(_ forma: Forma, contenido: Contenido = .alineacion) -> Int {
        let (w, h) = (lienzo.x, lienzo.y)
        let n = Double(capas.count % 5)
        let (cx, cy) = (w / 2 + (n - 2) * 50 * w / 1920, h / 2 + (n - 2) * 40 * h / 1080)
        let b = h * 0.18
        let a = forma == .circulo ? b : w * 0.14
        let pts: [Punto] = forma == .triangulo
            ? [Punto(cx, cy - b), Punto(cx + a, cy + b), Punto(cx - a, cy + b)]
            : [Punto(cx - a, cy - b), Punto(cx + a, cy - b), Punto(cx + a, cy + b), Punto(cx - a, cy + b)]
        let nombres: [Forma: String] = [.cuadro: "Cuadro", .triangulo: "Triángulo", .circulo: "Círculo"]
        let id = siguiente
        siguiente += 1
        capas.append(CapaDeMapeo(id: id, nombre: "\(nombres[forma] ?? "Superficie") \(id)",
                                 superficie: Superficie(forma: forma, pts: pts), contenido: contenido))
        return id
    }

    /// Copia justo encima de la original, desplazada 40 pixeles y sin candado.
    @discardableResult
    public mutating func duplicar(_ id: Int) -> Int? {
        guard let i = indice(id) else { return nil }
        var c = capas[i]
        c.id = siguiente
        siguiente += 1
        c.nombre += " copia"
        c.bloqueada = false
        c.superficie.pts = c.superficie.pts.map { $0 + Punto(40, 40) }
        capas.insert(c, at: i + 1)
        return c.id
    }

    public mutating func borrar(_ id: Int) {
        capas.removeAll { $0.id == id }
    }

    /// Sube (+1) o baja (-1) una superficie en el orden de dibujo.
    public mutating func mover(_ id: Int, _ dir: Int) {
        guard let i = indice(id) else { return }
        let j = i + dir
        guard capas.indices.contains(j) else { return }
        capas.swapAt(i, j)
    }

    /// Cambia la malla de ajuste a n×n (0 la quita). Los triángulos no llevan malla.
    public mutating func cambiarMalla(_ id: Int, a n: Int) {
        guard let i = indice(id), capas[i].superficie.forma != .triangulo else { return }
        capas[i].superficie.malla = n >= 2 ? Malla(nx: n, ny: n) : nil
    }

    /// Al conectar un proyector de otra resolución, todo se escala para quedar en el mismo lugar.
    public mutating func escalar(a nuevo: Punto) {
        guard nuevo.x > 0, nuevo.y > 0, nuevo != lienzo else { return }
        let (fx, fy) = (nuevo.x / lienzo.x, nuevo.y / lienzo.y)
        for i in capas.indices { capas[i].superficie.escalar(fx, fy) }
        lienzo = nuevo
    }

    /// Qué toca un dedo en `p`. Primero los puntos de la superficie elegida (esquinas y malla), luego las
    /// esquinas de las demás de arriba hacia abajo, y al final el interior de la de más arriba.
    public func tocar(_ p: Punto, radio: Double, elegida: Int? = nil) -> Toque? {
        let visibles = capas.reversed().filter { !$0.oculta }
        if let id = elegida, let c = visibles.first(where: { $0.id == id }) {
            if let k = masCercano(p, c.superficie.pts, radio) { return Toque(id, .esquina(k)) }
            if let m = c.superficie.malla {
                var puntos: [Punto] = [], ij: [(Int, Int)] = []
                for j in 0..<m.ny {
                    for i in 0..<m.nx {
                        puntos.append(c.superficie.posMalla(i, j))
                        ij.append((i, j))
                    }
                }
                if let n = masCercano(p, puntos, radio) { return Toque(id, .malla(ij[n].0, ij[n].1)) }
            }
        }
        for c in visibles {
            if let k = masCercano(p, c.superficie.pts, radio) { return Toque(c.id, .esquina(k)) }
        }
        for c in visibles where dentro(p, c.superficie.contorno()) {
            return Toque(c.id)
        }
        return nil
    }

    /// Esquinas de otras superficies visibles que están en el mismo lugar que esta (soldadas).
    public func socios(_ id: Int, _ k: Int) -> [Esquina] {
        guard let c = capa(id), c.superficie.pts.indices.contains(k) else { return [] }
        let p = c.superficie.pts[k]
        var out: [Esquina] = []
        for o in capas where o.id != id && !o.oculta {
            for (i, q) in o.superficie.pts.enumerated() where ((q - p) * (q - p)).sum() < 0.25 {
                out.append(Esquina(o.id, i))
            }
        }
        return out
    }

    /// Esquinas de las demás superficies visibles, menos las que se mueven junto con esta.
    public func esquinasAjenas(_ id: Int, sin excluir: [Esquina]) -> [Punto] {
        var out: [Punto] = []
        for o in capas where o.id != id && !o.oculta {
            for (i, q) in o.superficie.pts.enumerated() where !excluir.contains(Esquina(o.id, i)) {
                out.append(q)
            }
        }
        return out
    }
}

private func masCercano(_ p: Punto, _ puntos: [Punto], _ radio: Double) -> Int? {
    var mejor: Int?
    var dMejor = radio * radio
    for (i, q) in puntos.enumerated() {
        let d = ((q - p) * (q - p)).sum()
        if d <= dMejor { (dMejor, mejor) = (d, i) }
    }
    return mejor
}

/// Un arrastre en curso. Guarda la superficie como estaba al empezar y aplica el desplazamiento total,
/// así que no acumula error. Una esquina soldada arrastra a sus socias; con imán, se pega a la esquina
/// ajena más cercana.
public struct Arrastre: Sendable {
    public let toque: Toque
    private let original: Superficie
    private let socios: [Esquina]

    /// `nil` si la superficie no existe o tiene candado.
    public init?(_ mapeo: Mapeo, _ toque: Toque) {
        guard let c = mapeo.capa(toque.id), !c.bloqueada else { return nil }
        self.toque = toque
        original = c.superficie
        if mapeo.soldar, case .esquina(let k) = toque.punto {
            socios = mapeo.socios(toque.id, k)
        } else {
            socios = []
        }
    }

    public func aplicar(_ d: Punto, en m: inout Mapeo, iman: Double = 0) {
        guard let i = m.indice(toque.id) else { return }
        switch toque.punto {
        case nil:
            m.capas[i].superficie.pts = original.pts.map { $0 + d }
        case .esquina(let k):
            guard original.pts.indices.contains(k) else { return }
            var q = original.pts[k] + d
            if m.soldar, iman > 0, let pegado = imantar(q, m.esquinasAjenas(toque.id, sin: socios), radio: iman) {
                q = pegado
            }
            m.capas[i].superficie.pts[k] = q
            for s in socios {
                if let j = m.indice(s.id) { m.capas[j].superficie.pts[s.k] = q }
            }
        case .malla(let a, let b):
            guard var malla = original.malla, a < malla.nx, b < malla.ny else { return }
            malla.off[b * malla.nx + a] += d
            m.capas[i].superficie.malla = malla
        }
    }
}

/// Deshacer y rehacer: guarda estados completos (un mapeo pesa unos cuantos KB), hasta 60 pasos.
public struct Historial<Estado: Equatable & Sendable>: Sendable {
    private var pasado: [Estado] = []
    private var futuro: [Estado] = []
    public let limite: Int

    public init(limite: Int = 60) {
        self.limite = limite
    }

    public var puedeDeshacer: Bool { !pasado.isEmpty }
    public var puedeRehacer: Bool { !futuro.isEmpty }

    /// Guarda cómo estaba todo antes de un cambio. Un cambio nuevo borra lo que se podía rehacer.
    public mutating func registrar(_ antes: Estado) {
        if pasado.last == antes { return }
        pasado.append(antes)
        if pasado.count > limite { pasado.removeFirst() }
        futuro.removeAll()
    }

    public mutating func deshacer(_ actual: Estado) -> Estado? {
        guard let e = pasado.popLast() else { return nil }
        futuro.append(actual)
        return e
    }

    public mutating func rehacer(_ actual: Estado) -> Estado? {
        guard let e = futuro.popLast() else { return nil }
        pasado.append(actual)
        return e
    }
}
