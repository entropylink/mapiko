// Live Paint: lo que se pinta con el dedo o el Pencil y se proyecta mientras se pinta.
// Un trazo guarda solo por dónde pasó la mano; cómo se ve en cada instante (las rayitas que avanzan, la sangre
// que escurre, las partículas que se despiden) sale de aquí, de `primitivas(de:en:senales:)`, en figuras simples
// (líneas, polígonos, círculos) que la app pinta con Core Graphics. Todo depende solo del tiempo: el mismo trazo
// a la misma hora se ve igual en el proyector, en el lienzo del iPad y en la miniatura.
import Foundation

/// Unidades del lienzo: el alto mide 1 y el ancho `aspecto`. Y crece hacia abajo.
public struct Pintura: Equatable, Sendable, Codable {
    /// Ancho entre alto: el de la superficie donde se pintó, para que no se estire.
    public var aspecto: Double
    /// RGBA; `nil` es transparente (en el proyector, negro que deja ver lo de abajo).
    public var fondo: [Double]?
    public var trazos: [Trazo]

    public init(aspecto: Double = 16.0 / 9.0, fondo: [Double]? = nil, trazos: [Trazo] = []) {
        (self.aspecto, self.fondo, self.trazos) = (aspecto, fondo, trazos)
    }

    /// Cada cuánto cambia lo que se ve, en cuadros por segundo; 0 si no se mueve nada.
    public var cuadrosPorSegundo: Double {
        trazos.map(\.cuadrosPorSegundo).max() ?? 0
    }
}

public enum Pincel: String, CaseIterable, Sendable, Codable {
    /// Los de siempre.
    case pluma, marcador, aerosol, neon
    /// Los que viven: rayitas que avanzan, tinta que sangra, línea doble que tiembla y partículas que se despiden.
    case rayitas, sangre, doble, particulas
    /// Borra lo que hay debajo, también lo que se mueve.
    case goma

    /// El movimiento con el que empieza.
    public var movimientoNatural: Movimiento {
        switch self {
        case .rayitas: .avanzar
        case .sangre, .doble: .hervir
        default: .quieto
        }
    }

    /// Se anima aunque el trazo esté quieto: las gotas escurren y las partículas salen.
    public var seAnimaSolo: Bool { self == .sangre || self == .particulas }
}

public enum Movimiento: String, CaseIterable, Sendable, Codable {
    case quieto
    /// Se vuelve a dibujar 12 veces por segundo, cada vez un poco distinto, como animación a mano.
    case hervir
    /// Una onda que corre a lo largo del trazo.
    case ondular
    /// El dibujo del trazo corre por la línea: las rayitas marchan, el grosor viaja.
    case avanzar
    /// Engorda y adelgaza al pulso (o al golpe de la música).
    case latir
    /// Todo el trazo flota despacio en círculos.
    case flotar
}

/// Las figuras de la barra: se guardan como un trazo más, así que se pintan y se mueven con cualquier pincel.
public enum Figura: String, CaseIterable, Sendable, Codable {
    case linea, rectangulo, elipse, triangulo, estrella

    /// El contorno de la figura que cabe entre `a` y `b` (en la línea, de `a` a `b`), con puntos seguidos para que
    /// pueda ondular. Las esquinas quedan exactas.
    public func contorno(de a: Punto, a b: Punto) -> (puntos: [Punto], cerrado: Bool) {
        let (x0, x1, y0, y1) = (min(a.x, b.x), max(a.x, b.x), min(a.y, b.y), max(a.y, b.y))
        let centro = Punto((x0 + x1) / 2, (y0 + y1) / 2)
        let radio = Punto((x1 - x0) / 2, (y1 - y0) / 2)
        switch self {
        case .linea:
            return (picar([a, b], cerrado: false), false)
        case .rectangulo:
            return (picar([Punto(x0, y0), Punto(x1, y0), Punto(x1, y1), Punto(x0, y1)], cerrado: true), true)
        case .triangulo:
            return (picar([Punto(centro.x, y0), Punto(x1, y1), Punto(x0, y1)], cerrado: true), true)
        case .elipse:
            let n = 96
            return ((0..<n).map { i in
                let t = Double(i) / Double(n) * 2 * .pi
                return centro + radio * Punto(cos(t), sin(t))
            }, true)
        case .estrella:
            let picos = (0..<10).map { i in
                let t = Double(i) / 10 * 2 * .pi - .pi / 2
                let r = i % 2 == 0 ? 1.0 : 0.42
                return centro + radio * r * Punto(cos(t), sin(t))
            }
            return (picar(picos, cerrado: true), true)
        }
    }

