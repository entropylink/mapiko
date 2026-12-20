import Foundation
import Testing
@testable import MapikoCore

/// Un libro de la foto de prueba: su rectángulo (centro, medio largo, medio ancho, ángulo) y su color.
private struct Libro {
    var c: Punto
    var medioLargo: Double
    var medioAncho: Double
    var angulo: Double  // radianes, en cuartos de vuelta exactos o con cos/sin dados
    var cos: Double
    var sin: Double
    var color: (UInt8, UInt8, UInt8)

    func contiene(_ p: Punto) -> Bool {
        let d = p - c
        let a = d.x * cos + d.y * sin
        let b = -d.x * sin + d.y * cos
        return abs(a) <= medioLargo && abs(b) <= medioAncho
    }

    var esquinas: [Punto] {
        let u = Punto(cos, sin), v = Punto(-sin, cos)
        return ordenarEsquinas([c - u * medioLargo - v * medioAncho, c + u * medioLargo - v * medioAncho,
                                c + u * medioLargo + v * medioAncho, c - u * medioLargo + v * medioAncho])
    }
}

/// Un librero de 240 × 160 en RGB: pared gris, dos pilas de libros acostados (con una raya oscura entre libro y libro,
/// salvo dos que se tocan y solo cambian de color) y una fila de libros parados un poco girada. Con ruido y con
/// "letras" (manchas chicas) en algunos lomos, que no deben partirlos.
private func librero() -> (pixeles: [UInt8], libros: [Libro]) {
    let (w, h) = (240, 160)
    var libros: [Libro] = []
    let colores: [(UInt8, UInt8, UInt8)] = [(200, 40, 40), (40, 160, 60), (230, 200, 50), (50, 70, 200), (220, 120, 30),
                                            (150, 50, 160), (30, 180, 190), (240, 240, 235), (120, 80, 40), (200, 90, 150)]
    // Dos pilas de libros acostados: cada uno 40 de largo y 8 de alto, uno sobre otro con 1 de separación.
    for (pila, x) in [(0, 50.0), (1, 110.0)] {
        var y = 20.0
        for k in 0..<7 {
            let alto = 6.0 + Double((k + pila) % 3)
            libros.append(Libro(c: Punto(x, y + alto / 2), medioLargo: 20, medioAncho: alto / 2, angulo: 0, cos: 1, sin: 0,
                                color: colores[(k + pila * 3) % colores.count]))
            // Los libros 3 y 4 de la primera pila se tocan, sin raya.
            y += alto + (pila == 0 && k == 3 ? 0 : 1)
        }
    }
    // Una fila de libros parados, girada unos 6°.
    let (cs, sn) = (0.0998334, 0.9950042)  // un libro parado: su largo va hacia abajo, girado ~6°
    for k in 0..<6 {
        libros.append(Libro(c: Punto(160 + Double(k) * 11, 105), medioLargo: 22, medioAncho: 4.5, angulo: 0, cos: cs, sin: sn,
                            color: colores[(k + 5) % colores.count]))
    }
    var px = [UInt8](repeating: 0, count: w * h * 3)
    var gen = Generador(semilla: 7)
    for y in 0..<h {
        for x in 0..<w {
            let p = Punto(Double(x) + 0.5, Double(y) + 0.5)
            var c: (UInt8, UInt8, UInt8) = (128, 124, 118)  // pared
            if let l = libros.first(where: { $0.contiene(p) }) {
                c = l.color
                // Letras: manchas oscuras de 2 × 2 dentro de algunos lomos, lejos de la orilla.
                let d = p - l.c
                if (abs(d.x) < 6 && abs(d.y) < 1.2) && (x / 2) % 3 == 0 { c = (25, 25, 25) }
            } else if libros.contains(where: { l in
                // La raya oscura entre libros (una franja de 1 alrededor de cada uno).
                var g = l
                g.medioLargo += 1
                g.medioAncho += 1
                return g.contiene(p)
            }) {
                c = (22, 20, 18)
            }
            let r = Int(gen.siguiente() % 9) - 4
            px[(y * w + x) * 3] = UInt8(min(max(Int(c.0) + r, 0), 255))
            px[(y * w + x) * 3 + 1] = UInt8(min(max(Int(c.1) + r, 0), 255))
            px[(y * w + x) * 3 + 2] = UInt8(min(max(Int(c.2) + r, 0), 255))
        }
    }
    return (px, libros)
}

/// Números al azar que se repiten: la prueba siempre ve la misma foto.
private struct Generador {
    var estado: UInt64
    init(semilla: UInt64) { estado = semilla }
    mutating func siguiente() -> UInt64 {
        estado = estado &* 6364136223846793005 &+ 1442695040888963407
        return estado >> 33
    }
}

