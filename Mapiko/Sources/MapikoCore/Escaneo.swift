// La matemática del AI mapping. El proyector echa franjas en código Gray (columnas y luego filas, cada una con su
// inverso) y la cámara las ve: de cada punto de la cámara sale qué columna y qué fila del proyector le cae encima.
// Con eso, la orilla de un objeto que se encuentra en la foto se pasa al proyector sin adivinar nada, aunque la cámara
// no esté en el lugar del lente. Solo la biblioteca estándar: se prueba en Windows.

public enum CodigoGris {
    public static func gris(_ n: Int) -> Int { n ^ (n >> 1) }

    public static func binario(_ g: Int) -> Int {
        var n = g, s = g >> 1
        while s != 0 {
            n ^= s
            s >>= 1
        }
        return n
    }

    /// Si la franja `franja` va en blanco en el patrón del bit `k` (0 es el más grueso).
    public static func blanco(_ franja: Int, bit k: Int, bits: Int) -> Bool {
        (gris(franja) >> (bits - 1 - k)) & 1 == 1
    }
}

/// Junta las fotos del escaneo, par por par, sin guardarlas.
public struct Decodificador: Sendable {
    public let ancho, alto, bitsX, bitsY: Int
    private var grisX, grisY: [UInt16]
    /// El menor contraste entre un patrón y su inverso en los bits gruesos: bajo, la cámara no ve la proyección ahí.
    private var contraste: [UInt8]

    public init(ancho: Int, alto: Int, bitsX: Int, bitsY: Int) {
        (self.ancho, self.alto, self.bitsX, self.bitsY) = (ancho, alto, bitsX, bitsY)
        grisX = Array(repeating: 0, count: ancho * alto)
        grisY = grisX
        contraste = Array(repeating: 255, count: ancho * alto)
    }

    /// El par del bit `k` de las columnas (eje 0) o las filas (eje 1): las dos fotos en gris, un byte por punto.
    public mutating func sumar(eje: Int, bit k: Int, normal: [UInt8], invertido: [UInt8]) {
        let n = ancho * alto
        precondition(normal.count == n && invertido.count == n, "las fotos no son del tamaño de la cámara")
        let bits = eje == 0 ? bitsX : bitsY
        let valor = UInt16(1) << UInt16(bits - 1 - k)
        let grueso = k < 4
        normal.withUnsafeBufferPointer { a in
            invertido.withUnsafeBufferPointer { b in
                contraste.withUnsafeMutableBufferPointer { c in
                    func pasar(_ g: inout [UInt16]) {
                        g.withUnsafeMutableBufferPointer { g in
                            for i in 0..<n {
                                let d = Int(a[i]) - Int(b[i])
                                if d > 0 { g[i] |= valor }
                                if grueso {
                                    let m = UInt8(min(abs(d), 255))
                                    if m < c[i] { c[i] = m }
                                }
                            }
                        }
                    }
                    if eje == 0 { pasar(&grisX) } else { pasar(&grisY) }
                }
            }
        }
    }

    /// Dónde cae en el lienzo cada punto de la cámara (el centro de su franja).
    public func correspondencia(lienzo: Punto, contrasteMinimo: UInt8 = 10) -> Correspondencia {
        let (nx, ny) = (Double(1 << bitsX), Double(1 << bitsY))
        var x = [Float](repeating: .nan, count: ancho * alto), y = x
        var validos = 0
        for i in 0..<(ancho * alto) where contraste[i] >= contrasteMinimo {
            x[i] = Float((Double(CodigoGris.binario(Int(grisX[i]))) + 0.5) / nx * lienzo.x)
            y[i] = Float((Double(CodigoGris.binario(Int(grisY[i]))) + 0.5) / ny * lienzo.y)
            validos += 1
        }
        return Correspondencia(ancho: ancho, alto: alto, x: x, y: y,
                               franja: Punto(lienzo.x / nx, lienzo.y / ny),
                               cubierta: Double(validos) / Double(max(ancho * alto, 1)))
    }
}

/// De la cámara al proyector, punto por punto.
public struct Correspondencia: Sendable {
    public let ancho, alto: Int
    /// Por punto de la cámara (fila por fila), dónde cae en el lienzo; NaN donde la cámara no vio la proyección.
    public let x, y: [Float]
    /// Lo que mide una franja en pixeles del lienzo: el error de un punto solo, antes de juntar a sus vecinos.
    public let franja: Punto
    /// Qué parte de la imagen de la cámara ve la proyección.
    public let cubierta: Double

    public init(ancho: Int, alto: Int, x: [Float], y: [Float], franja: Punto, cubierta: Double) {
        (self.ancho, self.alto, self.x, self.y, self.franja, self.cubierta) = (ancho, alto, x, y, franja, cubierta)
    }

