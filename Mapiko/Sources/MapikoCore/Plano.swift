// Don't Distort: el contenido se pone plano sobre la pared, sin seguir las esquinas de la superficie, que solo sirve
// de ventana. Así un cuadrito se ve como cuadrito aunque las esquinas estén puestas a ojo. Lo único que lo puede
// deformar es un proyector inclinado, y eso se corrige una sola vez para toda la pared (`Pared`).
import Foundation

/// Cómo pega el proyector en la pared. De fábrica, de frente.
public struct Pared: Codable, Equatable, Sendable {
    /// Grados que el proyector está volteado hacia un lado y hacia arriba o abajo.
    public var lados = 0.0
    public var altura = 0.0
    /// Cuánto se ensancha (más de 1) o se angosta lo proyectado.
    public var ancho = 1.0
    /// Grados que la imagen está ladeada.
    public var nivel = 0.0

    /// Hasta dónde llegan los dos ángulos: más allá, la orilla del lienzo se iría al infinito.
    public static let maximo = 40.0

    public init(lados: Double = 0, altura: Double = 0, ancho: Double = 1, nivel: Double = 0) {
        (self.lados, self.altura, self.ancho, self.nivel) = (lados, altura, ancho, nivel)
    }

    /// De un pixel del lienzo a su lugar en la pared, en pixeles vistos de frente: una matriz de 3×3 por renglones.
    /// El centro del lienzo cae en (0, 0).
    public func matriz(_ lienzo: Punto) -> [Double] {
        let r = Double.pi / 180
        let limite = Self.maximo
        let (a, b, g) = (min(max(lados, -limite), limite) * r, min(max(altura, -limite), limite) * r, -nivel * r)
        // Lejos a dos anchos de imagen, lo normal en un proyector de casa. Si es otro, lo compensa `ancho`.
        let f = 2 * max(lienzo.x, 1)
        // El rayo de cada pixel, girado hacia los lados y luego hacia arriba.
        let girada = [[cos(a), 0, f * sin(a)],
                      [-sin(a) * sin(b), cos(b), f * cos(a) * sin(b)],
                      [-sin(a) * cos(b) / f, -sin(b) / f, cos(a) * cos(b)]]
        let w = max(ancho, 0.1)
        let nivelada = [girada[0].indices.map { w * (cos(g) * girada[0][$0]) - sin(g) * girada[1][$0] },
                        girada[0].indices.map { w * (sin(g) * girada[0][$0]) + cos(g) * girada[1][$0] },
                        girada[2]]
        // Primero, el centro del lienzo a (0, 0).
        return nivelada.flatMap { [$0[0], $0[1], $0[2] - $0[0] * lienzo.x / 2 - $0[1] * lienzo.y / 2] }
    }
}

private func aplicar(_ m: [Double], _ p: Punto) -> Punto {
    let w = m[6] * p.x + m[7] * p.y + m[8]
    return Punto((m[0] * p.x + m[1] * p.y + m[2]) / w, (m[3] * p.x + m[4] * p.y + m[5]) / w)
}

/// El rectángulo de la pared que encierra una superficie (o varias juntas), derecho con ella: ahí va el contenido.
public struct CajaPlana: Equatable, Sendable {
    /// Ancho y alto, en pixeles vistos de frente.
    public let tamano: Punto
    private let origen: Punto
    /// Hacia dónde van la derecha y el abajo del contenido.
    private let ex, ey: Punto
    private let pared: [Double]

    /// `nil` si no encierra nada. Con una sola superficie, el contenido gira con ella; si está casi derecha (las
    /// esquinas puestas a ojo) queda derecho. Con varias va siempre derecho.
    public init?(_ superficies: [Superficie], pared: Pared, lienzo: Punto) {
        let m = pared.matriz(lienzo)
        self.pared = m
        var (x, y) = (Punto(1, 0), Punto(0, 1))
        if superficies.count == 1, let s = superficies.first, let d = s.derecha(m) {
            var a = atan2(d.x.y, d.x.x)
            let cuarto = Double.pi / 2
            let recto = (a / cuarto).rounded() * cuarto
            if abs(a - recto) < 8 * .pi / 180 { a = recto }
            x = Punto(cos(a), sin(a))
            y = d.volteada ? Punto(sin(a), -cos(a)) : Punto(-sin(a), cos(a))
        }
        (ex, ey) = (x, y)
        var (lo, hi) = (Punto(.infinity, .infinity), Punto(-.infinity, -.infinity))
        for p in superficies.flatMap({ $0.contorno() }) {
            let q = aplicar(m, p)
            let r = Punto((q * x).sum(), (q * y).sum())
            (lo, hi) = (pointwiseMin(lo, r), pointwiseMax(hi, r))
        }
        (origen, tamano) = (lo, hi - lo)
        guard tamano.x > 1e-6, tamano.y > 1e-6, tamano.x.isFinite, tamano.y.isFinite else { return nil }
    }