    /// Mete puntos cada 0.01 en cada lado (sin perder las esquinas).
    private func picar(_ esquinas: [Punto], cerrado: Bool) -> [Punto] {
        var r: [Punto] = []
        let lados = cerrado ? esquinas.count : esquinas.count - 1
        for i in 0..<lados {
            let (p, q) = (esquinas[i], esquinas[(i + 1) % esquinas.count])
            let n = max(1, Int((longitud(q - p) / 0.01).rounded(.up)))
            for k in 0..<n { r.append(p + (q - p) * (Double(k) / Double(n))) }
        }
        if !cerrado, let u = esquinas.last { r.append(u) }
        return r
    }
}

public struct Trazo: Equatable, Sendable, Codable {
    public var pincel: Pincel
    /// En unidades del lienzo.
    public var puntos: [Punto]
    /// De 0 a 1, una por punto (la presión del Pencil); `nil` es todo a 1.
    public var presiones: [Double]?
    /// RGBA de 0 a 1. La alfa es la opacidad de todo el trazo.
    public var color: [Double]
    /// En fracción del alto del lienzo.
    public var grosor: Double
    public var movimiento: Movimiento
    /// 1 es la velocidad normal.
    public var velocidad = 1.0
    /// Qué tanto se mueve; 1 es lo normal.
    public var intensidad = 1.0
    /// La señal de la música que empuja el movimiento y el grosor; `nil` no oye nada.
    public var senal: Senal?
    /// Una figura cerrada: el último punto se une con el primero.
    public var cerrado = false
    /// Una figura rellena del color del trazo.
    public var relleno = false
    /// Hace distinto cada trazo aunque se pinte igual.
    public var semilla: UInt32

    public init(pincel: Pincel, puntos: [Punto], presiones: [Double]? = nil, color: [Double], grosor: Double,
                movimiento: Movimiento? = nil, semilla: UInt32) {
        (self.pincel, self.puntos, self.presiones, self.color, self.grosor, self.semilla) =
            (pincel, puntos, presiones, color, grosor, semilla)
        self.movimiento = movimiento ?? pincel.movimientoNatural
    }

    /// No cambia con el tiempo: se puede pintar una vez y guardar.
    public var estatico: Bool { cuadrosPorSegundo == 0 }

    public var cuadrosPorSegundo: Double {
        if pincel == .goma { return 0 }
        if senal != nil || pincel.seAnimaSolo { return 30 }
        switch movimiento {
        case .quieto: return 0
        case .hervir: return min(12 * max(velocidad, 0.25), 30)
        default: return 30
        }
    }
}

// MARK: Lo que se pinta

/// Una figura simple, en unidades del lienzo. El color es RGBA; su alfa va por dentro del trazo (la opacidad
/// del trazo entero se aplica encima, a todo junto).
public enum Primitiva: Equatable, Sendable, Codable {
    /// Una línea de grosor fijo con puntas y uniones redondas.
    case linea([Punto], grosor: Double, color: [Double])
    case poligono([Punto], color: [Double])
    /// Círculos rellenos de un mismo color.
    case circulos([Punto], radios: [Double], color: [Double])
}