    /// Dónde cae en el lienzo el punto `p` de la cámara (en sus pixeles). Junta a los vecinos que vieron la
    /// proyección en un radio y les ajusta un plano (afín): así sale más fino que una franja, y en la orilla de un
    /// objeto se extiende desde adentro. `dentro` deja usar solo los vecinos que caen en el objeto (los de la pared de
    /// atrás caen en otro lugar del proyector). `nil` si no hay suficientes.
    public func proyector(en p: Punto, radio: Int = 6, dentro: ((Int, Int) -> Bool)? = nil) -> Punto? {
        // Sin ningún vecino en el radio, el punto está fuera de lo que la cámara vio: no se inventa. Con pocos, se
        // busca el doble de lejos.
        let cerca = muestras(p, radio, dentro)
        guard !cerca.isEmpty else { return nil }
        return ajustar(cerca.count >= 6 ? cerca : muestras(p, radio * 2, dentro))
    }

    private typealias Muestra = (du: Double, dv: Double, x: Double, y: Double)

    private func muestras(_ p: Punto, _ r: Int, _ dentro: ((Int, Int) -> Bool)?) -> [Muestra] {
        let (cx, cy) = (Int(p.x.rounded(.down)), Int(p.y.rounded(.down)))
        let (i0, i1, j0, j1) = (max(cx - r, 0), min(cx + r, ancho - 1), max(cy - r, 0), min(cy + r, alto - 1))
        guard i0 <= i1, j0 <= j1 else { return [] }
        var m: [Muestra] = []
        for j in j0...j1 {
            for i in i0...i1 {
                let k = j * ancho + i
                guard !x[k].isNaN, dentro?(i, j) ?? true else { continue }
                m.append((Double(i) + 0.5 - p.x, Double(j) + 0.5 - p.y, Double(x[k]), Double(y[k])))
            }
        }
        return m
    }

    private func ajustar(_ muestras: [Muestra]) -> Punto? {
        guard muestras.count >= 6, var plano = Self.plano(muestras) else { return nil }
        // Fuera los que se alejan más de dos franjas del plano (un bit mal leído) y otra vez.
        let tope = 2 * max(franja.x, franja.y)
        let buenas = muestras.filter { m in
            let e = plano.valor(m.du, m.dv)
            return abs(e.x - m.x) <= tope && abs(e.y - m.y) <= tope
        }
        if buenas.count >= 6, buenas.count < muestras.count, let otro = Self.plano(buenas) { plano = otro }
        return plano.valor(0, 0)
    }

    private struct Plano {
        var ax, bx, cx, ay, by, cy: Double
        func valor(_ du: Double, _ dv: Double) -> Punto { Punto(ax + bx * du + cx * dv, ay + by * du + cy * dv) }
    }

