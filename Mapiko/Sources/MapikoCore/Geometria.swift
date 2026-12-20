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
    case cuadro, triangulo, circulo, linea, mascara
}

public struct Superficie: Equatable, Sendable, Codable {
    public var forma: Forma
    /// Las esquinas; en una línea, sus dos extremos; en una máscara, los puntos por donde pasa su curva.
    public var pts: [Punto]
    public var malla: Malla?
    /// Solo las líneas: el ancho, en pixeles del proyector.
    public var grosor: Double?
    /// Solo las máscaras: qué puntos son picos (esquina dura). Los demás hacen curva.
    public var picos: [Bool]?
    /// Los puntos agregados en cada lado, entre una esquina y la siguiente (ver Curvas.swift). Las máscaras no llevan.
    public var nodos: [[Nodo]]?
    /// El asa de cada punto de `pts`, relativa a él; `nil` en uno es sin asa (o, en una máscara, la automática).
    public var asas: [Punto?]?
    /// Cuadros, triángulos y máscaras: cuánto se redondean sus esquinas, de 0 a 1 (ver Redondeo.swift).
    public var redondeo: Double?
    /// Solo cuadros: la figura de un objeto que encontró el AI mapping, que recorta el cuadro (todo lo de fuera no se
    /// ve). Sus puntos van en (u, v) del cuadro, de 0 a 1: si el cuadro se mueve o se deforma, la figura lo sigue.
    public var figura: [Punto]?

    public init(forma: Forma, pts: [Punto], malla: Malla? = nil, grosor: Double? = nil, picos: [Bool]? = nil,
                nodos: [[Nodo]]? = nil, asas: [Punto?]? = nil) {
        (self.forma, self.pts, self.malla, self.grosor, self.picos) = (forma, pts, malla, grosor, picos)
        (self.nodos, self.asas) = (nodos, asas)
    }

    /// La figura en pixeles del proyector, o `nil` si no lleva (o no es un cuadro).
    public var figuraEnLienzo: [Punto]? {
        guard forma == .cuadro, let figura, figura.count >= 3 else { return nil }
        if tieneCurvas { return figura.map { punto($0.x, $0.y) } }
        let h = Homografia(pts)
        return figura.map { punto($0.x, $0.y, con: h) }
    }

    /// Los picos de la máscara, uno por punto (si no cuadran con los puntos, todos hacen curva).
    public var picosCompletos: [Bool] {
        picos?.count == pts.count ? picos! : Array(repeating: false, count: pts.count)
    }

    /// Punto de la superficie en coordenadas (u, v) de su contenido.
    public func punto(_ u: Double, _ v: Double, con h: Homografia?) -> Punto {
        let p = mapear(pts, u, v, con: h)
        guard let malla else { return p }
        return p + malla.desplazamiento(u, v)
    }

    /// Punto de la superficie en (u, v) de su contenido, con sus lados curvos si los tiene.
    public func punto(_ u: Double, _ v: Double) -> Punto {
        tieneCurvas ? colocacion().punto(u, v) : punto(u, v, con: Homografia(pts))
    }

    public func posMalla(_ i: Int, _ j: Int) -> Punto {
        guard let malla else { preconditionFailure("la superficie no tiene malla") }
        let (u, v) = (Double(i) / Double(malla.nx - 1), Double(j) / Double(malla.ny - 1))
        if tieneCurvas { return colocacion().punto(u, v) }
        return mapear(pts, u, v) + malla.off[j * malla.nx + i]
    }

    /// Contorno como polígono, para dibujar el borde y saber si un toque cae dentro.
    public func contorno(porLado: Int = 16) -> [Punto] {
        if redondeoEfectivo > 0 {
            return bordeRedondeado.flatMap { t in (0..<12).map { t.punto(Double($0) / 12) } }
        }
        let curvo = tieneCurvas
        switch forma {
        case .triangulo where curvo:
            return (0..<3).flatMap { muestras(lado: $0).dropLast() }
        case .triangulo: return pts
        case .linea where curvo:
            let c = cinta()
            return c.map { $0.c - $0.n } + c.reversed().map { $0.c + $0.n }
        case .linea: return rectanguloDeLinea(pts[0], pts[1], grosor: grosor ?? 10)
        case .mascara: return curvaCerrada(pts, picos: picos, asas: asas)
        case .cuadro, .circulo: break
        }
        let h = Homografia(pts)
        let col = curvo ? colocacion() : nil
        func punto(_ u: Double, _ v: Double, con h: Homografia?) -> Punto {
            col?.punto(u, v) ?? self.punto(u, v, con: h)
        }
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
        for (l, (u0, v0, u1, v1)) in lados.enumerated() {
            let pasos = porLado * (nodos(lado: l).count + 1)
            for k in 0..<pasos {
                let t = Double(k) / Double(pasos)
                out.append(punto(u0 + (u1 - u0) * t, v0 + (v1 - v0) * t, con: h))
            }
        }
        return out
    }

