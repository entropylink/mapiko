import Foundation

// Esquinas redondeadas y el paso de una figura a máscara (y de regreso).
//
// El borde de un cuadro, un triángulo o una máscara es una cadena cerrada de tramos de bezier: los lados de una
// figura (esquina, puntos agregados, esquina) y la curva de una máscara usan la misma regla de asas (ver
// Curvas.swift). Por eso una figura pasa a máscara, y una máscara a figura, sin cambiar su forma.
//
// Redondear cambia cada esquina dura de esa cadena por un arco: se recortan los dos tramos que llegan a ella y se
// unen con un tramo curvo tangente a los dos. En una figura las esquinas no se mueven (dan la perspectiva): el
// contorno redondeado solo recorta el contenido, como el círculo.

extension Superficie {
    /// Si se le pueden redondear las esquinas: cuadros y triángulos sin malla de ajuste (el borde redondeado no
    /// sigue a la malla), y máscaras.
    public var sePuedeRedondear: Bool {
        switch forma {
        case .cuadro, .triangulo: malla == nil
        case .mascara: true
        case .circulo, .linea: false
        }
    }

    /// Cuánto se redondea, de 0 a 1; 0 si no lleva o no se puede.
    public var redondeoEfectivo: Double {
        sePuedeRedondear ? min(max(redondeo ?? 0, 0), 1) : 0
    }

    /// El borde como cadena cerrada de tramos, sin redondear: los lados de un cuadro o un triángulo, o la curva
    /// de una máscara. Vacío en círculos y líneas.
    public var tramosDelBorde: [Tramo] {
        switch forma {
        case .mascara: tramosBezier(pts, picos: picos, asas: asas)
        case .cuadro where pts.count == 4, .triangulo where pts.count == 3: (0..<cuantosLados).flatMap { tramos(lado: $0) }
        default: []
        }
    }

    /// El borde con sus esquinas redondeadas (igual que `tramosDelBorde` si no lleva redondeo).
    public var bordeRedondeado: [Tramo] {
        redondear(tramosDelBorde, cuanto: redondeoEfectivo)
    }
}

/// Redondea las esquinas duras de una cadena cerrada de tramos. `cuanto` va de 0 (nada) a 1: el arco de cada
/// esquina llega a la mitad del más corto de sus dos tramos. Una esquina es dura si la curva cambia de dirección
/// ahí (más de unos grados); donde ya pasa suave no se toca.
public func redondear(_ tramos: [Tramo], cuanto: Double) -> [Tramo] {
    let n = tramos.count
    guard n >= 2, cuanto > 0 else { return tramos }
    let k = min(cuanto, 1)
    let largos = tramos.map(\.largo)
    // El radio de la esquina al final de cada tramo (la que comparte con el siguiente); 0 si no es dura.
    let radios: [Double] = (0..<n).map { i in
        let (x, y) = (tramos[i], tramos[(i + 1) % n])
        let (a, b) = (x.direccionAlLlegar, y.direccionAlSalir)
        guard a.x * b.x + a.y * b.y < 0.9962 else { return 0 }  // menos de 5 grados: ya es suave
        return k * 0.5 * min(largos[i], largos[(i + 1) % n])
    }
    var recortados: [Tramo] = []
    var cortes: [(Double, Double)] = []
    for i in 0..<n {
        let t = tramos[i]
        let desde = radios[(i - 1 + n) % n], hasta = radios[i]
        let t0 = desde > 0 ? t.parametro(aLargo: desde) : 0
        let t1 = max(hasta > 0 ? t.parametro(aLargo: largos[i] - hasta) : 1, t0)
        recortados.append(t.parte(t0, t1))
        cortes.append((t0, t1))
    }
    /// La dirección del tramo original en `t`; en una punta donde el asa cae sobre el punto, la de la punta.
    func direccion(_ i: Int, _ t: Double, alLlegar: Bool) -> Punto {
        let d = tramos[i].derivada(t)
        if medida(d) > 1e-9 { return d / medida(d) }
        return alLlegar ? tramos[i].direccionAlLlegar : tramos[i].direccionAlSalir
    }
    var out: [Tramo] = []
    for i in 0..<n {
        let j = (i + 1) % n
        // Un tramo que el redondeo se comió entero ya no aporta nada.
        if recortados[i].largo > 1e-9 { out.append(recortados[i]) }
        guard radios[i] > 0 else { continue }
        let (a, b) = (recortados[i].b, recortados[j].a)
        // Las tangentes del tramo original en los cortes (el pedazo recortado puede medir cero).
        let da = direccion(i, cortes[i].1, alLlegar: true), db = direccion(j, cortes[j].0, alLlegar: false)
        // Arco de círculo que gira lo mismo que la esquina: asas de 4/3·tan(θ/4)·R, con R = r / tan(θ/2).
        let theta = acos(min(max(da.x * db.x + da.y * db.y, -1), 1))
        let r = radios[i]
        let tanMedio = tan(theta / 2)
        let asa = tanMedio > 1e-9 ? 4.0 / 3.0 * tan(theta / 4) * r / tanMedio : r * 2 / 3
        out.append(Tramo(a: a, c1: a + da * asa, c2: b - db * asa, b: b))
    }
    return out
}