    /// Mínimos cuadrados de x = a + b·du + c·dv (y lo mismo para y). Si los puntos caen en una línea, el promedio.
    private static func plano(_ m: [Muestra]) -> Plano? {
        guard !m.isEmpty else { return nil }
        var (s1, su, sv, suu, suv, svv) = (0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
        var (sx, sux, svx, sy, suy, svy) = (0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
        for e in m {
            s1 += 1; su += e.du; sv += e.dv
            suu += e.du * e.du; suv += e.du * e.dv; svv += e.dv * e.dv
            sx += e.x; sux += e.du * e.x; svx += e.dv * e.x
            sy += e.y; suy += e.du * e.y; svy += e.dv * e.y
        }
        // Regla de Cramer con la matriz [[s1 su sv] [su suu suv] [sv suv svv]].
        func det(_ a: [Double]) -> Double {
            a[0] * (a[4] * a[8] - a[5] * a[7]) - a[1] * (a[3] * a[8] - a[5] * a[6]) + a[2] * (a[3] * a[7] - a[4] * a[6])
        }
        let mat = [s1, su, sv, su, suu, suv, sv, suv, svv]
        let d = det(mat)
        guard abs(d) > 1e-9 * max(s1 * s1 * s1, 1) else {
            return Plano(ax: sx / s1, bx: 0, cx: 0, ay: sy / s1, by: 0, cy: 0)
        }
        func resolver(_ b0: Double, _ b1: Double, _ b2: Double) -> (Double, Double, Double) {
            (det([b0, su, sv, b1, suu, suv, b2, suv, svv]) / d,
             det([s1, b0, sv, su, b1, suv, sv, b2, svv]) / d,
             det([s1, su, b0, su, suu, b1, sv, suv, b2]) / d)
        }
        let (ax, bx, cx) = resolver(sx, sux, svx)
        let (ay, by, cy) = resolver(sy, suy, svy)
        return Plano(ax: ax, bx: bx, cx: cx, ay: ay, by: by, cy: cy)
    }
}

/// Un objeto que encontró el AI mapping, ya en pixeles del lienzo.
public struct ElementoEncontrado: Equatable, Sendable {
    /// Sus cuatro esquinas si es un cuadro (un marco, una ventana, la cara de una caja); si no, su orilla.
    public var puntos: [Punto]
    public var esCuadro: Bool
    public var nombre: String?

    public init(puntos: [Punto], esCuadro: Bool, nombre: String? = nil) {
        (self.puntos, self.esCuadro, self.nombre) = (puntos, esCuadro, nombre)
    }
}

/// Las cuatro esquinas en el orden de Mapiko: arriba-izquierda, arriba-derecha, abajo-derecha, abajo-izquierda (con la
/// cámara en espejo, Vision las da al revés).
public func ordenarEsquinas(_ q: [Punto]) -> [Punto] {
    guard q.count == 4 else { return q }
    let c = q.reduce(Punto.zero, +) / 4
    // Con y hacia abajo, el ángulo creciente va como las manecillas del reloj.
    let girando = q.sorted { a, b in
        let (da, db) = (a - c, b - c)
        return atan2Aprox(da.y, da.x) < atan2Aprox(db.y, db.x)
    }
    let primero = girando.indices.min { (girando[$0].x + girando[$0].y) < (girando[$1].x + girando[$1].y) } ?? 0
    return (0..<4).map { girando[(primero + $0) % 4] }
}

/// El ángulo de (x, y) sin Foundation: solo importa el orden, así que basta una función que crece igual que atan2.
private func atan2Aprox(_ y: Double, _ x: Double) -> Double {
    let s = abs(x) + abs(y)
    guard s > 0 else { return 0 }
    let t = x / s  // de −1 a 1
    return y >= 0 ? 1 - t : t - 1  // de −2 a 2, creciendo con el ángulo
}

/// Quita puntos de una orilla cerrada sin que se aleje más de `tolerancia` (Douglas-Peucker).
public func simplificar(_ pts: [Punto], tolerancia: Double) -> [Punto] {
    guard pts.count > 4 else { return pts }
    func distancia(_ p: Punto, _ a: Punto, _ b: Punto) -> Double {
        let ab = b - a
        let l = (ab * ab).sum()
        guard l > 1e-12 else { return ((p - a) * (p - a)).sum().squareRoot() }
        let t = min(max(((p - a) * ab).sum() / l, 0), 1)
        let d = p - (a + ab * t)
        return (d * d).sum().squareRoot()
    }
    // Cerrada: se parte en el punto más lejano del primero, y cada mitad se simplifica.
    let vuelta = pts + [pts[0]]
    let lejano = pts.indices.max { ((pts[$0] - pts[0]) * (pts[$0] - pts[0])).sum() < ((pts[$1] - pts[0]) * (pts[$1] - pts[0])).sum() } ?? 0
    var guardar = Array(repeating: false, count: vuelta.count)
    guardar[0] = true
    guardar[lejano] = true
    func tramo(_ a: Int, _ b: Int) {
        guard b > a + 1 else { return }
        var (peor, lejos) = (a, 0.0)
        for i in (a + 1)..<b {
            let d = distancia(vuelta[i], vuelta[a], vuelta[b])
            if d > lejos { (peor, lejos) = (i, d) }
        }
        guard lejos > tolerancia else { return }
        guardar[peor] = true
        tramo(a, peor)
        tramo(peor, b)
    }
    tramo(0, lejano)
    tramo(lejano, pts.count)
    return pts.indices.filter { guardar[$0] }.map { pts[$0] }
}

/// La orilla de la mancha más grande de una máscara (fila por fila, `true` adentro), como los centros de los puntos
/// de su borde en orden, siguiendo las manecillas del reloj (vecindad de Moore).
public func orilla(de m: [Bool], ancho w: Int, alto h: Int) -> [Punto] {
    precondition(m.count == w * h, "la máscara no es del tamaño dicho")
    var etiqueta = [Int32](repeating: 0, count: w * h)
    var (mejor, cuantos, inicio) = (Int32(0), 0, -1)
    var id: Int32 = 0
    var pila: [Int] = []
    for k in 0..<(w * h) where m[k] && etiqueta[k] == 0 {
        id += 1
        etiqueta[k] = id
        pila.append(k)
        var n = 0
        while let q = pila.popLast() {
            n += 1
            let (x, y) = (q % w, q / w)
            for (vx, vy) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)] where vx >= 0 && vy >= 0 && vx < w && vy < h {
                let v = vy * w + vx
                if m[v] && etiqueta[v] == 0 {
                    etiqueta[v] = id
                    pila.append(v)
                }
            }
        }
        // `k` es el primero de su mancha en el orden de lectura: arriba a la izquierda, con fondo a su izquierda.
        if n > cuantos { (mejor, cuantos, inicio) = (id, n, k) }
    }
    guard inicio >= 0 else { return [] }
    func adentro(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < w && y < h && etiqueta[y * w + x] == mejor }
    // Oeste, noroeste, norte… con y hacia abajo, en el sentido de las manecillas.
    let dirs = [(-1, 0), (-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1)]
    func direccion(_ dx: Int, _ dy: Int) -> Int { dirs.firstIndex { $0 == (dx, dy) } ?? 0 }
    /// El siguiente punto del borde desde `p`, buscando a partir del fondo `atras`; y el nuevo fondo.
    func siguiente(_ p: (Int, Int), _ atras: Int) -> (p: (Int, Int), atras: Int)? {
        for i in 1...8 {
            let d = (atras + i) % 8
            let c = (p.0 + dirs[d].0, p.1 + dirs[d].1)
            if adentro(c.0, c.1) {
                let f = (atras + i - 1) % 8
                let fondo = (p.0 + dirs[f].0, p.1 + dirs[f].1)
                return (c, direccion(fondo.0 - c.0, fondo.1 - c.1))
            }
        }
        return nil
    }
    let primero = (inicio % w, inicio / w)
    func centro(_ p: (Int, Int)) -> Punto { Punto(Double(p.0) + 0.5, Double(p.1) + 0.5) }
    var puntos = [centro(primero)]
    // Un punto suelto no tiene a dónde seguir.
    guard var paso = siguiente(primero, 0) else { return puntos }
    let segundo = paso.p
    for _ in 0..<(4 * w * h) {
        let actual = paso.p
        // De vuelta en el primero y a punto de repetir el primer paso: la vuelta está completa.
        if actual == primero, let n = siguiente(actual, paso.atras), n.p == segundo { break }
        puntos.append(centro(actual))
        guard let n = siguiente(actual, paso.atras) else { break }
        paso = n
    }
    return puntos
}