/// Lo de un trazo en un instante: se pinta junto y luego, entero, con su opacidad (o borrando, si es la goma).
public struct TrazoPintado: Equatable, Sendable, Codable {
    public var primitivas: [Primitiva]
    public var opacidad: Double
    public var borra: Bool
}

/// Cómo se ve `t` a los `tiempo` segundos, con la música en `senales` (de 0 a 1).
public func primitivas(de t: Trazo, en tiempo: Double, senales: [Senal: Double] = [:]) -> TrazoPintado {
    let opacidad = t.color.count > 3 ? t.color[3] : 1
    let color = Array((t.color + [1, 1, 1]).prefix(3)) + [1]
    var p = Pintor(t, tiempo: tiempo, senales: senales)
    let figuras = p.pintar(color: color)
    return TrazoPintado(primitivas: figuras, opacidad: opacidad, borra: t.pincel == .goma)
}

/// Todo lo de una pintura en un instante, en orden.
public func primitivas(de p: Pintura, en tiempo: Double, senales: [Senal: Double] = [:]) -> [TrazoPintado] {
    p.trazos.map { primitivas(de: $0, en: tiempo, senales: senales) }
}

private struct Pintor {
    let t: Trazo
    let tiempo: Double
    /// El grosor ya con el pulso y la música.
    var w: Double
    /// Cuánto se mueve (intensidad por música).
    let fuerza: Double
    /// La semilla de lo que hierve: cambia con cada cuadro si el trazo hierve.
    let semillaDelCuadro: UInt32
    /// Cuánto ha corrido el dibujo por la línea (avanzar).
    let fase: Double
    /// La línea ya movida, con un punto cada `paso`.
    var pts: [Punto] = []
    var normales: [Punto] = []
    var presion: [Double] = []
    var s: [Double] = []

    init(_ t: Trazo, tiempo: Double, senales: [Senal: Double]) {
        // La goma no se mueve: lo que borra se queda borrado.
        var t = t
        if t.pincel == .goma { (t.movimiento, t.senal) = (.quieto, nil) }
        self.t = t
        self.tiempo = tiempo
        let musica = t.senal.map { min(max(senales[$0] ?? 0, 0), 1) }
        fuerza = max(t.intensidad, 0) * (musica.map { 0.15 + 1.85 * $0 } ?? 1)
        var w = max(t.grosor, 0.0005)
        if t.movimiento == .latir {
            let pulso = musica ?? (0.5 + 0.5 * sin(2 * .pi * tiempo * t.velocidad * 1.2))
            w *= 1 + 0.8 * max(t.intensidad, 0) * pulso
        } else if let m = musica {
            w *= 1 + 0.6 * m
        }
        self.w = w
        if t.movimiento == .hervir {
            let paso = Int((tiempo * 12 * max(t.velocidad, 0.05)).rounded(.down))
            semillaDelCuadro = mezclar(t.semilla, paso)
        } else {
            semillaDelCuadro = t.semilla
        }
        fase = t.movimiento == .avanzar ? tiempo * t.velocidad * 0.12 : 0
        remuestrear()
        mover()
    }

    // MARK: La línea