private func medida(_ p: Punto) -> Double { (p.x * p.x + p.y * p.y).squareRoot() }

extension Tramo {
    /// Largo aproximado, con 24 cuerdas.
    var largo: Double {
        var l = 0.0
        var p = a
        for k in 1...24 {
            let q = punto(Double(k) / 24)
            l += medida(q - p)
            p = q
        }
        return l
    }

    /// La derivada en `t`.
    func derivada(_ t: Double) -> Punto {
        let s = 1 - t
        return 3 * s * s * (c1 - a) + 6 * s * t * (c2 - c1) + 3 * t * t * (b - c2)
    }

    /// Hacia dónde sale del primer punto, de largo 1. Si un asa cae sobre su punto, la siguiente da la dirección.
    var direccionAlSalir: Punto {
        for d in [c1 - a, c2 - a, b - a] where medida(d) > 1e-9 { return d / medida(d) }
        return Punto(1, 0)
    }

    /// Hacia dónde llega al último punto, de largo 1.
    var direccionAlLlegar: Punto {
        for d in [b - c2, b - c1, b - a] where medida(d) > 1e-9 { return d / medida(d) }
        return Punto(1, 0)
    }

    /// El `t` donde el camino desde el principio mide `l`.
    func parametro(aLargo l: Double) -> Double {
        let pasos = 48
        var andado = 0.0
        var p = a
        for k in 1...pasos {
            let q = punto(Double(k) / Double(pasos))
            let d = medida(q - p)
            if andado + d >= l, d > 0 {
                return (Double(k - 1) + (l - andado) / d) / Double(pasos)
            }
            andado += d
            p = q
        }
        return 1
    }

    /// El pedazo entre `t0` y `t1`, como tramo propio (de Casteljau).
    func parte(_ t0: Double, _ t1: Double) -> Tramo {
        func desde(_ t: Double, _ x: Tramo) -> Tramo {
            // La mitad de [t, 1].
            let ab = x.a + (x.c1 - x.a) * t, bc = x.c1 + (x.c2 - x.c1) * t, cd = x.c2 + (x.b - x.c2) * t
            let abc = ab + (bc - ab) * t, bcd = bc + (cd - bc) * t
            let p = abc + (bcd - abc) * t
            return Tramo(a: p, c1: bcd, c2: cd, b: x.b)
        }
        func hasta(_ t: Double, _ x: Tramo) -> Tramo {
            let ab = x.a + (x.c1 - x.a) * t, bc = x.c1 + (x.c2 - x.c1) * t, cd = x.c2 + (x.b - x.c2) * t
            let abc = ab + (bc - ab) * t, bcd = bc + (cd - bc) * t
            let p = abc + (bcd - abc) * t
            return Tramo(a: x.a, c1: ab, c2: abc, b: p)
        }
        if t0 <= 0, t1 >= 1 { return self }
        let derecha = t0 > 0 ? desde(t0, self) : self
        guard t1 < 1 else { return derecha }
        return hasta(t0 < 1 ? (t1 - t0) / (1 - t0) : 0, derecha)
    }
}