    /// Escala todo el mapeo cuando cambia la resolución de salida.
    public mutating func escalar(_ fx: Double, _ fy: Double) {
        let f = Punto(fx, fy)
        pts = pts.map { $0 * f }
        nodos = nodos?.map { lado in lado.map { Nodo($0.p * f, asa: $0.asa.map { $0 * f }) } }
        asas = asas?.map { $0.map { $0 * f } }
        grosor = grosor.map { $0 * (fx + fy) / 2 }
        if var m = malla {
            m.off = m.off.map { $0 * f }
            malla = m
        }
    }

    /// Si un toque en `p` cae sobre la superficie. Una línea fina se toca también a `holgura` de su eje.
    public func contiene(_ p: Punto, holgura: Double = 0) -> Bool {
        if forma == .linea, pts.count == 2 {
            let eje = tieneCurvas ? muestras(lado: 0) : pts
            let d = zip(eje, eje.dropFirst()).map { distancia(p, aSegmento: $0, $1) }.min() ?? .infinity
            return d <= (grosor ?? 0) / 2 + holgura
        }
        return dentro(p, contorno())
    }
}

/// El rectángulo de una línea de `a` a `b`, en el orden de las esquinas de un cuadro: el contenido corre a lo largo.
public func rectanguloDeLinea(_ a: Punto, _ b: Punto, grosor: Double) -> [Punto] {
    let d = b - a
    let largo = (d * d).sum().squareRoot()
    let n = largo < 1e-9 ? Punto(0, grosor / 2) : Punto(-d.y, d.x) / largo * (grosor / 2)
    return [a - n, b - n, b + n, a + n]
}

public func distancia(_ p: Punto, aSegmento a: Punto, _ b: Punto) -> Double {
    let d = b - a
    let l2 = (d * d).sum()
    let t = l2 < 1e-12 ? 0 : min(max(((p - a) * d).sum() / l2, 0), 1)
    let q = a + t * d - p
    return (q * q).sum().squareRoot()
}

/// Un tramo de bezier cúbica: de `a` a `b`, con las asas `c1` y `c2`.
public struct Tramo: Equatable, Sendable {
    public var a, c1, c2, b: Punto

    public func punto(_ t: Double) -> Punto {
        let s = 1 - t
        return s * s * s * a + 3 * s * s * t * c1 + 3 * s * t * t * c2 + t * t * t * b
    }
}

/// La curva cerrada de una máscara: pasa por todos los puntos, en tramos de bezier. En un punto que hace curva,
/// las asas siguen la dirección de sus vecinos (Catmull-Rom); en un pico, caen sobre el punto y la esquina queda dura.
/// Un asa que se movió a mano (`asas`) manda sobre las dos.
public func tramosBezier(_ pts: [Punto], picos: [Bool]?, asas: [Punto?]? = nil) -> [Tramo] {
    let n = pts.count
    guard n >= 2 else { return [] }
    let duro = picos?.count == n ? picos! : Array(repeating: false, count: n)
    let manual = asas?.count == n ? asas! : Array(repeating: nil, count: n)
    func p(_ i: Int) -> Punto { pts[(i % n + n) % n] }
    func salida(_ i: Int) -> Punto {
        let k = (i % n + n) % n
        return manual[k] ?? (duro[k] ? .zero : (p(k + 1) - p(k - 1)) / 6)
    }
    return (0..<n).map { i in
        let (a, b) = (p(i), p(i + 1))
        return Tramo(a: a, c1: a + salida(i), c2: b - salida(i + 1), b: b)
    }
}

/// La curva de la máscara como polígono, `pasos` puntos por tramo.
public func curvaCerrada(_ pts: [Punto], picos: [Bool]?, asas: [Punto?]? = nil, pasos: Int = 12) -> [Punto] {
    tramosBezier(pts, picos: picos, asas: asas).flatMap { t in (0..<pasos).map { t.punto(Double($0) / Double(pasos)) } }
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