    /// Un punto cada tanto, con su presión y su distancia desde el inicio.
    private mutating func remuestrear() {
        var entrada = t.puntos
        var pres = t.presiones ?? []
        if pres.count != entrada.count { pres = Array(repeating: 1, count: entrada.count) }
        if t.cerrado, let a = entrada.first, entrada.count > 2 {
            entrada.append(a)
            pres.append(pres[0])
        }
        guard let primero = entrada.first else { return }
        let paso = max(t.grosor * 0.35, 0.0015)
        pts = [primero]
        presion = [pres[0]]
        s = [0]
        var recorrido = 0.0
        var falta = paso
        for i in 1..<max(entrada.count, 1) {
            var a = entrada[i - 1]
            let b = entrada[i]
            var largo = longitud(b - a)
            var pa = pres[i - 1]
            while largo >= falta, largo > 0 {
                let k = falta / largo
                let q = a + (b - a) * k
                let pq = pa + (pres[i] - pa) * k
                recorrido += falta
                pts.append(q)
                presion.append(pq)
                s.append(recorrido)
                a = q
                pa = pq
                largo -= falta
                falta = paso
            }
            falta -= largo
            recorrido += largo
        }
        // El final exacto, si quedó lejos del último.
        if let u = entrada.last, let ultimo = pts.last, longitud(u - ultimo) > paso * 0.25 {
            s.append(s[s.count - 1] + longitud(u - ultimo))
            pts.append(u)
            presion.append(pres[pres.count - 1])
        }
        normales = pts.indices.map { i in
            let a = pts[max(i - 1, 0)], b = pts[min(i + 1, pts.count - 1)]
            let d = b - a
            let l = longitud(d)
            return l > 0 ? Punto(-d.y / l, d.x / l) : Punto(0, -1)
        }
    }

    /// Mueve la línea según su movimiento.
    private mutating func mover() {
        let w = t.grosor
        switch t.movimiento {
        case .hervir:
            let a = 0.35 * w * fuerza
            for i in pts.indices {
                let u = s[i] / (6 * w)
                pts[i] += a * Punto(ruido(u, semillaDelCuadro), ruido(u, semillaDelCuadro &+ 101))
            }
        case .ondular:
            let a = 0.9 * w * fuerza
            let onda = 14 * w
            for i in pts.indices {
                pts[i] += normales[i] * (a * sin(2 * .pi * (s[i] / onda - tiempo * t.velocidad)))
            }
        case .flotar:
            let a = 0.03 * fuerza
            let fi = azar(t.semilla, 7) * 2 * .pi
            let d = a * Punto(cos(2 * .pi * tiempo * t.velocidad * 0.25 + fi), sin(2 * .pi * tiempo * t.velocidad * 0.31 + fi * 1.7))
            for i in pts.indices { pts[i] += d }
        case .quieto, .avanzar, .latir:
            break
        }
    }

    /// El punto y la normal a la distancia `d` del inicio.
    private func en(_ d: Double) -> (p: Punto, n: Punto)? {
        guard let ultimo = s.last, !pts.isEmpty else { return nil }
        guard d >= 0, d <= ultimo else { return nil }
        var (lo, hi) = (0, s.count - 1)
        while hi - lo > 1 {
            let m = (lo + hi) / 2
            if s[m] <= d { lo = m } else { hi = m }
        }
        let tramo = s[hi] - s[lo]
        let k = tramo > 0 ? (d - s[lo]) / tramo : 0
        return (pts[lo] + (pts[hi] - pts[lo]) * k, normales[k < 0.5 ? lo : hi])
    }

    /// Los puntos de la línea entre dos distancias.
    private func tramo(_ d0: Double, _ d1: Double) -> [Punto] {
        guard let a = en(max(d0, 0)), let b = en(min(d1, s.last ?? 0)) else { return [] }
        var r = [a.p]
        for i in s.indices where s[i] > d0 && s[i] < d1 { r.append(pts[i]) }
        r.append(b.p)
        return r
    }

    /// La línea con el grosor cambiando punto a punto, partida en pedazos de grosor parecido (se ven iguales y
    /// se pintan de un jalón).
    private func lineaVariable(_ grosor: (Int) -> Double, color: [Double]) -> [Primitiva] {
        guard pts.count > 1 else { return [] }
        var r: [Primitiva] = []
        var actual = [pts[0]]
        var g = grosor(0)
        for i in 1..<pts.count {
            actual.append(pts[i])
            let gi = grosor(i)
            if abs(gi - g) > max(g * 0.08, 0.0004) || i == pts.count - 1 {
                r.append(.linea(actual, grosor: (g + gi) / 2, color: color))
                actual = [pts[i]]
                g = gi
            }
        }
        return r
    }

