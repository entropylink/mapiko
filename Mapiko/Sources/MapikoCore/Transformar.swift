// Girar y escalar una superficie entera, y acomodar su contenido dentro de ella (llenar, caber o estirar, con
// zoom, corrimiento y giro) sin que se deforme.
import Foundation

/// Cómo entra el contenido en la superficie.
public enum Ajuste: String, Codable, CaseIterable, Sendable {
    /// Toda la superficie, aunque se deforme (lo de siempre).
    case estirar
    /// La llena sin deformarse; lo que sobra se corta.
    case llenar
    /// Se ve entero sin deformarse; lo que falta queda vacío.
    case caber
    /// Plano sobre la pared, sin seguir las esquinas: la superficie solo es una ventana (ver Plano.swift).
    case plano
}

/// El contenido dentro de su superficie. Sin acomodo (o con el de fábrica) se ve como siempre.
public struct Acomodo: Codable, Equatable, Sendable {
    public var ajuste: Ajuste = .estirar
    /// Más de 1 acerca.
    public var zoom = 1.0
    /// Cuánto se corre, en fracciones del ancho y del alto de la superficie (derecha y abajo positivos).
    public var x = 0.0
    public var y = 0.0
    /// Grados, en el sentido de las manecillas.
    public var giro = 0.0

    public init(ajuste: Ajuste = .estirar, zoom: Double = 1, x: Double = 0, y: Double = 0, giro: Double = 0) {
        (self.ajuste, self.zoom, self.x, self.y, self.giro) = (ajuste, zoom, x, y, giro)
    }
}

/// De (u, v) de la superficie a (s, t) del contenido: s = m[0]·u + m[1]·v + m[2], t = m[3]·u + m[4]·v + m[5].
/// `forma` y `contenido` son sus proporciones (ancho / alto).
public func matrizDeAcomodo(_ a: Acomodo, forma: Double, contenido: Double) -> [Double] {
    let fs = forma > 0 && forma.isFinite ? forma : 1
    let fc = contenido > 0 && contenido.isFinite ? contenido : fs
    // En unidades del alto de la superficie: el contenido mide (ancho, alto).
    let alto: Double = switch a.ajuste {
    case .estirar: 1
    case .llenar, .plano: max(1, fs / fc)
    case .caber: min(1, fs / fc)
    }
    let ancho = a.ajuste == .estirar ? fs : fc * alto
    // Para que el contenido gire θ, cada punto busca su color girado -θ.
    let th = -a.giro * Double.pi / 180
    let z = max(a.zoom, 0.01)
    let (c, s) = (cos(th) / z, sin(th) / z)
    // q = R·(D·(uv - ½) - o), con D = diag(fs, 1) y o el corrimiento; (s, t) = q / (ancho, alto) + ½.
    let o = (a.x * fs, a.y)
    let m00 = c * fs / ancho, m01 = -s / ancho
    let m10 = s * fs / alto, m11 = c / alto
    let px = -fs / 2 - o.0, py = -0.5 - o.1
    let tx = (c * px - s * py) / ancho + 0.5
    let ty = (s * px + c * py) / alto + 0.5
    return [m00, m01, tx, m10, m11, ty]
}

private func largo(_ d: Punto) -> Double { ((d * d).sum()).squareRoot() }

extension Superficie {
    /// Ancho y alto de la superficie misma, no del cuadro que la encierra: una superficie girada mide lo mismo.
    public var tamanoNatural: Punto {
        switch forma {
        case .cuadro where pts.count == 4, .circulo where pts.count == 4:
            let w = (largo(pts[1] - pts[0]) + largo(pts[2] - pts[3])) / 2
            let h = (largo(pts[3] - pts[0]) + largo(pts[2] - pts[1])) / 2
            return Punto(w, h)
        case .triangulo where pts.count == 3:
            // La punta es pts[0] y la base va de pts[1] a pts[2].
            let base = pts[2] - pts[1]
            let b = largo(base)
            guard b > 0 else { return Punto(0, 0) }
            let a = pts[0] - pts[1]
            return Punto(b, abs(a.x * base.y - a.y * base.x) / b)
        case .linea where pts.count == 2:
            return Punto(largo(pts[1] - pts[0]), grosor ?? 10)
        default:
            let xs = pts.map(\.x), ys = pts.map(\.y)
            return Punto((xs.max() ?? 0) - (xs.min() ?? 0), (ys.max() ?? 0) - (ys.min() ?? 0))
        }
    }

