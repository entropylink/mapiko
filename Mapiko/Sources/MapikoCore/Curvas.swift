// Puntos agregados y curvas, como los vectores de Illustrator o GIMP, en todas las formas.
// Las esquinas de un cuadro, un triángulo o un círculo siguen siendo las que dan la perspectiva; los puntos que se
// agregan van sobre sus lados, entre una esquina y la siguiente. Cada punto (esquina, agregado o de máscara) puede
// llevar un asa: un vector relativo a él, el de salida; el de entrada es el opuesto, así la curva pasa suave.
// Un lado sin asas ni puntos agregados es recto, y el contenido cae con la perspectiva exacta de siempre.

/// Un punto agregado en un lado, entre dos esquinas (o entre los dos extremos de una línea).
public struct Nodo: Equatable, Sendable, Codable {
    public var p: Punto
    /// El asa de salida, relativa al punto. `nil`: el punto hace esquina y sus tramos salen rectos.
    public var asa: Punto?

    public init(_ p: Punto, asa: Punto? = nil) {
        (self.p, self.asa) = (p, asa)
    }
}

/// Un punto que puede llevar asas: una esquina (o un punto de máscara) o un punto agregado en un lado.
public enum Ancla: Equatable, Hashable, Sendable, Codable {
    case esquina(Int)
    case nodo(Int, Int)
}

extension PuntoDeControl {
    /// El punto dueño de las asas que se ven: el elegido, o el dueño del asa elegida.
    public var ancla: Ancla? {
        switch self {
        case .esquina(let k): .esquina(k)
        case .nodo(let l, let k): .nodo(l, k)
        case .asa(let a, _): a
        case .malla, .agregar, .girar, .escalar: nil
        }
    }
}

extension Superficie {
    /// Cuántos lados tiene: cuatro un cuadro o un círculo (los de su cuadro), tres un triángulo, uno una línea
    /// y uno por punto una máscara.
    public var cuantosLados: Int {
        switch forma {
        case .cuadro, .circulo: 4
        case .triangulo: 3
        case .linea: 1
        case .mascara: pts.count
        }
    }

    /// Los puntos agregados del lado `l` (las máscaras no llevan: sus puntos nuevos son puntos de la máscara).
    public func nodos(lado l: Int) -> [Nodo] {
        guard forma != .mascara, let n = nodos, n.count == cuantosLados, n.indices.contains(l) else { return [] }
        return n[l]
    }

    /// Si algún lado deja de ser recto. Sin curvas, todo se dibuja como siempre.
    public var tieneCurvas: Bool {
        guard forma != .mascara else { return false }
        let conNodos = nodos?.contains { !$0.isEmpty } ?? false
        let conAsas = asas?.count == pts.count && asas!.contains { $0 != nil }
        return conNodos || conAsas
    }

    /// El asa de un punto como se usa: la que se le puso, o en una máscara la automática (sigue a sus vecinos)
    /// si no es pico. Cero si no tiene.
    public func asaEfectiva(_ a: Ancla) -> Punto {
        switch a {
        case .esquina(let k):
            guard pts.indices.contains(k) else { return .zero }
            if asas?.count == pts.count, let asa = asas![k] { return asa }
            guard forma == .mascara, !picosCompletos[k] else { return .zero }
            let n = pts.count
            return (pts[(k + 1) % n] - pts[(k - 1 + n) % n]) / 6
        case .nodo(let l, let k):
            let n = nodos(lado: l)
            return n.indices.contains(k) ? n[k].asa ?? .zero : .zero
        }
    }

    /// Los puntos del lado `l` en orden con su asa: la esquina de donde sale, los agregados y la esquina a donde llega.
    func anclas(lado l: Int) -> [(p: Punto, asa: Punto)] {
        let n = pts.count
        let (a, b) = (l, forma == .linea ? 1 : (l + 1) % n)
        var out = [(pts[a], asaEfectiva(.esquina(a)))]
        out += nodos(lado: l).map { ($0.p, $0.asa ?? .zero) }
        out.append((pts[b], asaEfectiva(.esquina(b))))
        return out
    }

    /// Los tramos de bezier del lado `l`, de su primera esquina a la siguiente.
    public func tramos(lado l: Int) -> [Tramo] {
        guard l >= 0, l < cuantosLados, pts.count >= 2 else { return [] }
        let an = anclas(lado: l)
        return (0..<an.count - 1).map { i in
            let (x, y) = (an[i], an[i + 1])
            return Tramo(a: x.p, c1: x.p + x.asa, c2: y.p - y.asa, b: y.p)
        }
    }

    /// El lado `l` como polilínea, `pasos` puntos por tramo, con sus dos extremos.
    func muestras(lado l: Int, pasos: Int = 16) -> [Punto] {
        let ts = tramos(lado: l)
        var out: [Punto] = []
        for t in ts {
            for k in 0..<pasos { out.append(t.punto(Double(k) / Double(pasos))) }
        }
        if let ultimo = ts.last { out.append(ultimo.b) }
        return out
    }

