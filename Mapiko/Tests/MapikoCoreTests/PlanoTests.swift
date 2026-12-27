// Pruebas de Don't Distort: el contenido queda cuadrado sobre la pared aunque las esquinas estén chuecas.
import Foundation
import Testing
import MapikoCore

private let lienzo = Punto(1920, 1080)

private func cuadro(_ p: [(Double, Double)]) -> Superficie {
    Superficie(forma: .cuadro, pts: p.map { Punto($0.0, $0.1) })
}

private func en(_ m: [Double], _ p: Punto) -> Punto {
    let w = m[6] * p.x + m[7] * p.y + m[8]
    return Punto((m[0] * p.x + m[1] * p.y + m[2]) / w, (m[3] * p.x + m[4] * p.y + m[5]) / w)
}

private func cerca(_ a: Punto, _ b: Punto, _ e: Double = 1e-6) -> Bool { ((a - b) * (a - b)).sum().squareRoot() < e }

@Test("con las esquinas chuecas, un pixel a la derecha y uno abajo avanzan lo mismo en el contenido")
func cuadritosCuadrados() throws {
    let s = cuadro([(100, 120), (620, 90), (590, 480), (130, 430)])
    let caja = try #require(CajaPlana([s], pared: Pared(), lienzo: lienzo))
    // Un video 16:9: en pixeles suyos, 16 de ancho por 9 de alto.
    let m = caja.matriz(Acomodo(ajuste: .plano), contenido: 16.0 / 9)
    for p in s.pts + [Punto(300, 300)] {
        let o = en(m, p)
        #expect(o.x > -1e-9 && o.x < 1 + 1e-9 && o.y > -1e-9 && o.y < 1 + 1e-9)
        let a = (en(m, p + Punto(1, 0)) - o) * Punto(16, 9), b = (en(m, p + Punto(0, 1)) - o) * Punto(16, 9)
        #expect(abs(a.x - b.y) < 1e-9 && abs(a.y) < 1e-9 && abs(b.x) < 1e-9)
    }
    // El centro de la caja es el centro del contenido.
    #expect(cerca(en(m, Punto(360, 285)), Punto(0.5, 0.5)))
}

