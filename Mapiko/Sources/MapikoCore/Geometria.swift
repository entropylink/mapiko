// Matemáticas del mapeo. Solo la biblioteca estándar: compila igual en Windows y en iPad.
// Coordenadas en pixeles del proyector. Esquinas en orden: arriba-izq, arriba-der, abajo-der, abajo-izq.
// Es el port de prototipo/geometria.js; las pruebas son las mismas.

public typealias Punto = SIMD2<Double>

/// Homografía del cuadrado unitario a un cuadrilátero (Heckbert).
public struct Homografia: Equatable, Sendable {
    public let a, b, c, d, e, f, g, h: Double

    /// `nil` si el cuadrilátero no tiene una perspectiva válida (cóncavo, cruzado o aplastado).
    public init?(_ q: [Punto]) {
        precondition(q.count == 4, "una homografía necesita cuatro esquinas")
        let (p0, p1, p2, p3) = (q[0], q[1], q[2], q[3])
        let d1 = p1 - p2, d2 = p3 - p2, d3 = p0 - p1 + p2 - p3
        var g = 0.0, h = 0.0
        if abs(d3.x) > 1e-9 || abs(d3.y) > 1e-9 {
            let det = d1.x * d2.y - d2.x * d1.y
            if abs(det) < 1e-9 { return nil }
            g = (d3.x * d2.y - d2.x * d3.y) / det
            h = (d1.x * d3.y - d3.x * d1.y) / det
        }
        // w es lineal en (u, v): si es positivo en las cuatro esquinas, lo es en todo el cuadro.
        if 1 + g <= 1e-6 || 1 + h <= 1e-6 || 1 + g + h <= 1e-6 { return nil }
        if abs(area(q)) < 1e-6 { return nil }
        (a, b, c) = (p1.x - p0.x + g * p1.x, p3.x - p0.x + h * p3.x, p0.x)
        (d, e, f) = (p1.y - p0.y + g * p1.y, p3.y - p0.y + h * p3.y, p0.y)
        (self.g, self.h) = (g, h)
    }

    public func aplicar(_ u: Double, _ v: Double) -> Punto {
        let w = g * u + h * v + 1
        return Punto((a * u + b * v + c) / w, (d * u + e * v + f) / w)
    }
}

public func bilineal(_ q: [Punto], _ u: Double, _ v: Double) -> Punto {
    (1 - v) * ((1 - u) * q[0] + u * q[1]) + v * ((1 - u) * q[3] + u * q[2])
}

/// Perspectiva si el cuadrilátero la admite; si no (por ejemplo, cóncavo), bilineal para no romper la imagen.
public func mapear(_ q: [Punto], _ u: Double, _ v: Double, con h: Homografia?) -> Punto {
    h?.aplicar(u, v) ?? bilineal(q, u, v)
}

public func mapear(_ q: [Punto], _ u: Double, _ v: Double) -> Punto {
    mapear(q, u, v, con: Homografia(q))
}

// Catmull-Rom con puntos fantasma extrapolados: con dos valores es exactamente lineal
// y la curva pasa por cada punto de control.
private func catmullRom(_ p0: Double, _ p1: Double, _ p2: Double, _ p3: Double, _ t: Double) -> Double {
    let t2 = t * t, t3 = t2 * t
    return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
}

public func curva(_ vals: [Double], _ s: Double) -> Double {
    let n = vals.count
    precondition(n >= 2, "una curva necesita al menos dos valores")
    let x = min(max(s, 0), 1) * Double(n - 1)
    let i = min(Int(x.rounded(.down)), n - 2)
    let t = x - Double(i)
    func g(_ k: Int) -> Double {
        k < 0 ? 2 * vals[0] - vals[1] : k >= n ? 2 * vals[n - 1] - vals[n - 2] : vals[k]
    }
    return catmullRom(g(i - 1), g(i), g(i + 1), g(i + 2), t)
}

/// La malla guarda desplazamientos sobre la perspectiva, no posiciones absolutas.
/// Así, una malla sin tocar es perspectiva exacta, y mover las esquinas conserva los ajustes de la malla.
public struct Malla: Equatable, Sendable, Codable {
    public let nx, ny: Int
    public var off: [Punto]

    public init(nx: Int, ny: Int) {
        (self.nx, self.ny) = (nx, ny)
        off = Array(repeating: .zero, count: nx * ny)
    }