    /// Dónde va cada + del editor: a la mitad de cada tramo que mide al menos `minimo` pixeles.
    public func marcasParaAgregar(minimo: Double) -> [(lado: Int, tramo: Int, p: Punto)] {
        var out: [(Int, Int, Punto)] = []
        for l in 0..<cuantosLados {
            for (i, t) in tramos(lado: l).enumerated() {
                let d = t.b - t.a
                if (d * d).sum() >= minimo * minimo { out.append((l, i, t.punto(0.5))) }
            }
        }
        return out
    }

    /// Dónde está un punto que se puede agarrar. `nil` si ya no existe.
    public func posicion(_ c: PuntoDeControl) -> Punto? {
        switch c {
        case .esquina(let k):
            return pts.indices.contains(k) ? pts[k] : nil
        case .nodo(let l, let k):
            let n = nodos(lado: l)
            return n.indices.contains(k) ? n[k].p : nil
        case .malla(let i, let j):
            guard let m = malla, i >= 0, j >= 0, i < m.nx, j < m.ny else { return nil }
            return posMalla(i, j)
        case .asa(let a, let salida):
            guard let p = posicion(a.punto) else { return nil }
            let asa = asaEfectiva(a)
            return salida ? p + asa : p - asa
        case .agregar(let l, let t):
            let ts = tramos(lado: l)
            return ts.indices.contains(t) ? ts[t].punto(0.5) : nil
        case .girar, .escalar:
            // Dependen de qué tan lejos se dibujan (ver manijas): no son un lugar de la superficie.
            return nil
        }
    }

    /// Las asas que se ven de un punto: las dos, menos en los extremos de una línea (solo la que va hacia adentro)
    /// y menos las que miden casi nada.
    public func asasVisibles(_ a: Ancla) -> [Bool] {
        let asa = asaEfectiva(a)
        guard (asa * asa).sum() > 1e-6 else { return [] }
        if forma == .linea, case .esquina(let k) = a { return [k == 0] }
        return [true, false]
    }

    /// Todo lo que se puede agarrar de la superficie elegida con su lugar: la malla, los +, las asas del punto
    /// elegido, los puntos agregados y las esquinas. Gana el más cercano; si empatan, el último de la lista.
    public func agarraderas(elegido: PuntoDeControl?, minimo: Double) -> [(PuntoDeControl, Punto)] {
        var out: [(PuntoDeControl, Punto)] = []
        if let m = malla {
            for j in 0..<m.ny {
                for i in 0..<m.nx { out.append((.malla(i, j), posMalla(i, j))) }
            }
        }
        out += marcasParaAgregar(minimo: minimo).map { (.agregar($0.lado, $0.tramo), $0.p) }
        if let a = elegido?.ancla, let p = posicion(a.punto) {
            let asa = asaEfectiva(a)
            for salida in asasVisibles(a) { out.append((.asa(a, salida: salida), salida ? p + asa : p - asa)) }
        }
        for l in 0..<cuantosLados {
            for (k, n) in nodos(lado: l).enumerated() { out.append((.nodo(l, k), n.p)) }
        }
        out += pts.enumerated().map { (.esquina($0.offset), $0.element) }
        return out
    }

    /// La misma superficie movida entera.
    public func desplazada(_ d: Punto) -> Superficie {
        var s = self
        s.pts = pts.map { $0 + d }
        s.nodos = nodos?.map { lado in lado.map { Nodo($0.p + d, asa: $0.asa) } }
        return s
    }

    /// El asa automática de un punto del lado: sigue la dirección de sus vecinos, como la curva de una máscara.
    func asaAutomatica(_ a: Ancla) -> Punto {
        switch a {
        case .esquina(let k):
            let n = pts.count
            if forma == .linea {
                let todos = anclas(lado: 0).map(\.p)
                return k == 0 ? (todos[1] - todos[0]) / 3 : (todos[todos.count - 1] - todos[todos.count - 2]) / 3
            }
            let antes = nodos(lado: (k - 1 + n) % n).last?.p ?? pts[(k - 1 + n) % n]
            let despues = nodos(lado: k).first?.p ?? pts[(k + 1) % n]
            return (despues - antes) / 6
        case .nodo(let l, let k):
            let todos = anclas(lado: l).map(\.p)
            return (todos[k + 2] - todos[k]) / 6
        }
    }
}

extension Ancla {
    public var punto: PuntoDeControl {
        switch self {
        case .esquina(let k): .esquina(k)
        case .nodo(let l, let k): .nodo(l, k)
        }
    }
}

// MARK: Cómo cae el contenido