    /// El promedio de sus puntos: alrededor de él gira y crece.
    public var centro: Punto {
        guard !pts.isEmpty else { return Punto(0, 0) }
        return pts.reduce(Punto(0, 0), +) / Double(pts.count)
    }

    /// Dónde van la manija de girar (arriba, al centro) y la de escalar (abajo a la derecha), a `separacion`
    /// del cuadro que encierra la superficie.
    public func manijas(separacion d: Double) -> (girar: Punto, escalar: Punto) {
        let c = contorno()
        let xs = c.map(\.x), ys = c.map(\.y)
        let (x0, x1, y0, y1) = (xs.min() ?? 0, xs.max() ?? 0, ys.min() ?? 0, ys.max() ?? 0)
        return (Punto((x0 + x1) / 2, y0 - d), Punto(x1 + d * 0.7, y1 + d * 0.7))
    }

    /// La misma superficie girada `giro` radianes (manecillas, con y hacia abajo) y escalada `escala` veces
    /// alrededor de `centro`. Las asas y la malla giran y crecen con ella.
    public func transformada(giro: Double, escala f: Double, centro o: Punto) -> Superficie {
        let (c, s) = (cos(giro) * f, sin(giro) * f)
        func vector(_ v: Punto) -> Punto { Punto(c * v.x - s * v.y, s * v.x + c * v.y) }
        func punto(_ p: Punto) -> Punto { o + vector(p - o) }
        var r = self
        r.pts = pts.map(punto)
        r.nodos = nodos?.map { lado in lado.map { Nodo(punto($0.p), asa: $0.asa.map(vector)) } }
        r.asas = asas?.map { $0.map(vector) }
        r.grosor = grosor.map { $0 * f }
        if var m = malla {
            m.off = m.off.map(vector)
            r.malla = m
        }
        return r
    }
}

extension Superficie {
    /// Scale to Screen: la misma superficie estirada para que lo que la encierra sea el lienzo entero. Un cuadro
    /// queda con sus cuatro esquinas en las de la pantalla, aunque estuviera en perspectiva o girado; las demás
    /// formas se estiran a lo ancho y a lo alto. Sus puntos agregados, asas y malla se estiran con ella.
    public func aPantalla(_ lienzo: Punto) -> Superficie {
        let xs = pts.map(\.x), ys = pts.map(\.y)
        guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max(),
              x1 - x0 > 1e-6, y1 - y0 > 1e-6 else { return self }
        let f = Punto(lienzo.x / (x1 - x0), lienzo.y / (y1 - y0))
        let o = Punto(x0, y0)
        func punto(_ p: Punto) -> Punto { (p - o) * f }
        var r = self
        r.pts = pts.map(punto)
        r.nodos = nodos?.map { lado in lado.map { Nodo(punto($0.p), asa: $0.asa.map { $0 * f }) } }
        r.asas = asas?.map { $0.map { $0 * f } }
        if var m = malla {
            m.off = m.off.map { $0 * f }
            r.malla = m
        }
        // Las esquinas van arriba a la izquierda, arriba a la derecha, abajo a la derecha y abajo a la izquierda.
        if forma == .cuadro, pts.count == 4 {
            r.pts = [Punto(0, 0), Punto(lienzo.x, 0), lienzo, Punto(0, lienzo.y)]
        }
        return r
    }
}

/// Cuánto gira la manija al pasar de `a` a `b` (relativos al centro), en radianes. Cerca de un múltiplo de 15°
/// se queda en él: así es fácil dejar una superficie derecha.
public func giroDeManija(_ a: Punto, _ b: Punto) -> Double {
    var giro = atan2(a.x * b.y - a.y * b.x, (a * b).sum())
    let paso = Double.pi / 12
    if abs(giro - (giro / paso).rounded() * paso) < 0.035 { giro = (giro / paso).rounded() * paso }
    return giro
}