extension Mapeo {
    /// Agrega lo que encontró el AI mapping, encima de todo y con la rejilla puesta para revisar. Un cuadro queda con
    /// sus cuatro esquinas; cualquier otra figura, como un cuadro alrededor de ella que se recorta a su orilla
    /// (`Superficie.figura`). Van juntas en un grupo nuevo: `grupo`, o "`grupo` 2", "`grupo` 3"… si ya existe.
    /// Con `unidas`, su contenido se ve como una sola imagen sobre todas (One Picture). Devuelve los ids nuevos.
    @discardableResult
    public mutating func agregarEncontrados(_ encontrados: [ElementoEncontrado], grupo base: String = "AI Map",
                                            unidas: Bool = false) -> [Int] {
        let existentes = Set(grupos)
        var grupo = base
        var otro = 2
        while existentes.contains(grupo) {
            grupo = "\(base) \(otro)"
            otro += 1
        }
        var ids: [Int] = []
        var (cuadros, figuras) = (0, 0)
        for e in encontrados {
            let pts = e.puntos.map { Punto(min(max($0.x, 0), lienzo.x), min(max($0.y, 0), lienzo.y)) }
            var s: Superficie
            let nombre: String
            if e.esCuadro, pts.count == 4, Homografia(ordenarEsquinas(pts)) != nil {
                s = Superficie(forma: .cuadro, pts: ordenarEsquinas(pts))
                cuadros += 1
                nombre = e.nombre ?? "AI Quad \(cuadros)"
            } else {
                let orilla = simplificar(pts, tolerancia: 0.75)
                guard orilla.count >= 3 else { continue }
                let (x0, x1) = (orilla.map(\.x).min()!, orilla.map(\.x).max()!)
                let (y0, y1) = (orilla.map(\.y).min()!, orilla.map(\.y).max()!)
                guard x1 - x0 >= 4, y1 - y0 >= 4 else { continue }
                s = Superficie(forma: .cuadro, pts: [Punto(x0, y0), Punto(x1, y0), Punto(x1, y1), Punto(x0, y1)])
                s.figura = orilla.map { Punto(($0.x - x0) / (x1 - x0), ($0.y - y0) / (y1 - y0)) }
                figuras += 1
                nombre = e.nombre ?? "AI Shape \(figuras)"
            }
            let id = nueva(.cuadro, contenido: .alineacion)
            guard let i = indice(id) else { continue }
            capas[i].superficie = s
            capas[i].nombre = nombre
            capas[i].grupo = grupo
            capas[i].unida = unidas
            ids.append(id)
        }
        return ids
    }
}
