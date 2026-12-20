// Every Piece: parte la foto en piezas por sus orillas, para mapear cada libro de un librero, cada ladrillo o cada
// azulejo. Donde el color cambia de golpe hay una orilla; lo que queda encerrado entre orillas es un pedazo. Las
// letras de un lomo también son orillas y lo cortan en pedazos del mismo color: los pedazos vecinos que se parecen
// y que juntos siguen siendo una tira del mismo grueso se juntan. A cada pieza se le ajusta el rectángulo girado que
// la cubre (con sus ejes principales), así sale como un cuadro con cuatro esquinas y el escaneo la lleva al
// proyector como cualquier otro cuadro.

/// Lo que se encontró: el cuadro de cada pieza (pixeles de la cámara, arriba-izquierda primero) y, por punto de la
/// foto, a qué pieza pertenece: `cuadros[k]` es la etiqueta k + 1; 0 es ninguna.
public struct PiezasEncontradas: Sendable {
    public var cuadros: [[Punto]]
    public var etiquetas: [Int32]
    public let ancho: Int
    public let alto: Int

    /// Si el punto (x, y) de la foto es de la pieza `k`.
    public func dentro(_ k: Int, _ x: Int, _ y: Int) -> Bool {
        x >= 0 && y >= 0 && x < ancho && y < alto && etiquetas[y * ancho + x] == Int32(k + 1)
    }
}

/// Lo que se junta de cada pedazo mientras se recorre: cuántos puntos, su suma, sus productos y su color.
private struct Momentos {
    var n = 0.0, x = 0.0, y = 0.0, xx = 0.0, yy = 0.0, xy = 0.0
    var color = SIMD3<Double>(0, 0, 0)

    static func + (a: Momentos, b: Momentos) -> Momentos {
        Momentos(n: a.n + b.n, x: a.x + b.x, y: a.y + b.y, xx: a.xx + b.xx, yy: a.yy + b.yy, xy: a.xy + b.xy,
                 color: a.color + b.color)
    }

    var centro: Punto { Punto(x / n, y / n) }
    var colorMedio: SIMD3<Double> { color / n }

    /// El eje largo (unitario): el vector propio de la mayor de la matriz de covarianza.
    var eje: Punto {
        let c = centro
        let (sxx, syy, sxy) = (xx / n - c.x * c.x, yy / n - c.y * c.y, xy / n - c.x * c.y)
        let raiz = ((sxx - syy) * (sxx - syy) / 4 + sxy * sxy).squareRoot()
        let mayor = (sxx + syy) / 2 + raiz
        let u = abs(sxy) > 1e-9 ? Punto(mayor - syy, sxy) : (sxx >= syy ? Punto(1, 0) : Punto(0, 1))
        return u / (u * u).sum().squareRoot()
    }
}

/// Hasta dónde llegan unos puntos sobre los ejes `u` (largo) y su perpendicular, desde `c`.
private struct Extension {
    var a0 = Double.infinity, a1 = -Double.infinity, b0 = Double.infinity, b1 = -Double.infinity

    mutating func sumar(_ p: Punto, centro c: Punto, eje u: Punto) {
        let d = p - c
        let (a, b) = ((d * u).sum(), d.x * -u.y + d.y * u.x)
        a0 = min(a0, a); a1 = max(a1, a); b0 = min(b0, b); b1 = max(b1, b)
    }

    /// Con medio punto de cada lado: los puntos son cuadritos, no centros.
    var largo: Double { a1 - a0 + 1 }
    var ancho: Double { b1 - b0 + 1 }

    func esquinas(centro c: Punto, eje u: Punto, crecer: Double) -> [Punto] {
        let v = Punto(-u.y, u.x)
        let (p0, p1) = (a0 - 0.5 - crecer, a1 + 0.5 + crecer)
        let (q0, q1) = (b0 - 0.5 - crecer, b1 + 0.5 + crecer)
        return [c + u * p0 + v * q0, c + u * p1 + v * q0, c + u * p1 + v * q1, c + u * p0 + v * q1]
    }
}