    // MARK: Los pinceles

    mutating func pintar(color: [Double]) -> [Primitiva] {
        guard let largo = s.last, !pts.isEmpty else { return [] }
        var r: [Primitiva] = []
        if t.relleno, t.cerrado, pts.count > 2 {
            r.append(.poligono(pts, color: color))
        }
        // Un toque sin arrastrar: un punto (las partículas, además, salen de ahí).
        if largo < w * 0.25 {
            if t.pincel != .particulas {
                r.append(.circulos([pts[0]], radios: [w / 2], color: color))
                return r
            }
        }
        // El grosor que viaja por la línea cuando avanza un pincel normal.
        let viaja: (Int) -> Double = { [s, fase, w] i in
            fase == 0 ? 1 : 0.55 + 0.45 * sin(2 * .pi * (s[i] - fase) / (10 * w))
        }
        switch t.pincel {
        case .pluma, .goma:
            r += lineaVariable({ [presion, w] i in w * (0.3 + 0.7 * presion[i]) * viaja(i) }, color: color)
            if pts.count == 1 { r.append(.circulos([pts[0]], radios: [w / 2], color: color)) }
        case .marcador:
            let translucido = Array(color.prefix(3)) + [0.7]
            if fase == 0 {
                r.append(.linea(pts, grosor: w, color: translucido))
            } else {
                r += lineaVariable({ [w] i in w * viaja(i) }, color: translucido)
            }
        case .aerosol:
            r += aerosol(color: color, largo: largo)
        case .neon:
            let blanco = color.prefix(3).map { 0.45 + 0.55 * $0 } + [1]
            for (k, a) in [(3.4, 0.08), (2.2, 0.16), (1.4, 0.32)] {
                r += lineaVariable({ [w] i in w * k * viaja(i) }, color: Array(color.prefix(3)) + [a])
            }
            r += lineaVariable({ [w] i in w * 0.7 * viaja(i) }, color: blanco)
            r += lineaVariable({ [w] i in w * 0.28 * viaja(i) }, color: [1, 1, 1, 0.9])
        case .rayitas:
            r += rayitas(color: color, largo: largo)
        case .sangre:
            r += sangre(color: color, largo: largo)
        case .doble:
            r += doble(color: color)
        case .particulas:
            r += particulas(color: color, largo: largo)
        }
        return r
    }

    /// Las celdas del dibujo que caen dentro de la línea: el dibujo está pegado a `s - fase`, así corre cuando
    /// el trazo avanza. Da la celda y su distancia en la línea.
    private func celdas(cada c: Double, largo: Double) -> [(k: Int, d: Double)] {
        guard c > 0 else { return [] }
        let primera = Int(((0 - fase) / c).rounded(.down))
        let ultima = Int(((largo - fase) / c).rounded(.up))
        guard ultima - primera < 200_000 else { return [] }
        return (primera...ultima).map { ($0, Double($0) * c + fase) }
    }

    private func aerosol(color: [Double], largo: Double) -> [Primitiva] {
        var centros: [Punto] = []
        var radios: [Double] = []
        for (k, d) in celdas(cada: w * 0.2, largo: largo) {
            for j in 0..<3 {
                let base = d + azar(semillaDelCuadro, k, j * 4) * w * 0.2
                guard let q = en(base) else { continue }
                let r = w * 1.1 * sqrt(azar(semillaDelCuadro, k, j * 4 + 1))
                let a = azar(semillaDelCuadro, k, j * 4 + 2) * 2 * .pi
                centros.append(q.p + r * Punto(cos(a), sin(a)))
                radios.append(w * (0.05 + 0.07 * azar(semillaDelCuadro, k, j * 4 + 3)))
            }
        }
        return [.circulos(centros, radios: radios, color: color)]
    }