    /// De un pixel del lienzo a (s, t) del contenido, que mide `contenido` de ancho entre alto: una matriz de 3×3
    /// por renglones. El contenido llena la caja sin deformarse, con el zoom, el corrimiento y el giro de `a`.
    public func matriz(_ a: Acomodo, contenido: Double) -> [Double] {
        let k = matrizDeAcomodo(a, forma: tamano.x / tamano.y, contenido: contenido)
        // (u, v) de la caja: lo que avanza hacia ex y hacia ey desde el origen.
        let u = (0..<3).map { (ex.x * pared[$0] + ex.y * pared[3 + $0] - origen.x * pared[6 + $0]) / tamano.x }
        let v = (0..<3).map { (ey.x * pared[$0] + ey.y * pared[3 + $0] - origen.y * pared[6 + $0]) / tamano.y }
        return (0..<3).map { k[0] * u[$0] + k[1] * v[$0] + k[2] * pared[6 + $0] }
            + (0..<3).map { k[3] * u[$0] + k[4] * v[$0] + k[5] * pared[6 + $0] }
            + pared[6...8]
    }

    /// Cuánto se corre el contenido cuando el dedo va de `p` a `q`, en pixeles de la pared hacia su derecha y su abajo.
    func avance(de p: Punto, a q: Punto) -> Punto {
        let d = aplicar(pared, q) - aplicar(pared, p)
        return Punto((d * ex).sum(), (d * ey).sum())
    }
}

extension Superficie {
    /// Hacia dónde va la derecha de su contenido en la pared, y si está volteada como en un espejo.
    fileprivate func derecha(_ m: [Double]) -> (x: Punto, volteada: Bool)? {
        let q = pts.map { aplicar(m, $0) }
        func unidad(_ v: Punto) -> Punto {
            let l = ((v * v).sum()).squareRoot()
            return l > 1e-9 ? v / l : Punto(0, 0)
        }
        let r: (x: Punto, y: Punto)
        switch forma {
        case .cuadro where q.count == 4, .circulo where q.count == 4:
            r = (unidad(q[1] - q[0]) + unidad(q[2] - q[3]), unidad(q[3] - q[0]) + unidad(q[2] - q[1]))
        case .triangulo where q.count == 3:
            r = (q[1] - q[2], (q[1] + q[2]) / 2 - q[0])
        case .linea where q.count == 2:
            let d = q[1] - q[0]
            r = (d, Punto(-d.y, d.x))
        default:
            return nil
        }
        guard (r.x * r.x).sum() > 1e-12 else { return nil }
        return (r.x, r.x.x * r.y.y - r.x.y * r.y.x < 0)
    }
}

extension Contenido {
    /// Lo que se puede llenar, correr, girar y poner plano dentro de la superficie.
    public var seAcomoda: Bool {
        switch self {
        case .imagen, .video, .shader, .pintura, .generador: true
        case .nada, .alineacion, .blanco: false
        }
    }
}

extension CapaDeMapeo {
    /// Con Don't Distort: el contenido va plano sobre la pared.
    public var plana: Bool { acomodo?.ajuste == .plano }
}

extension Mapeo {
    /// Las que se acomodan juntas: con One Picture, todas las de su imagen; si no, solo ella.
    public func acomodadasCon(_ id: Int) -> [Int] {
        guard let g = capa(id)?.zonaUnida else { return capa(id) == nil ? [] : [id] }
        return capas.filter { $0.zonaUnida == g }.map(\.id)
    }

    /// La caja donde va plano el contenido de una superficie: la suya, o la de todas las de su One Picture.
    public func cajaPlana(_ id: Int, pared: Pared) -> CajaPlana? {
        guard let c = capa(id) else { return nil }
        guard let g = c.zonaUnida else { return CajaPlana([c.superficie], pared: pared, lienzo: lienzo) }
        let juntas = capas.filter { $0.zonaUnida == g && !$0.oculta && $0.superficie.forma != .mascara }.map(\.superficie)
        // Siempre derecho, aunque quede una sola a la vista.
        return CajaPlana(juntas.count == 1 ? juntas + juntas : juntas, pared: pared, lienzo: lienzo)
    }

