// La malla de triángulos que dibuja una superficie en la GPU.
// Cada vértice lleva su posición en pixeles del proyector, su (u, v) del contenido y el w de la homografía.
// El shader de vértices multiplica la posición por w: así la GPU interpola (u, v) con perspectiva exacta
// aunque la malla tenga una sola celda. Las divisiones solo hacen falta para la malla de ajuste.

public struct VerticeDeDibujo: Equatable, Sendable {
    public var x, y, u, v, w: Float

    public init(x: Float, y: Float, u: Float, v: Float, w: Float) {
        (self.x, self.y, self.u, self.v, self.w) = (x, y, u, v, w)
    }
}

extension Homografia {
    /// El denominador de la homografía en (u, v). Es positivo en todo el cuadro si la homografía existe.
    public func w(_ u: Double, _ v: Double) -> Double {
        g * u + h * v + 1
    }
}

/// Cuadro y círculo: (n+1)×(n+1) vértices y dos triángulos por celda (el círculo se recorta en el shader).
/// Triángulo: sus tres esquinas, con el contenido puesto como en el prototipo (arriba al centro, abajo a los lados).
/// Línea: su rectángulo, con el contenido a lo largo. Máscara: nada; la dibuja aparte el motor.
/// Con lados curvos (ver Curvas.swift), el triángulo y la línea también se parten en n pedazos para seguir la curva.
public func mallaDeDibujo(_ s: Superficie, divisiones n: Int) -> (vertices: [VerticeDeDibujo], indices: [UInt16]) {
    precondition(n >= 1 && (n + 1) * (n + 1) <= Int(UInt16.max), "divisiones fuera de rango")
    if s.forma == .triangulo, s.pts.count == 3, s.tieneCurvas {
        let lados = (0..<3).map { Borde(s.muestras(lado: $0)) }
        var v: [VerticeDeDibujo] = []
        for j in 0...n {
            for i in 0...n {
                let (a, t) = (Double(i) / Double(n), Double(j) / Double(n))
                let p = s.puntoDeTriangulo(a, t, lados: lados)
                v.append(VerticeDeDibujo(x: Float(p.x), y: Float(p.y), u: Float(0.5 + t * (a - 0.5)), v: Float(t), w: 1))
            }
        }
        return (v, indicesDeCuadricula(n))
    }
    if s.forma == .linea, s.pts.count == 2, s.tieneCurvas {
        let cinta = s.cinta()
        guard cinta.count >= 2, 2 * cinta.count <= Int(UInt16.max) else { return ([], []) }
        var v: [VerticeDeDibujo] = []
        for m in cinta {
            let (a, b) = (m.c - m.n, m.c + m.n)
            v.append(VerticeDeDibujo(x: Float(a.x), y: Float(a.y), u: Float(m.u), v: 0, w: 1))
            v.append(VerticeDeDibujo(x: Float(b.x), y: Float(b.y), u: Float(m.u), v: 1, w: 1))
        }
        var indices: [UInt16] = []
        for k in 0..<UInt16(cinta.count - 1) {
            let (a, b) = (2 * k, 2 * k + 2)
            indices += [a, b, b + 1, a, b + 1, a + 1]
        }
        return (v, indices)
    }
    if s.forma == .triangulo, s.pts.count == 3 {
        let uv: [(Float, Float)] = [(0.5, 0), (1, 1), (0, 1)]
        let v = (0..<3).map { k in
            VerticeDeDibujo(x: Float(s.pts[k].x), y: Float(s.pts[k].y), u: uv[k].0, v: uv[k].1, w: 1)
        }
        return (v, [0, 1, 2])
    }
    if s.forma == .linea, s.pts.count == 2 {
        let uv: [(Float, Float)] = [(0, 0), (1, 0), (1, 1), (0, 1)]
        let v = zip(s.contorno(), uv).map { p, t in
            VerticeDeDibujo(x: Float(p.x), y: Float(p.y), u: t.0, v: t.1, w: 1)
        }
        return (v, [0, 1, 2, 0, 2, 3])
    }
    guard s.forma == .cuadro || s.forma == .circulo, s.pts.count == 4 else { return ([], []) }
    let col = s.colocacion()
    var vertices: [VerticeDeDibujo] = []
    vertices.reserveCapacity((n + 1) * (n + 1))
    for j in 0...n {
        for i in 0...n {
            let (u, v) = (Double(i) / Double(n), Double(j) / Double(n))
            let p = col.punto(u, v)
            let w = col.w(u, v)
            vertices.append(VerticeDeDibujo(x: Float(p.x), y: Float(p.y), u: Float(u), v: Float(v), w: Float(w)))
        }
    }
    return (vertices, indicesDeCuadricula(n))
}

/// Dos triángulos por celda de una cuadrícula de (n+1)×(n+1) vértices.
private func indicesDeCuadricula(_ n: Int) -> [UInt16] {
    var indices: [UInt16] = []
    indices.reserveCapacity(n * n * 6)
    for j in 0..<n {
        for i in 0..<n {
            let a = UInt16(j * (n + 1) + i), b = a + 1
            let c = a + UInt16(n + 1), d = c + 1
            indices += [a, b, d, a, d, c]
        }
    }
    return indices
}
