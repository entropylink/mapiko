// Pruebas de las matemáticas del warp. Correr con: swift test
// Son las mismas de prototipo/pruebas.mjs.
import Testing
import MapikoCore

private func esperarCerca(_ a: Punto, _ b: Punto, tol: Double = 1e-6, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(abs(a.x - b.x) < tol && abs(a.y - b.y) < tol, "\(a) ≠ \(b)", sourceLocation: sourceLocation)
}

private func distancia(_ a: Punto, _ b: Punto) -> Double {
    ((a - b) * (a - b)).sum().squareRoot()
}

// Un cuadrilátero en perspectiva típico: una pared vista de lado.
private let Q: [Punto] = [Punto(100, 120), Punto(900, 60), Punto(960, 700), Punto(80, 620)]

@Test("la homografía lleva cada esquina del cuadro unitario a su esquina")
func esquinas() throws {
    let h = try #require(Homografia(Q))
    esperarCerca(h.aplicar(0, 0), Q[0])
    esperarCerca(h.aplicar(1, 0), Q[1])
    esperarCerca(h.aplicar(1, 1), Q[2])
    esperarCerca(h.aplicar(0, 1), Q[3])
}

@Test("el centro del contenido cae en el cruce de las diagonales (perspectiva real, no bilineal)")
func centroEnDiagonales() throws {
    let (p0, p1, p2, p3) = (Q[0], Q[1], Q[2], Q[3])
    // Intersección de la diagonal 0-2 con la 1-3.
    let d = (p0.x - p2.x) * (p1.y - p3.y) - (p0.y - p2.y) * (p1.x - p3.x)
    let a = p0.x * p2.y - p0.y * p2.x, b = p1.x * p3.y - p1.y * p3.x
    let cruce = Punto((a * (p1.x - p3.x) - (p0.x - p2.x) * b) / d, (a * (p1.y - p3.y) - (p0.y - p2.y) * b) / d)
    let h = try #require(Homografia(Q))
    esperarCerca(h.aplicar(0.5, 0.5), cruce)
    // La bilineal no cumple esto en un cuadrilátero en perspectiva: por eso no basta.
    #expect(distancia(bilineal(Q, 0.5, 0.5), cruce) > 1)
}

@Test("un paralelogramo da una transformación afín")
func paralelogramo() throws {
    let h = try #require(Homografia([Punto(0, 0), Punto(200, 50), Punto(250, 250), Punto(50, 200)]))
    #expect(h.g == 0)
    #expect(h.h == 0)
    esperarCerca(h.aplicar(0.5, 0.5), Punto(125, 125))
}

@Test("un rectángulo alineado reparte el contenido de forma uniforme")
func rectangulo() {
    let r: [Punto] = [Punto(0, 0), Punto(1920, 0), Punto(1920, 1080), Punto(0, 1080)]
    esperarCerca(mapear(r, 0.25, 0.75), Punto(480, 810))
}

@Test("cuadriláteros sin perspectiva válida devuelven nil y mapear usa la bilineal")
func sinPerspectiva() {
    let concavo: [Punto] = [Punto(0, 0), Punto(100, 0), Punto(30, 30), Punto(0, 100)]
    let cruzado: [Punto] = [Punto(0, 0), Punto(100, 100), Punto(100, 0), Punto(0, 100)]
    let aplastado: [Punto] = [Punto(0, 0), Punto(100, 0), Punto(200, 0), Punto(300, 0)]
    #expect(Homografia(concavo) == nil)
    #expect(Homografia(cruzado) == nil)
    #expect(Homografia(aplastado) == nil)
    esperarCerca(mapear(concavo, 0.5, 0.5), bilineal(concavo, 0.5, 0.5))
}

@Test("la curva pasa por cada punto de control y con dos puntos es lineal")
func curvaPorPuntos() {
    let vals: [Double] = [0, 10, 5, 20]
    for (i, v) in vals.enumerated() {
        #expect(abs(curva(vals, Double(i) / 3) - v) < 1e-9)
    }
    #expect(abs(curva([0, 10], 0.3) - 3) < 1e-9)
    #expect(abs(curva([0, 10, 20, 30], 0.5) - 15) < 1e-9)
}

@Test("una malla sin tocar es exactamente la perspectiva")
func mallaSinTocar() throws {
    let s = Superficie(forma: .cuadro, pts: Q, malla: Malla(nx: 4, ny: 4))
    let h = try #require(Homografia(Q))
    for (u, v) in [(0.1, 0.2), (0.5, 0.5), (0.9, 0.33)] {
        esperarCerca(s.punto(u, v), h.aplicar(u, v))
    }
}

@Test("mover un punto de la malla mueve ese punto y deja fijas las esquinas")
func moverPuntoDeMalla() throws {
    var s = Superficie(forma: .cuadro, pts: Q, malla: Malla(nx: 3, ny: 3))
    let antes = s.posMalla(1, 1)
    s.malla!.off[1 * 3 + 1] = Punto(25, -40)
    esperarCerca(s.posMalla(1, 1), antes + Punto(25, -40))
    esperarCerca(s.punto(0.5, 0.5), antes + Punto(25, -40))
    esperarCerca(s.punto(0, 0), Q[0])
    esperarCerca(s.punto(1, 1), Q[2])
    // El desplazamiento se desvanece hacia los bordes.
    let d = try #require(s.malla).desplazamiento(0.25, 0.5)
    #expect(d.x > 0 && d.x < 25)
}

@Test("mover las esquinas conserva el ajuste de la malla")
func moverEsquinas() {
    var s = Superficie(forma: .cuadro, pts: Q, malla: Malla(nx: 3, ny: 3))
    s.malla!.off[4] = Punto(10, 10)
    s.pts[2] = Punto(1000, 760)
    esperarCerca(s.punto(0.5, 0.5), mapear(s.pts, 0.5, 0.5) + Punto(10, 10))
}

@Test("el contorno encierra el centro y deja fuera un punto lejano")
func contornoYDentro() throws {
    let s = Superficie(forma: .cuadro, pts: Q)
    let poly = s.contorno()
    let h = try #require(Homografia(Q))
    #expect(poly.count == 64)
    #expect(dentro(h.aplicar(0.5, 0.5), poly))
    #expect(!dentro(Punto(1500, 900), poly))
    let t = Superficie(forma: .triangulo, pts: [Punto(0, 0), Punto(100, 0), Punto(0, 100)])
    #expect(dentro(Punto(20, 20), t.contorno()))
    #expect(!dentro(Punto(80, 80), t.contorno()))
}

@Test("imantar suelda solo dentro del radio y elige el más cercano")
func imantarRadio() {
    let cands: [Punto] = [Punto(100, 100), Punto(108, 100), Punto(300, 300)]
    #expect(imantar(Punto(105, 100), cands, radio: 10) == Punto(108, 100))
    #expect(imantar(Punto(200, 200), cands, radio: 10) == nil)
}

@Test("cambiar la resolución escala esquinas y malla")
func escalarResolucion() {
    var s = Superficie(forma: .cuadro, pts: [Punto(1920, 1080), Punto(0, 0), Punto(960, 540), Punto(0, 1080)], malla: Malla(nx: 2, ny: 2))
    s.malla!.off[0] = Punto(30, 30)
    s.escalar(1280 / 1920, 720 / 1080)
    esperarCerca(s.pts[0], Punto(1280, 720))
    esperarCerca(s.malla!.off[0], Punto(20, 20))
}