@Test("casi derecha queda derecha; girada de a de veras, el contenido gira con ella")
func giroDeLaCaja() throws {
    let s = cuadro([(100, 100), (500, 100), (500, 300), (100, 300)])
    let poco = s.transformada(giro: 0.08, escala: 1, centro: s.centro)
    let m = try #require(CajaPlana([poco], pared: Pared(), lienzo: lienzo)).matriz(Acomodo(ajuste: .plano), contenido: 1)
    #expect(abs((en(m, Punto(300, 200)) - en(m, Punto(301, 200))).y) < 1e-12)
    let mucho = s.transformada(giro: 0.5, escala: 1, centro: s.centro)
    let caja = try #require(CajaPlana([mucho], pared: Pared(), lienzo: lienzo))
    #expect(cerca(caja.tamano, Punto(400, 200)))
    // Las esquinas de la superficie son las del contenido, que mide lo mismo que ella.
    let g = caja.matriz(Acomodo(ajuste: .plano), contenido: 2)
    for (p, t) in zip(mucho.pts, [Punto(0, 0), Punto(1, 0), Punto(1, 1), Punto(0, 1)]) { #expect(cerca(en(g, p), t)) }
    // Volteada como en un espejo, también.
    let espejo = cuadro([(500, 100), (100, 100), (100, 300), (500, 300)])
    let v = try #require(CajaPlana([espejo], pared: Pared(), lienzo: lienzo)).matriz(Acomodo(ajuste: .plano), contenido: 2)
    for (p, t) in zip(espejo.pts, [Punto(0, 0), Punto(1, 0), Punto(1, 1), Punto(0, 1)]) { #expect(cerca(en(v, p), t)) }
}

@Test("de frente la pared no cambia nada; inclinada, un trapecio en el lienzo es un rectángulo en la pared")
func paredInclinada() throws {
    let recta = Pared().matriz(lienzo)
    #expect(cerca(en(recta, Punto(960, 540)), Punto(0, 0)))
    #expect(cerca(en(recta, Punto(1160, 440)), Punto(200, -100)))
    // Lo que de verdad pega en la pared: con el proyector volteado, el lienzo entero cae como trapecio.
    let p = Pared(lados: 20)
    let m = p.matriz(lienzo)
    let izq = en(m, Punto(0, 1080)).y - en(m, Punto(0, 0)).y, der = en(m, Punto(1920, 1080)).y - en(m, Punto(1920, 0)).y
    #expect(der > izq * 1.1)
    // En la pared, el contenido sigue cuadrado: el mapa de la pared al contenido es una semejanza.
    let s = cuadro([(1200, 200), (1700, 200), (1700, 800), (1200, 800)])
    let k = try #require(CajaPlana([s], pared: p, lienzo: lienzo)).matriz(Acomodo(ajuste: .plano), contenido: 1)
    let h = 1e-3
    let q = Punto(1500, 600)
    func derivadas(_ n: [Double]) -> (Punto, Punto) {
        ((en(n, q + Punto(h, 0)) - en(n, q - Punto(h, 0))) / (2 * h), (en(n, q + Punto(0, h)) - en(n, q - Punto(0, h))) / (2 * h))
    }
    let (wx, wy) = derivadas(m), (cx, cy) = derivadas(k)
    let r = cx.x / wx.x
    #expect(cerca(cx, wx * r, 1e-7) && cerca(cy, wy * r, 1e-7))
    // En los límites, todo el lienzo sigue delante de la pared.
    for a in [-Pared.maximo, Pared.maximo] {
        for b in [-Pared.maximo, Pared.maximo] {
            let n = Pared(lados: a, altura: b).matriz(lienzo)
            for e in [Punto(0, 0), Punto(1920, 0), lienzo, Punto(0, 1080)] { #expect(n[6] * e.x + n[7] * e.y + n[8] > 0.05) }
        }
    }
}

@Test("se pone y se quita sin perder zoom ni lugar, y con One Picture va a todas las de la imagen")
func aplanar() throws {
    var m = Mapeo(lienzo: lienzo)
    let a = m.nueva(.cuadro, contenido: .imagen("a.png")), b = m.nueva(.cuadro), c = m.nueva(.cuadro)
    m.aplanar([a], true)
    #expect(m.capa(a)!.plana && !m.capa(b)!.plana)
    m.capas[m.indice(a)!].acomodo!.zoom = 2
    m.aplanar([a], false)
    #expect(m.capa(a)!.acomodo == Acomodo(zoom: 2))
    m.vincular([b], con: a, unida: true)
    m.aplanar([a], true)
    #expect(m.capa(b)!.plana && !m.capa(c)!.plana)
    #expect(m.cajaPlana(a, pared: Pared()) == m.cajaPlana(b, pared: Pared()))
    let datos = try JSONEncoder().encode(m)
    #expect(try JSONDecoder().decode(Mapeo.self, from: datos) == m)
}

@Test("mover el contenido con el dedo: lo que estaba debajo sigue al dedo, y el candado no estorba")
func moverContenido() throws {
    var m = Mapeo(lienzo: lienzo)
    let a = m.nueva(.cuadro, contenido: .imagen("a.png"))
    let i = m.indice(a)!
    m.capas[i].superficie = cuadro([(100, 100), (500, 110), (510, 400), (90, 390)])
    m.capas[i].bloqueada = true
    let pared = Pared(lados: 10, altura: -5)
    for plana in [true, false] {
        m.aplanar([a], plana)
        let antes = m
        let (p, q) = (Punto(200, 200), Punto(260, 170))
        m.moverContenido([a], antes: antes, de: p, a: q, pared: plana ? pared : Pared())
        #expect(m.capa(a)!.superficie == antes.capa(a)!.superficie)
        let n = m.capa(a)!.acomodo!
        #expect(n.x > 0 && n.y < 0)
        if plana {
            let caja = m.cajaPlana(a, pared: pared)!
            #expect(cerca(en(caja.matriz(n, contenido: 1.5), q), en(caja.matriz(Acomodo(ajuste: .plano), contenido: 1.5), p), 0.01))
        }
        m.moverContenido([a], antes: antes, de: p, a: p, giro: .pi / 2, escala: 2, pared: pared)
        #expect(m.capa(a)!.acomodo!.zoom == 2 && abs(m.capa(a)!.acomodo!.giro - 90) < 1e-9)
        m = antes
    }
}

@Test("Live Paint: el lienzo nuevo tiene la forma de la salida y crecer no mueve lo pintado")
func lienzoDePintura() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nuevoLienzo(.pintura("Paint 1"), nombre: "Paint 1")
    let c = try #require(m.capas.last)
    #expect(c.id == id && c.nombre == "Paint 1" && c.plana)
    #expect(c.superficie.pts == [Punto(192, 108), Punto(1728, 108), Punto(1728, 972), Punto(192, 972)])

    // Una tira de 1000 × 100 (aspecto 10) pasa a 2: mismo ancho y mismo centro.
    m.capas[0].superficie.pts = [Punto(100, 500), Punto(1100, 500), Punto(1100, 600), Punto(100, 600)]
    m.crecerLienzo(de: .pintura("Paint 1"), viejo: 10, a: 2)
    #expect(m.capas[0].superficie.pts == [Punto(100, 300), Punto(1100, 300), Punto(1100, 800), Punto(100, 800)])
    // Una alta y flaca de 60 × 600 (0.1): misma altura.
    m.capas[0].superficie.pts = [Punto(100, 100), Punto(160, 100), Punto(160, 700), Punto(100, 700)]
    m.crecerLienzo(de: .pintura("Paint 1"), viejo: 0.1, a: 2)
    #expect(m.capas[0].superficie.pts == [Punto(-470, 100), Punto(730, 100), Punto(730, 700), Punto(-470, 700)])
}