    /// Don't Distort en varias superficies (y en las de su One Picture): lo pone o lo quita sin tocar zoom ni lugar.
    public mutating func aplanar(_ ids: [Int], _ si: Bool) {
        for id in Set(ids.flatMap(acomodadasCon)) {
            guard let i = indice(id), capas[i].superficie.forma != .mascara, capas[i].plana != si else { continue }
            var a = capas[i].acomodo ?? Acomodo()
            a.ajuste = si ? .plano : .estirar
            capas[i].acomodo = a == Acomodo() ? nil : a
        }
    }

    /// Mover el contenido con los dedos, sin mover la superficie (una One Picture pasa a Don't Distort, que es como se
    /// puede mover entera): desde como estaba en `antes`, se corre lo que va
    /// de `p` a `q` en el lienzo, gira (radianes) y crece. Sirve también en una superficie con candado.
    public mutating func moverContenido(_ ids: [Int], antes: Mapeo, de p: Punto, a q: Punto, giro: Double = 0,
                                        escala: Double = 1, pared: Pared) {
        for id in Set(ids.flatMap(antes.acomodadasCon)) {
            guard let i = indice(id), let c = antes.capa(id), c.superficie.forma != .mascara,
                  let caja = antes.cajaPlana(id, pared: pared) else { continue }
            var a = c.acomodo ?? Acomodo()
            if c.zonaUnida != nil { a.ajuste = .plano }
            let n = a.ajuste == .plano ? caja.tamano : c.superficie.tamanoNatural
            guard n.x > 0, n.y > 0 else { continue }
            let d = caja.avance(de: p, a: q) / n
            a.x = min(max(a.x + d.x, -2), 2)
            a.y = min(max(a.y + d.y, -2), 2)
            a.zoom = min(max(a.zoom * escala, 0.25), 4)
            var g = (a.giro + giro * 180 / .pi).truncatingRemainder(dividingBy: 360)
            if g > 180 { g -= 360 } else if g < -180 { g += 360 }
            a.giro = g
            capas[i].acomodo = a == Acomodo() ? nil : a
        }
    }
}

// MARK: El lienzo de Live Paint

extension Mapeo {
    /// Un cuadro nuevo encima de todo, al centro y con la forma del lienzo (ocupa 80 %): hay dónde pintar y luego se
    /// acomoda como cualquier superficie. El contenido entra sin deformarse aunque se le muevan las esquinas.
    @discardableResult
    public mutating func nuevoLienzo(_ contenido: Contenido, nombre: String) -> Int {
        let id = nueva(.cuadro, contenido: contenido)
        let i = capas.count - 1
        capas[i].nombre = nombre
        capas[i].superficie = Superficie(forma: .cuadro, pts: Self.cuadro(centro: lienzo / 2, tamano: lienzo * 0.8))
        capas[i].acomodo = Acomodo(ajuste: .plano)
        return id
    }

    /// Las superficies que muestran `contenido` crecen a la forma `nuevo` (ancho entre alto) sin que lo ya pintado
    /// cambie de lugar ni de tamaño: el lienzo solo gana espacio alrededor. `viejo` es la forma que tenía.
    public mutating func crecerLienzo(de contenido: Contenido, viejo: Double, a nuevo: Double) {
        for i in capas.indices where capas[i].contenido == contenido {
            capas[i].acomodo = Acomodo(ajuste: .plano)
            guard capas[i].superficie.forma == .cuadro else { continue }
            let p = capas[i].superficie.pts
            let (x, y) = (p.map(\.x), p.map(\.y))
            guard let x0 = x.min(), let x1 = x.max(), let y0 = y.min(), let y1 = y.max() else { continue }
            let t = nuevo >= viejo ? Punto((y1 - y0) * nuevo, y1 - y0) : Punto(x1 - x0, (x1 - x0) / nuevo)
            capas[i].superficie = Superficie(forma: .cuadro, pts: Self.cuadro(centro: Punto(x0 + x1, y0 + y1) / 2, tamano: t))
        }
    }

    private static func cuadro(centro c: Punto, tamano t: Punto) -> [Punto] {
        [Punto(-0.5, -0.5), Punto(0.5, -0.5), Punto(0.5, 0.5), Punto(-0.5, 0.5)].map { c + $0 * t }
    }
}