    public func desplazamiento(_ u: Double, _ v: Double) -> Punto {
        var filasX: [Double] = [], filasY: [Double] = []
        for j in 0..<ny {
            let fila = off[j * nx ..< j * nx + nx]
            filasX.append(curva(fila.map(\.x), u))
            filasY.append(curva(fila.map(\.y), u))
        }
        return Punto(curva(filasX, v), curva(filasY, v))
    }
}

public enum Forma: String, Sendable, Codable {
    case cuadro, triangulo, circulo
}

public struct Superficie: Equatable, Sendable, Codable {
    public var forma: Forma
    public var pts: [Punto]
    public var malla: Malla?

    public init(forma: Forma, pts: [Punto], malla: Malla? = nil) {
        (self.forma, self.pts, self.malla) = (forma, pts, malla)
    }

    /// Punto de la superficie en coordenadas (u, v) de su contenido.
    public func punto(_ u: Double, _ v: Double, con h: Homografia?) -> Punto {
        let p = mapear(pts, u, v, con: h)
        guard let malla else { return p }
        return p + malla.desplazamiento(u, v)
    }

    public func punto(_ u: Double, _ v: Double) -> Punto {
        punto(u, v, con: Homografia(pts))
    }

    public func posMalla(_ i: Int, _ j: Int) -> Punto {
        guard let malla else { preconditionFailure("la superficie no tiene malla") }
        let p = mapear(pts, Double(i) / Double(malla.nx - 1), Double(j) / Double(malla.ny - 1))
        return p + malla.off[j * malla.nx + i]
    }

    /// Contorno como polígono, para dibujar el borde y saber si un toque cae dentro.
    public func contorno(porLado: Int = 16) -> [Punto] {
        if forma == .triangulo { return pts }
        let h = Homografia(pts)
        if forma == .circulo {
            // La elipse inscrita en el cuadro del contenido, en 64 pasos. Se rota un vector unitario
            // por π/32 en cada paso para no depender de sin/cos de Foundation.
            let (c, s) = (0.99518472667219688624, 0.09801714032956060199)
            var (x, y) = (1.0, 0.0)
            var out: [Punto] = []
            for _ in 0..<64 {
                out.append(punto(0.5 + 0.5 * x, 0.5 + 0.5 * y, con: h))
                (x, y) = (x * c - y * s, x * s + y * c)
            }
            return out
        }
        let lados: [(Double, Double, Double, Double)] = [(0, 0, 1, 0), (1, 0, 1, 1), (1, 1, 0, 1), (0, 1, 0, 0)]
        var out: [Punto] = []
        for (u0, v0, u1, v1) in lados {
            for k in 0..<porLado {
                let t = Double(k) / Double(porLado)
                out.append(punto(u0 + (u1 - u0) * t, v0 + (v1 - v0) * t, con: h))
            }
        }
        return out
    }

    /// Escala todo el mapeo cuando cambia la resolución de salida.
    public mutating func escalar(_ fx: Double, _ fy: Double) {
        let f = Punto(fx, fy)
        pts = pts.map { $0 * f }
        if var m = malla {
            m.off = m.off.map { $0 * f }
            malla = m
        }
    }
}

public func dentro(_ p: Punto, _ poly: [Punto]) -> Bool {
    var adentro = false
    var j = poly.count - 1
    for i in poly.indices {
        let (pi, pj) = (poly[i], poly[j])
        if (pi.y > p.y) != (pj.y > p.y) && p.x < (pj.x - pi.x) * (p.y - pi.y) / (pj.y - pi.y) + pi.x {
            adentro.toggle()
        }
        j = i
    }
    return adentro
}

public func area(_ poly: [Punto]) -> Double {
    var a = 0.0
    var j = poly.count - 1
    for i in poly.indices {
        a += (poly[j].x + poly[i].x) * (poly[j].y - poly[i].y)
        j = i
    }
    return a / 2
}

/// El candidato más cercano dentro del radio, o `nil`. Es lo que suelda una esquina con la de otra superficie.
public func imantar(_ p: Punto, _ candidatos: [Punto], radio: Double) -> Punto? {
    var mejor: Punto?
    var dMejor = radio * radio
    for c in candidatos {
        let d = ((c - p) * (c - p)).sum()
        if d <= dMejor { (dMejor, mejor) = (d, c) }
    }
    return mejor
}