    /// Guiones redondos que siguen la curva: 3 grosores de largo y 3.5 de hueco.
    private func rayitas(color: [Double], largo: Double) -> [Primitiva] {
        let periodo = 6.5 * w
        let guion = 3 * w
        var r: [Primitiva] = []
        for (_, d) in celdas(cada: periodo, largo: largo) {
            let (a, b) = (max(d, 0), min(d + guion, largo))
            guard b > a else { continue }
            let pedazo = tramo(a, b)
            if pedazo.count > 1 { r.append(.linea(pedazo, grosor: w, color: color)) }
        }
        return r
    }

    /// Tinta gruesa con grumos en la orilla que hierven, y gotas que escurren hacia abajo, se sueltan y caen.
    private func sangre(color: [Double], largo: Double) -> [Primitiva] {
        let sc = semillaDelCuadro
        var r = lineaVariable({ [s, w, fase] i in
            w * (0.85 + 0.35 * ruido((s[i] - fase) / (3 * w), sc))
        }, color: color)
        // Grumos pegados a la orilla.
        var centros: [Punto] = []
        var radios: [Double] = []
        for (k, d) in celdas(cada: w * 1.1, largo: largo) where azar(sc, k, 1) < 0.55 {
            guard let q = en(d) else { continue }
            let lado = azar(sc, k, 2) < 0.5 ? -1.0 : 1.0
            centros.append(q.p + q.n * (lado * w * (0.35 + 0.2 * azar(sc, k, 3))))
            radios.append(w * (0.14 + 0.28 * azar(sc, k, 4)))
        }
        // Las gotas no hierven: cada una tiene su lugar fijo en la línea y su ritmo.
        let semilla = t.semilla
        let vel = max(t.velocidad, 0.05)
        for (k, d) in celdas(cada: w * 3.2, largo: largo) where azar(semilla, k, 10) < 0.6 {
            guard let borde = en(d) else { continue }
            // Cuelgan de la orilla de abajo.
            let q = (p: borde.p + Punto(0, w * 0.35), n: borde.n)
            let periodo = (2.2 + 2.5 * azar(semilla, k, 11)) / vel
            let fi = (tiempo / periodo + azar(semilla, k, 12)).truncatingRemainder(dividingBy: 1)
            let maximo = w * (3 + 9 * azar(semilla, k, 13)) * max(fuerza, 0.3)
            let ancho = w * (0.35 + 0.2 * azar(semilla, k, 14))
            let crece = 0.7
            let colgada: Double
            if fi < crece {
                let x = fi / crece
                colgada = maximo * (1 - (1 - x) * (1 - x))
            } else {
                colgada = maximo * (1 - 0.5 * (fi - crece) / (1 - crece))
            }
            let punta = q.p + Punto(0, colgada)
            r.append(.linea([q.p, q.p + Punto(0, colgada * 0.5), punta], grosor: ancho, color: color))
            if fi < crece {
                centros.append(punta)
                radios.append(ancho * (0.6 + 0.4 * fi / crece))
            } else {
                // Se soltó: cae acelerando y se encoge.
                let x = (fi - crece) / (1 - crece)
                centros.append(q.p + Punto(0, maximo + maximo * 3 * x * x))
                radios.append(ancho * 0.9 * (1 - 0.7 * x))
            }
        }
        r.append(.circulos(centros, radios: radios, color: color))
        return r
    }

    /// Dos líneas finas a los lados que se acercan, se cruzan y se separan; cuando hierve, cada cuadro distinto.
    private func doble(color: [Double]) -> [Primitiva] {
        let sc = semillaDelCuadro
        let separa = w * (0.45 + 0.9 * azar(sc, 0, 99))
        let fino = max(w * 0.17, 0.0012)
        var r: [Primitiva] = []
        for j in 0..<2 {
            let lado = j == 0 ? 0.5 : -0.5
            let linea = pts.indices.map { [s, fase, w] i in
                let u = (s[i] - fase) / (9 * w)
                return pts[i] + normales[i] * (separa * lado + separa * 0.45 * ruido(u, sc &+ UInt32(j * 77)))
            }
            r.append(.linea(linea, grosor: fino, color: color))
        }
        return r
    }