/// Un lado ya muestreado, recorrido por su largo: `en(0.5)` es la mitad del camino, no la mitad de los tramos.
struct Borde: Sendable {
    let puntos: [Punto]
    let largo: [Double]

    init(_ puntos: [Punto]) {
        self.puntos = puntos
        var acumulado = [0.0]
        for i in 1..<max(puntos.count, 1) {
            let d = puntos[i] - puntos[i - 1]
            acumulado.append(acumulado[i - 1] + (d * d).sum().squareRoot())
        }
        let total = acumulado.last ?? 0
        largo = total < 1e-12
            ? puntos.indices.map { Double($0) / Double(max(puntos.count - 1, 1)) }
            : acumulado.map { $0 / total }
    }

    func en(_ t: Double) -> Punto {
        guard puntos.count > 1 else { return puntos.first ?? .zero }
        let t = min(max(t, 0), 1)
        var (lo, hi) = (0, largo.count - 1)
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if largo[mid] <= t { lo = mid } else { hi = mid }
        }
        let tramo = largo[hi] - largo[lo]
        let k = tramo < 1e-12 ? 0 : (t - largo[lo]) / tramo
        return puntos[lo] + k * (puntos[hi] - puntos[lo])
    }
}

extension Homografia {
    /// Al revés: de un pixel al (u, v) del contenido. `nil` si cae en el horizonte de la perspectiva.
    public func inversa(_ p: Punto) -> Punto? {
        let (x, y) = (p.x, p.y)
        let uu = (e - f * h) * x + (c * h - b) * y + (b * f - c * e)
        let vv = (f * g - d) * x + (a - c * g) * y + (c * d - a * f)
        let ww = (d * h - e * g) * x + (b * g - a * h) * y + (a * e - b * d)
        guard abs(ww) > 1e-12 else { return nil }
        return Punto(uu / ww, vv / ww)
    }
}

/// Cómo cae el contenido sobre un cuadro o un círculo. Sin lados curvos, la perspectiva de las cuatro esquinas
/// (más la malla). Con lados curvos, cada lado se lleva al cuadro del contenido con la perspectiva al revés, se
/// rellena entre los cuatro con un parche de Coons y se regresa por la perspectiva: un lado recto sigue siendo
/// perspectiva exacta y uno curvo dobla el contenido con él.
public struct Colocacion: Sendable {
    let pts: [Punto]
    let h: Homografia?
    let malla: Malla?
    /// Los cuatro lados en el cuadro del contenido (o en pixeles si no hay perspectiva). `nil` si son rectos.
    let lados: [Borde]?

    init(_ s: Superficie) {
        pts = s.pts
        malla = s.malla
        let h = s.pts.count == 4 ? Homografia(s.pts) : nil
        guard s.tieneCurvas, s.pts.count == 4 else {
            (self.h, lados) = (h, nil)
            return
        }
        let muestras = (0..<4).map { s.muestras(lado: $0) }
        if let h, case let enUV = muestras.map({ $0.compactMap(h.inversa) }),
           zip(enUV, muestras).allSatisfy({ $0.count == $1.count }) {
            (self.h, lados) = (h, enUV.map(Borde.init))
        } else {
            (self.h, lados) = (nil, muestras.map(Borde.init))
        }
    }

    func coons(_ s: Double, _ t: Double) -> Punto {
        guard let l = lados else { return Punto(s, t) }
        let (c0, c1, d0, d1) = (l[0].en(s), l[2].en(1 - s), l[3].en(1 - t), l[1].en(t))
        let (p00, p10, p11, p01) = (l[0].en(0), l[1].en(0), l[2].en(0), l[3].en(0))
        let lineas = (1 - t) * c0 + t * c1 + (1 - s) * d0 + s * d1
        let esquinas = (1 - s) * (1 - t) * p00 + s * (1 - t) * p10 + (1 - s) * t * p01 + s * t * p11
        return lineas - esquinas
    }

    public func punto(_ u: Double, _ v: Double) -> Punto {
        var p: Punto
        if lados != nil {
            let q = coons(u, v)
            p = h.map { $0.aplicar(q.x, q.y) } ?? q
        } else {
            p = mapear(pts, u, v, con: h)
        }
        if let malla { p += malla.desplazamiento(u, v) }
        return p
    }

    /// El w de la perspectiva en ese punto, para que la GPU interpole el contenido sin torcerlo.
    public func w(_ u: Double, _ v: Double) -> Double {
        guard let h else { return 1 }
        guard lados != nil else { return h.w(u, v) }
        let q = coons(u, v)
        return h.w(q.x, q.y)
    }
}

extension Superficie {
    public func colocacion() -> Colocacion {
        Colocacion(self)
    }