/// Si el cuadro convexo `q` contiene `p` (el centro del libro puede caer en una letra, que no es de la pieza).
private func contiene(_ q: [Punto], _ p: Punto) -> Bool {
    (0..<4).allSatisfy { k in
        let (a, b) = (q[k], q[(k + 1) % 4])
        return (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x) >= 0
    }
}

@Test("Every Piece: cada libro sale como su propio cuadro, con las esquinas a menos de 1.5 puntos")
func cadaLibro() throws {
    let (px, libros) = librero()
    let r = piezasPorOrillas(px, canales: 3, ancho: 240, alto: 160)
    #expect(r.cuadros.count == libros.count, "encontró \(r.cuadros.count) de \(libros.count)")
    for l in libros {
        // El cuadro encontrado que contiene el centro del libro.
        let k = try #require(r.cuadros.indices.first { contiene(r.cuadros[$0], l.c) }, "no encontró el libro en \(l.c)")
        for (a, b) in zip(r.cuadros[k], l.esquinas) {
            let d = a - b
            #expect((d * d).sum().squareRoot() < 1.5, "esquina \(a) contra \(b) del libro en \(l.c)")
        }
    }
}

@Test("Every Piece: lo que la cámara no ve no es de ninguna pieza, y se respeta el máximo")
func piezasVisiblesYMaximo() {
    let (px, libros) = librero()
    // Solo la mitad izquierda se ve: la segunda pila y la fila parada quedan fuera.
    var visible = [Bool](repeating: false, count: 240 * 160)
    for y in 0..<160 { for x in 0..<85 { visible[y * 240 + x] = true } }
    let r = piezasPorOrillas(px, canales: 3, ancho: 240, alto: 160, visible: visible)
    #expect(r.cuadros.count == libros.filter { $0.c.x < 85 }.count)
    #expect(r.cuadros.allSatisfy { q in q.allSatisfy { $0.x < 90 } })
    let pocas = piezasPorOrillas(px, canales: 3, ancho: 240, alto: 160, maximo: 3)
    #expect(pocas.cuadros.count == 3)
    #expect(Set(pocas.etiquetas).subtracting([0, 1, 2, 3]).isEmpty)
}

@Test("One Picture: la zona de cada grupo y las que comparten un shader")
func unaSolaImagen() {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let ids = m.agregarEncontrados([
        ElementoEncontrado(puntos: [Punto(100, 100), Punto(200, 100), Punto(200, 140), Punto(100, 140)], esCuadro: true),
        ElementoEncontrado(puntos: [Punto(300, 400), Punto(500, 400), Punto(500, 420), Punto(300, 420)], esCuadro: true),
    ], unidas: true)
    #expect(ids.count == 2)
    let z = m.zonasUnidas()["AI Map"]
    #expect(z?.min == Punto(100, 100) && z?.max == Punto(500, 420))
    // Un segundo AI Map va a su propio grupo.
    let otros = m.agregarEncontrados([ElementoEncontrado(puntos: [Punto(0, 0), Punto(10, 0), Punto(10, 10), Punto(0, 10)], esCuadro: true)])
    #expect(m.capa(otros[0])?.grupo == "AI Map 2")
    #expect(m.capa(otros[0])?.unida == false)
    // Las dos con el mismo shader comparten; con otro contenido, ya no.
    for id in ids { if let i = m.indice(id) { m.capas[i].contenido = .shader("a.fs") } }
    #expect(m.unidasCon(ids[0]) == ids)
    if let i = m.indice(ids[1]) { m.capas[i].contenido = .shader("b.fs") }
    #expect(m.unidasCon(ids[0]) == [ids[0]])
    // Se guarda y se lee.
    let datos = try? JSONEncoder().encode(m)
    let leido = datos.flatMap { try? JSONDecoder().decode(Mapeo.self, from: $0) }
    #expect(leido?.capa(ids[0])?.unida == true)
}

@Test("Every Piece: dos libros del mismo color, uno sobre otro, siguen siendo dos")
func librosIgualesApilados() {
    let (w, h) = (80, 40)
    var px = [UInt8](repeating: 0, count: w * h * 3)
    for y in 0..<h {
        for x in 0..<w {
            // Pared gris; dos libros azules de 50 × 7 con una raya oscura entre ellos (fila 17).
            var c: (UInt8, UInt8, UInt8) = (128, 124, 118)
            if x >= 15, x < 65, (10..<17).contains(y) || (18..<25).contains(y) { c = (50, 70, 200) }
            if x >= 15, x < 65, y == 17 { c = (20, 20, 20) }
            let k = (y * w + x) * 3
            (px[k], px[k + 1], px[k + 2]) = c
        }
    }
    let r = piezasPorOrillas(px, canales: 3, ancho: w, alto: h)
    #expect(r.cuadros.count == 2)
}