    /// Una línea fina de la que se desprenden partículas: salen de la línea, se alejan y se apagan, y vuelven
    /// a salir.
    private func particulas(color: [Double], largo: Double) -> [Primitiva] {
        var r: [Primitiva] = []
        if pts.count > 1 {
            r.append(.linea(pts, grosor: w * 0.32, color: color))
        } else {
            r.append(.circulos([pts[0]], radios: [w * 0.25], color: color))
        }
        let semilla = t.semilla
        let vel = max(t.velocidad, 0.05)
        // Cuatro grupos por brillo: se pintan de cuatro jalones.
        var grupos = Array(repeating: (centros: [Punto](), radios: [Double]()), count: 4)
        for (k, d) in celdas(cada: w * 0.16, largo: max(largo, 0.0001)) {
            guard let q = en(min(max(d, 0), largo)) else { continue }
            let vida = (0.7 + 0.9 * azar(semilla, k, 1)) / vel
            let fi = (tiempo / vida + azar(semilla, k, 2)).truncatingRemainder(dividingBy: 1)
            let lado = azar(semilla, k, 3) < 0.5 ? -1.0 : 1.0
            let giro = (azar(semilla, k, 4) - 0.5) * 1.4
            let n = q.n * lado
            let dir = Punto(n.x * cos(giro) - n.y * sin(giro), n.x * sin(giro) + n.y * cos(giro))
            let lejos = w * (1.2 + 3.5 * azar(semilla, k, 5)) * max(fuerza, 0.2)
            let x = fi * (2 - fi)
            let centro = q.p + dir * (lejos * x) + Punto(0, -w * 0.6 * fi * fi)
            let grupo = min(Int(fi * 4), 3)
            grupos[grupo].centros.append(centro)
            grupos[grupo].radios.append(w * (0.07 + 0.06 * azar(semilla, k, 6)) * (1 - 0.5 * fi))
        }
        for (i, g) in grupos.enumerated() where !g.centros.isEmpty {
            let alfa = 1 - Double(i) * 0.25
            r.append(.circulos(g.centros, radios: g.radios, color: Array(color.prefix(3)) + [alfa]))
        }
        return r
    }
}

// MARK: Azar que se repite

fileprivate func longitud(_ p: Punto) -> Double { (p.x * p.x + p.y * p.y).squareRoot() }

/// Junta una semilla con un número en otra semilla.
fileprivate func mezclar(_ a: UInt32, _ b: Int) -> UInt32 {
    var x = UInt64(a) &* 0x9E37_79B9_7F4A_7C15 ^ UInt64(bitPattern: Int64(b)) &* 0xBF58_476D_1CE4_E5B9
    x ^= x >> 31
    x = x &* 0x94D0_49BB_1331_11EB
    x ^= x >> 29
    return UInt32(truncatingIfNeeded: x)
}

/// Un número de 0 a 1 que siempre es el mismo para los mismos datos.
fileprivate func azar(_ semilla: UInt32, _ a: Int, _ b: Int = 0) -> Double {
    let h = mezclar(mezclar(semilla, a), b &* 7919 &+ 13)
    return Double(h) / Double(UInt32.max)
}

/// Ruido suave de -1 a 1 a lo largo de una línea: cambia poco a poco con `u`.
fileprivate func ruido(_ u: Double, _ semilla: UInt32) -> Double {
    let i = Int(u.rounded(.down))
    let f = u - Double(i)
    let k = f * f * (3 - 2 * f)
    let a = azar(semilla, i) * 2 - 1
    let b = azar(semilla, i + 1) * 2 - 1
    return a + (b - a) * k
}