    /// Triángulo con lados curvos: el punto (s, t) de un parche de Coons cuyo lado de arriba es la punta.
    /// `t` baja de la punta a la base y `s` va de la esquina 2 a la 1; con lados rectos es el triángulo de siempre.
    func puntoDeTriangulo(_ s: Double, _ t: Double, lados: [Borde]) -> Punto {
        let (d1, c1, d0) = (lados[0].en(t), lados[1].en(1 - s), lados[2].en(1 - t))
        return t * c1 + (1 - s) * d0 + s * d1 - t * ((1 - s) * pts[2] + s * pts[1])
    }

    /// El eje de una línea curva con el (u) de cada muestra a lo largo, y la normal hacia el lado v = 1.
    func cinta() -> [(c: Punto, n: Punto, u: Double)] {
        let eje = muestras(lado: 0)
        let borde = Borde(eje)
        let medio = (grosor ?? 10) / 2
        var out: [(Punto, Punto, Double)] = []
        var anterior = Punto(0, medio)
        for i in eje.indices {
            let t = eje[min(i + 1, eje.count - 1)] - eje[max(i - 1, 0)]
            let l = (t * t).sum().squareRoot()
            let n = l < 1e-9 ? anterior : Punto(-t.y, t.x) / l * medio
            anterior = n
            out.append((eje[i], n, borde.largo[i]))
        }
        return out
    }
}

// MARK: Editar puntos

extension Mapeo {
    /// El + del editor: un punto nuevo a la mitad del tramo `t` del lado `l`. Devuelve el punto nuevo, para
    /// seguir arrastrándolo. En un tramo curvo el punto nuevo lleva el asa que mantiene la curva.
    @discardableResult
    public mutating func agregar(_ id: Int, lado l: Int, tramo t: Int) -> PuntoDeControl? {
        guard let i = indice(id) else { return nil }
        var s = capas[i].superficie
        if s.forma == .mascara {
            return agregarPunto(id, despuesDe: l).map { .esquina($0) }
        }
        let ts = s.tramos(lado: l)
        guard ts.indices.contains(t) else { return nil }
        let tr = ts[t]
        let recto = tr.c1 == tr.a && tr.c2 == tr.b
        let nodo = Nodo(tr.punto(0.5), asa: recto ? nil : 0.125 * (tr.b + tr.c2 - tr.c1 - tr.a))
        var nodos = s.nodos?.count == s.cuantosLados ? s.nodos! : Array(repeating: [], count: s.cuantosLados)
        nodos[l].insert(nodo, at: t)
        s.nodos = nodos
        capas[i].superficie = s
        return .nodo(l, t)
    }

    /// Si un punto se puede quitar: los agregados sí; las esquinas no (dan la perspectiva), salvo en una
    /// máscara que conserve tres puntos.
    public func sePuedeQuitar(_ id: Int, _ p: PuntoDeControl) -> Bool {
        guard let s = capa(id)?.superficie, s.posicion(p) != nil else { return false }
        switch p {
        case .nodo: return true
        case .esquina: return s.forma == .mascara && s.pts.count > 3
        default: return false
        }
    }

    public mutating func quitar(_ id: Int, _ p: PuntoDeControl) {
        guard sePuedeQuitar(id, p), let i = indice(id) else { return }
        switch p {
        case .nodo(let l, let k):
            capas[i].superficie.nodos![l].remove(at: k)
            if capas[i].superficie.nodos!.allSatisfy(\.isEmpty) { capas[i].superficie.nodos = nil }
        case .esquina(let k):
            quitarPunto(id, k)
        default:
            break
        }
    }

    /// Si el punto hace curva suave (tiene asas) o esquina.
    public func esCurva(_ id: Int, _ a: Ancla) -> Bool {
        guard let s = capa(id)?.superficie else { return false }
        let asa = s.asaEfectiva(a)
        return (asa * asa).sum() > 1e-12
    }

    /// El punto pasa de esquina a curva suave (con asas que siguen a sus vecinos), o de curva a esquina.
    public mutating func alternarCurva(_ id: Int, _ a: Ancla) {
        guard let i = indice(id), capas[i].superficie.posicion(a.punto) != nil else { return }
        let curva = esCurva(id, a)
        var s = capas[i].superficie
        switch a {
        case .esquina(let k) where s.forma == .mascara:
            var picos = s.picosCompletos
            picos[k] = curva
            s.picos = picos
            if s.asas?.count == s.pts.count { s.asas![k] = nil }
        case .esquina(let k):
            var asas = s.asas?.count == s.pts.count ? s.asas! : Array(repeating: nil, count: s.pts.count)
            asas[k] = curva ? nil : s.asaAutomatica(a)
            s.asas = asas.contains { $0 != nil } ? asas : nil
        case .nodo(let l, let k):
            s.nodos![l][k].asa = curva ? nil : s.asaAutomatica(a)
        }
        capas[i].superficie = s
    }
}