// MARK: De figura a máscara y de regreso

extension Superficie {
    /// La misma forma hecha máscara. Un cuadro o un triángulo sin malla pasan exactos (sus esquinas y puntos
    /// agregados con sus asas); un círculo, con ocho puntos que lo calcan; una línea o una figura con malla, con
    /// puntos tomados de su orilla. El redondeo se queda.
    public func comoMascara() -> Superficie? {
        var r: Superficie
        switch forma {
        case .mascara:
            return nil
        case .cuadro, .triangulo:
            guard pts.count == cuantosLados else { return nil }
            if malla != nil {
                // Con malla, la orilla real sale de la malla: esquinas duras y tres puntos suaves por lado.
                let lados: [(Double, Double, Double, Double)] = [(0, 0, 1, 0), (1, 0, 1, 1), (1, 1, 0, 1), (0, 1, 0, 0)]
                var p: [Punto] = [], duro: [Bool] = []
                for (u0, v0, u1, v1) in lados {
                    for k in 0..<4 {
                        let t = Double(k) / 4
                        p.append(punto(u0 + (u1 - u0) * t, v0 + (v1 - v0) * t))
                        duro.append(k == 0)
                    }
                }
                r = Superficie(forma: .mascara, pts: p, picos: duro)
            } else {
                var p: [Punto] = [], duro: [Bool] = [], a: [Punto?] = []
                for l in 0..<cuantosLados {
                    let esquina = asas?.count == pts.count ? asas![l] : nil
                    p.append(pts[l])
                    a.append(esquina)
                    duro.append(esquina == nil)
                    for nodo in nodos(lado: l) {
                        p.append(nodo.p)
                        a.append(nodo.asa)
                        duro.append(nodo.asa == nil)
                    }
                }
                r = Superficie(forma: .mascara, pts: p, picos: duro, asas: a.contains { $0 != nil } ? a : nil)
            }
        case .circulo:
            guard pts.count == 4 else { return nil }
            // Ocho puntos sobre la elipse; cada asa es la tangente del arco de 45° (κ = 4/3·tan(π/16)) llevada por
            // la misma perspectiva que el contenido.
            let kappa = 4.0 / 3.0 * tan(Double.pi / 16)
            var p: [Punto] = [], a: [Punto?] = []
            for k in 0..<8 {
                let ang = Double(k) * Double.pi / 4
                let (u, v) = (0.5 + 0.5 * cos(ang), 0.5 + 0.5 * sin(ang))
                let (du, dv) = (-0.5 * sin(ang) * kappa, 0.5 * cos(ang) * kappa)
                let centro = punto(u, v)
                p.append(centro)
                a.append((punto(u + du, v + dv) - punto(u - du, v - dv)) / 2)
            }
            r = Superficie(forma: .mascara, pts: p, picos: Array(repeating: false, count: 8), asas: a)
        case .linea:
            guard pts.count == 2 else { return nil }
            if !tieneCurvas {
                r = Superficie(forma: .mascara, pts: contorno(), picos: [true, true, true, true])
            } else {
                // Un lado y el otro de la cinta, con las puntas duras.
                let c = cinta()
                let paso = max(c.count / 10, 1)
                var eje = stride(from: 0, to: c.count, by: paso).map { c[$0] }
                if let ultimo = c.last, eje.last?.u != ultimo.u { eje.append(ultimo) }
                let ida = eje.map { $0.c - $0.n }, vuelta = eje.reversed().map { $0.c + $0.n }
                let duro = ida.indices.map { $0 == 0 || $0 == ida.count - 1 }
                r = Superficie(forma: .mascara, pts: ida + vuelta, picos: duro + duro)
            }
        }
        r.redondeo = redondeo
        return r
    }