/// Las piezas de una foto. `pixeles` va fila por fila, `canales` bytes por punto (se usan los tres primeros, en
/// cualquier orden: RGB o BGRA da igual). `visible`: los puntos donde la cámara vio la proyección; los demás no
/// son de ninguna pieza. Las más grandes primero, a lo más `maximo`.
public func piezasPorOrillas(_ pixeles: [UInt8], canales: Int, ancho w: Int, alto h: Int,
                             visible: [Bool]? = nil, maximo: Int = 600) -> PiezasEncontradas {
    precondition(pixeles.count >= w * h * canales && canales >= 1, "la foto no es del tamaño dicho")
    let n = w * h
    let usados = min(canales, 3)
    func color(_ k: Int) -> SIMD3<Double> {
        SIMD3(Double(pixeles[k * canales]), Double(pixeles[k * canales + min(1, usados - 1)]),
              Double(pixeles[k * canales + min(2, usados - 1)]))
    }
    // Cuánto cambia el color en cada punto: la mayor diferencia entre sus vecinos, en cualquier canal.
    var cambio = [UInt8](repeating: 255, count: n)
    if w > 2, h > 2 {
        pixeles.withUnsafeBufferPointer { p in
            for y in 1..<(h - 1) {
                for x in 1..<(w - 1) {
                    let k = y * w + x
                    var g = 0
                    for c in 0..<usados {
                        let dx = abs(Int(p[(k + 1) * canales + c]) - Int(p[(k - 1) * canales + c]))
                        let dy = abs(Int(p[(k + w) * canales + c]) - Int(p[(k - w) * canales + c]))
                        g = max(g, dx + dy)
                    }
                    cambio[k] = UInt8(min(g, 255))
                }
            }
        }
    }
    // El umbral se acomoda a la foto: en una pared lisa con pocas piezas basta poco; en un librero lleno de letras,
    // la mitad de los puntos cambia algo y la orilla tiene que ser más fuerte que eso.
    var cuantos = [Int](repeating: 0, count: 256)
    var vistos = 0
    for k in 0..<n where visible?[k] ?? true {
        cuantos[Int(cambio[k])] += 1
        vistos += 1
    }
    var mediana = 0, suma = 0
    while mediana < 255, suma + cuantos[mediana] < vistos / 2 {
        suma += cuantos[mediana]
        mediana += 1
    }
    let umbral = UInt8(min(max(20, mediana), 60))
    // La orilla: donde cambia de golpe, y lo que la cámara no ve. Con diferencias centrales mide tres puntos en una
    // raya de uno entre dos libros, así que no hace falta engrosarla para cerrar las rendijas.
    var cerrada = [Bool](repeating: false, count: n)
    for k in 0..<n where cambio[k] >= umbral || !(visible?[k] ?? true) { cerrada[k] = true }
    // Cada mancha sin orilla es un pedazo.
    var etiqueta = [Int32](repeating: 0, count: n)
    var momentos = [Momentos()]
    var pila: [Int] = []
    for inicio in 0..<n where !cerrada[inicio] && etiqueta[inicio] == 0 {
        let id = Int32(momentos.count)
        var m = Momentos()
        etiqueta[inicio] = id
        pila.append(inicio)
        while let q = pila.popLast() {
            let (x, y) = (q % w, q / w)
            let (fx, fy) = (Double(x) + 0.5, Double(y) + 0.5)
            m.n += 1; m.x += fx; m.y += fy; m.xx += fx * fx; m.yy += fy * fy; m.xy += fx * fy
            m.color += color(q)
            for v in [x > 0 ? q - 1 : -1, x < w - 1 ? q + 1 : -1, y > 0 ? q - w : -1, y < h - 1 ? q + w : -1]
            where v >= 0 && !cerrada[v] && etiqueta[v] == 0 {
                etiqueta[v] = id
                pila.append(v)
            }
        }
        momentos.append(m)
    }
    let total = momentos.count
    /// Hasta dónde llega cada mancha de `etiquetas` sobre sus ejes.
    func extensiones(_ etiquetas: [Int32], _ ms: [Momentos]) -> [Extension] {
        let ejes = ms.map { $0.n > 0 ? ($0.centro, $0.eje) : (Punto.zero, Punto(1, 0)) }
        var r = [Extension](repeating: Extension(), count: ms.count)
        for k in 0..<n where etiquetas[k] != 0 {
            let i = Int(etiquetas[k])
            r[i].sumar(Punto(Double(k % w) + 0.5, Double(k / w) + 0.5), centro: ejes[i].0, eje: ejes[i].1)
        }
        return r
    }
    let grande = n / 12
    let pedazos = extensiones(etiqueta, momentos)

    // Los pedazos vecinos (a lo más a 3 puntos, a través de una orilla) que se parecen de color.
    var vecinos = Set<Int64>()
    for y in 0..<h {
        for x in 0..<w where cerrada[y * w + x] {
            for (dx, dy) in [(1, 0), (0, 1)] {
                // El primer pedazo de cada lado de la orilla, en esta línea.
                var a: Int32 = 0, b: Int32 = 0
                for d in 1...3 {
                    let (ax, ay, bx, by) = (x - dx * d, y - dy * d, x + dx * d, y + dy * d)
                    if a == 0, ax >= 0, ay >= 0 { a = etiqueta[ay * w + ax] }
                    if b == 0, bx < w, by < h { b = etiqueta[by * w + bx] }
                }
                if a != 0, b != 0, a != b { vecinos.insert(Int64(min(a, b)) << 32 | Int64(max(a, b))) }
            }
        }
    }
    var raiz = Array(0..<total)
    func buscar(_ i: Int) -> Int {
        var i = i
        while raiz[i] != i {
            raiz[i] = raiz[raiz[i]]
            i = raiz[i]
        }
        return i
    }
    var junto = momentos
    // Las esquinas de los pedazos de cada grupo, para saber cómo queda si se juntan.
    var esquinas: [[Punto]] = (0..<total).map { i in
        i == 0 || momentos[i].n == 0 ? [] : pedazos[i].esquinas(centro: momentos[i].centro, eje: momentos[i].eje, crecer: 0)
    }
    let pares = vecinos.map { (Int(Int32(truncatingIfNeeded: $0 >> 32)), Int(Int32(truncatingIfNeeded: $0 & 0xffff_ffff))) }
        .map { p -> (a: Int, b: Int, d: Double) in
            let d = momentos[p.0].colorMedio - momentos[p.1].colorMedio
            return (p.0, p.1, max(abs(d.x), abs(d.y), abs(d.z)))
        }
        .filter { $0.d < 30 }
        .sorted { $0.d < $1.d }
    func medir(_ ps: [Punto], _ m: Momentos) -> Extension {
        var e = Extension()
        let (c, u) = (m.centro, m.eje)
        for p in ps { e.sumar(p, centro: c, eje: u) }
        // Las esquinas ya son orillas de cuadritos: se quita el medio punto que `largo` y `ancho` le suman.
        e.a0 += 0.5; e.a1 -= 0.5; e.b0 += 0.5; e.b1 -= 0.5
        return e
    }
    for (a, b, _) in pares {
        let (ra, rb) = (buscar(a), buscar(b))
        guard ra != rb, junto[ra].n + junto[rb].n <= Double(grande) else { continue }
        let m = junto[ra] + junto[rb]
        let (ea, eb, e) = (medir(esquinas[ra], junto[ra]), medir(esquinas[rb], junto[rb]), medir(esquinas[ra] + esquinas[rb], m))
        // Juntos tienen que ser una tira del mismo grueso (los pedazos de un lomo), no dos libros apilados.
        guard e.ancho <= max(ea.ancho, eb.ancho) * 1.3 + 1, m.n / (e.largo * e.ancho) >= 0.6 else { continue }
        raiz[rb] = ra
        junto[ra] = m
        esquinas[ra] += esquinas[rb]
    }
    // Cada grupo con su propia etiqueta, y su rectángulo medido otra vez con sus puntos.
    var final = [Int32](repeating: 0, count: total)
    var finales = [Momentos()]
    for i in 1..<max(total, 1) where buscar(i) == i {
        final[i] = Int32(finales.count)
        finales.append(junto[i])
    }
    for k in 0..<n where etiqueta[k] != 0 { etiqueta[k] = final[buscar(Int(etiqueta[k]))] }
    let medidas = extensiones(etiqueta, finales)

    // Lo que la orilla se comió de cada lado: el punto de junto a la raya.
    let comido = 1.0
    let chica = max(24, n / 20000)
    var buenas: [(id: Int, area: Double, cuadro: [Punto])] = []
    for i in 1..<max(finales.count, 1) {
        let (m, l) = (finales[i], medidas[i])
        // Una mota, la pared de atrás o una mancha que no se parece a un rectángulo no son piezas.
        guard Int(m.n) >= chica, Int(m.n) <= grande, l.ancho >= 3, m.n / (l.largo * l.ancho) >= 0.55 else { continue }
        buenas.append((i, m.n, ordenarEsquinas(l.esquinas(centro: m.centro, eje: m.eje, crecer: comido))))
    }
    buenas.sort { $0.area > $1.area }
    if buenas.count > maximo { buenas.removeLast(buenas.count - maximo) }
    var nueva = [Int32](repeating: 0, count: finales.count)
    for (k, b) in buenas.enumerated() { nueva[b.id] = Int32(k + 1) }
    for k in 0..<n where etiqueta[k] != 0 { etiqueta[k] = nueva[Int(etiqueta[k])] }
    return PiezasEncontradas(cuadros: buenas.map(\.cuadro), etiquetas: etiqueta, ancho: w, alto: h)
}
