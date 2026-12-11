// Pruebas de la malla que dibuja la GPU. Correr con: swift test
import Foundation
import Testing
import MapikoCore

private let Q: [Punto] = [Punto(100, 120), Punto(900, 60), Punto(960, 700), Punto(80, 620)]

@Test("la malla tiene (n+1)² vértices y dos triángulos por celda")
func cuentasDeLaMalla() {
    let (v, i) = mallaDeDibujo(Superficie(forma: .cuadro, pts: Q), divisiones: 4)
    #expect(v.count == 25)
    #expect(i.count == 96)
    #expect(i.allSatisfy { Int($0) < v.count })
}

@Test("cada vértice cae en su punto de la superficie y lleva el w de la homografía")
func verticesDeLaMalla() throws {
    let s = Superficie(forma: .cuadro, pts: Q)
    let h = try #require(Homografia(Q))
    let n = 3
    for vert in mallaDeDibujo(s, divisiones: n).vertices {
        let p = s.punto(Double(vert.u), Double(vert.v))
        #expect(abs(Double(vert.x) - p.x) < 1e-3 && abs(Double(vert.y) - p.y) < 1e-3)
        #expect(abs(Double(vert.w) - h.w(Double(vert.u), Double(vert.v))) < 1e-6)
    }
}

// La GPU interpola linealmente en espacio de recorte: con pesos λ, la posición en pantalla es
// Σλ·(x·w) / Σλ·w y el atributo es Σλ·uv. Si la malla está bien hecha, ese (u, v) cae en la
// homografía exacta aunque haya una sola celda.
@Test("con una sola celda la interpolación de la GPU da la perspectiva exacta")
func perspectivaExacta() throws {
    let h = try #require(Homografia(Q))
    let (v, i) = mallaDeDibujo(Superficie(forma: .cuadro, pts: Q), divisiones: 1)
    for tri in stride(from: 0, to: i.count, by: 3) {
        let t = [v[Int(i[tri])], v[Int(i[tri + 1])], v[Int(i[tri + 2])]]
        for l in [[1.0 / 3, 1.0 / 3, 1.0 / 3], [0.7, 0.2, 0.1], [0.1, 0.1, 0.8]] {
            var xw = 0.0, yw = 0.0, w = 0.0, u = 0.0, vv = 0.0
            for k in 0..<3 {
                let (px, py, pw) = (Double(t[k].x), Double(t[k].y), Double(t[k].w))
                xw += l[k] * px * pw
                yw += l[k] * py * pw
                w += l[k] * pw
                u += l[k] * Double(t[k].u)
                vv += l[k] * Double(t[k].v)
            }
            let enPantalla = Punto(xw / w, yw / w)
            let exacto = h.aplicar(u, vv)
            #expect(abs(enPantalla.x - exacto.x) < 1e-2 && abs(enPantalla.y - exacto.y) < 1e-2,
                    "\(enPantalla) ≠ \(exacto)")
        }
    }
}

@Test("un cuadrilátero sin perspectiva válida usa w = 1 (bilineal)")
func mallaSinPerspectiva() {
    // Cóncavo: la esquina 2 metida hacia adentro.
    let concavo: [Punto] = [Punto(0, 0), Punto(100, 0), Punto(30, 30), Punto(0, 100)]
    #expect(Homografia(concavo) == nil)
    let (v, _) = mallaDeDibujo(Superficie(forma: .cuadro, pts: concavo), divisiones: 2)
    #expect(v.allSatisfy { $0.w == 1 })
}

@Test("un triángulo se dibuja con sus tres esquinas")
func trianguloDeTres() {
    let pts = [Punto(10, 0), Punto(20, 30), Punto(0, 30)]
    let (v, i) = mallaDeDibujo(Superficie(forma: .triangulo, pts: pts), divisiones: 8)
    #expect(v.count == 3 && i == [0, 1, 2])
    #expect(v[0].x == 10 && v[0].u == 0.5 && v[0].v == 0)
}

@Test("el contorno del círculo es la elipse inscrita en sus cuatro esquinas")
func contornoCirculo() {
    let s = Superficie(forma: .circulo, pts: [Punto(0, 0), Punto(200, 0), Punto(200, 100), Punto(0, 100)])
    let c = s.contorno()
    #expect(c.count == 64)
    for p in c {
        let (x, y) = ((p.x - 100) / 100, (p.y - 50) / 50)
        #expect(abs(x * x + y * y - 1) < 1e-9)
    }
}

@Test("la superficie con malla se guarda y se lee igual")
func guardarYLeer() throws {
    var m = Malla(nx: 3, ny: 3)
    m.off[4] = Punto(5, -2)
    let s = Superficie(forma: .cuadro, pts: Q, malla: m)
    let datos = try JSONEncoder().encode(s)
    #expect(try JSONDecoder().decode(Superficie.self, from: datos) == s)
}