    /// La misma forma hecha figura: de tres puntos, un triángulo; de cuatro o más, un cuadro con cuatro de ellos
    /// de esquinas (los más cercanos a las esquinas de lo que ocupa) y los demás como puntos agregados de sus
    /// lados. Las asas (también las automáticas de los puntos que hacen curva) se conservan: la orilla no cambia.
    public func comoFigura() -> Superficie? {
        guard forma == .mascara, pts.count >= 3 else { return nil }
        let n = pts.count
        var p = pts
        var a: [Punto?] = (0..<n).map { k in
            let x = asaEfectiva(.esquina(k))
            return medida(x) > 1e-9 ? x : nil
        }
        // Las figuras van en el sentido de las manecillas (con y hacia abajo): si la máscara va al revés, se
        // recorre al revés y cada asa de salida apunta al otro lado.
        // (con y hacia abajo, `area` da negativo en el sentido de las figuras).
        if area(p) > 0 {
            p.reverse()
            a = a.reversed().map { $0.map { Punto(0, 0) - $0 } }
        }
        func rotar<T>(_ x: [T], _ k: Int) -> [T] { Array(x[k...] + x[..<k]) }
        if n == 3 {
            // La punta es la de más arriba.
            let k = p.indices.min { p[$0].y < p[$1].y } ?? 0
            var r = Superficie(forma: .triangulo, pts: rotar(p, k), asas: rotar(a, k))
            if r.asas?.allSatisfy({ $0 == nil }) ?? true { r.asas = nil }
            r.redondeo = redondeo
            return r
        }
        // Las cuatro esquinas: arriba-izquierda, arriba-derecha, abajo-derecha y abajo-izquierda.
        let criterios: [(Punto) -> Double] = [{ -$0.x - $0.y }, { $0.x - $0.y }, { $0.x + $0.y }, { -$0.x + $0.y }]
        let inicio = p.indices.max { criterios[0](p[$0]) < criterios[0](p[$1]) } ?? 0
        p = rotar(p, inicio)
        a = rotar(a, inicio)
        var esquinas = [0]
        for c in criterios.dropFirst() {
            let desde = esquinas.last! + 1
            let quedan = n - (3 - esquinas.count + 1)
            guard desde <= quedan else { break }
            let k = (desde...quedan).max { c(p[$0]) < c(p[$1]) } ?? desde
            esquinas.append(k)
        }
        if esquinas.count < 4 { esquinas = (0..<4).map { $0 * n / 4 } }
        var nodos: [[Nodo]] = []
        for l in 0..<4 {
            let (i0, i1) = (esquinas[l], l == 3 ? n : esquinas[l + 1])
            nodos.append(((i0 + 1)..<i1).map { Nodo(p[$0], asa: a[$0]) })
        }
        var r = Superficie(forma: .cuadro, pts: esquinas.map { p[$0] },
                           nodos: nodos.contains { !$0.isEmpty } ? nodos : nil)
        let asasDeEsquinas = esquinas.map { a[$0] }
        if asasDeEsquinas.contains(where: { $0 != nil }) { r.asas = asasDeEsquinas }
        r.redondeo = redondeo
        return r
    }
}

extension Mapeo {
    /// Pasa una figura a máscara, o una máscara a figura, con la misma forma. El contenido, los efectos y lo demás
    /// se guardan en la superficie aunque una máscara no los use: al regresarla a figura vuelve con ellos. El borde
    /// difuminado y el invertir se quitan (miden distinto en una y otra). Un nombre de fábrica ("Quad 3") cambia al
    /// de su nueva forma ("Mask 3"). Devuelve si se pudo.
    @discardableResult
    public mutating func convertir(_ id: Int) -> Bool {
        guard let i = indice(id) else { return false }
        let viejo = capas[i].superficie
        guard let nueva = viejo.forma == .mascara ? viejo.comoFigura() : viejo.comoMascara() else { return false }
        let nombres: [Forma: String] = [.cuadro: "Quad", .triangulo: "Triangle", .circulo: "Circle",
                                        .linea: "Line", .mascara: "Mask"]
        if capas[i].nombre == "\(nombres[viejo.forma] ?? "") \(id)" {
            capas[i].nombre = "\(nombres[nueva.forma] ?? "Surface") \(id)"
        }
        capas[i].superficie = nueva
        capas[i].difuminado = 0
        capas[i].invertida = false
        if capas[i].mezcla.esMascara { capas[i].mezcla = .normal }
        return true
    }
}
