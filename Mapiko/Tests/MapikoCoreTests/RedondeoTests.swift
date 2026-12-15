// Pruebas de las esquinas redondeadas y del paso de figura a máscara y de regreso.
import Foundation
import Testing
@testable import MapikoCore

/// Dos cadenas cerradas de tramos son la misma curva, aunque empiecen en otro tramo.
private func mismaCadena(_ x: [Tramo], _ y: [Tramo], tolerancia: Double = 1e-6) -> Bool {
    guard x.count == y.count, let primero = x.first else { return false }
    func cerca(_ a: Punto, _ b: Punto) -> Bool { abs(a.x - b.x) < tolerancia && abs(a.y - b.y) < tolerancia }
    for k in y.indices where cerca(y[k].a, primero.a) {
        let rotada = Array(y[k...] + y[..<k])
        if zip(x, rotada).allSatisfy({ cerca($0.a, $1.a) && cerca($0.c1, $1.c1) && cerca($0.c2, $1.c2) && cerca($0.b, $1.b) }) {
            return true
        }
    }
    return false
}

private func convertida(_ m: inout Mapeo, _ id: Int) -> Bool { m.convertir(id) }

private let cuadrado = [Punto(0, 0), Punto(100, 0), Punto(100, 100), Punto(0, 100)]

@Test("un cuadro pasa a máscara con la misma orilla, también con puntos agregados y asas, y regresa igual")
func cuadroAMascara() throws {
    var q = Superficie(forma: .cuadro, pts: cuadrado)
    let m = try #require(q.comoMascara())
    #expect(m.forma == .mascara && m.pts == cuadrado && m.picosCompletos == [true, true, true, true])
    #expect(mismaCadena(q.tramosDelBorde, m.tramosDelBorde))
    let regreso = try #require(m.comoFigura())
    #expect(regreso.forma == .cuadro && regreso.pts == cuadrado)

    // Un lado curvo con un punto agregado y una esquina con asa.
    q.nodos = [[Nodo(Punto(50, -20), asa: Punto(15, 0))], [], [], []]
    q.asas = [nil, Punto(0, 10), nil, nil]
    let m2 = try #require(q.comoMascara())
    #expect(m2.pts.count == 5)
    #expect(mismaCadena(q.tramosDelBorde, m2.tramosDelBorde))
    let q2 = try #require(m2.comoFigura())
    #expect(q2.forma == .cuadro && q2.pts == cuadrado)
    #expect(mismaCadena(q.tramosDelBorde, q2.tramosDelBorde))
}

@Test("un triángulo pasa a máscara y de tres puntos regresa a triángulo con la punta arriba")
func trianguloAMascara() throws {
    let t = Superficie(forma: .triangulo, pts: [Punto(50, 0), Punto(100, 100), Punto(0, 100)])
    let m = try #require(t.comoMascara())
    #expect(mismaCadena(t.tramosDelBorde, m.tramosDelBorde))
    // La máscara al revés y empezando en otro punto: el triángulo sale igual.
    var alReves = m
    alReves.pts = [Punto(0, 100), Punto(100, 100), Punto(50, 0)]
    let t2 = try #require(alReves.comoFigura())
    #expect(t2.forma == .triangulo && t2.pts == t.pts)
}

@Test("un círculo pasa a máscara de ocho puntos que calca su elipse")
func circuloAMascara() throws {
    let c = Superficie(forma: .circulo, pts: [Punto(0, 0), Punto(200, 0), Punto(200, 100), Punto(0, 100)])
    let m = try #require(c.comoMascara())
    #expect(m.pts.count == 8)
    // Cada punto de la curva cae sobre la elipse de semiejes 100 y 50 (error menor a 0.1 %).
    for p in curvaCerrada(m.pts, picos: m.picos, asas: m.asas, pasos: 20) {
        let (x, y) = ((p.x - 100) / 100, (p.y - 50) / 50)
        #expect(abs((x * x + y * y).squareRoot() - 1) < 0.001)
    }
    #expect(area(m.contorno()) < 0)
}

@Test("una máscara de muchos puntos pasa a cuadro sin cambiar su orilla, aunque vaya al revés")
func mascaraACuadro() throws {
    let pts = [Punto(0, 0), Punto(60, -10), Punto(120, 0), Punto(130, 80), Punto(60, 120), Punto(-10, 90)]
    let m = Superficie(forma: .mascara, pts: pts, picos: [true, false, true, false, false, true])
    let q = try #require(m.comoFigura())
    #expect(q.forma == .cuadro && q.pts.count == 4)
    #expect(mismaCadena(m.tramosDelBorde, q.tramosDelBorde))
    // Las esquinas son las de las orillas: arriba a la izquierda primero, en el sentido de las manecillas.
    #expect(q.pts[0] == Punto(0, 0) && q.pts[1] == Punto(120, 0))
    #expect(area(q.pts) < 0)

    var alReves = m
    alReves.pts.reverse()
    alReves.picos?.reverse()
    let q2 = try #require(alReves.comoFigura())
    #expect(area(q2.pts) < 0)
    let a1 = abs(area(curvaCerrada(m.pts, picos: m.picos, asas: m.asas, pasos: 30)))
    let a2 = abs(area(q2.contorno(porLado: 30)))
    #expect(abs(a1 - a2) / a1 < 0.01)
}

@Test("redondear: un cuadrado a la mitad pierde lo de cuatro esquinas de radio 25, y del todo queda casi círculo")
func esquinasRedondeadas() {
    var s = Superficie(forma: .cuadro, pts: cuadrado)
    #expect(abs(abs(area(s.contorno())) - 10_000) < 1e-6)
    s.redondeo = 0.5
    // 10 000 - (4 - π)·25²
    #expect(abs(abs(area(s.contorno())) - (10_000 - (4 - Double.pi) * 625)) < 10)
    // La orilla ya no pasa por la esquina, pero sí por la mitad de cada lado.
    let c = s.contorno()
    #expect(c.allSatisfy { ($0 - Punto(0, 0)).x + ($0 - Punto(0, 0)).y > 7 })
    #expect(c.allSatisfy { $0.x > -1e-9 && $0.x < 100 + 1e-9 && $0.y > -1e-9 && $0.y < 100 + 1e-9 })
    s.redondeo = 1
    #expect(abs(abs(area(s.contorno())) - Double.pi * 2500) < 30)
    // Un triángulo también.
    var t = Superficie(forma: .triangulo, pts: [Punto(50, 0), Punto(100, 100), Punto(0, 100)])
    let sinRedondear = abs(area(t.contorno()))
    t.redondeo = 0.6
    #expect(abs(area(t.contorno())) < sinRedondear && abs(area(t.contorno())) > sinRedondear * 0.8)
    // Una mancha toda curva no tiene esquinas: no cambia.
    var mancha = Superficie(forma: .mascara, pts: cuadrado, picos: [false, false, false, false])
    mancha.redondeo = 1
    #expect(mismaCadena(mancha.bordeRedondeado, mancha.tramosDelBorde))
    // Con malla, un cuadro no se redondea; un círculo nunca.
    var conMalla = Superficie(forma: .cuadro, pts: cuadrado, malla: Malla(nx: 3, ny: 3))
    conMalla.redondeo = 1
    #expect(conMalla.redondeoEfectivo == 0 && !Superficie(forma: .circulo, pts: cuadrado).sePuedeRedondear)
}

@Test("convertir en el mapeo: el nombre de fábrica cambia, el contenido y el redondeo se quedan, y de regreso igual")
func convertirEnElMapeo() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro, contenido: .video("humo.mp4"))
    m.capas[0].superficie.redondeo = 0.3
    m.capas[0].difuminado = 0.1
    let antes = m.capas[0].superficie
    #expect(convertida(&m, id))
    var c = try #require(m.capa(id))
    #expect(c.superficie.forma == .mascara && c.nombre == "Mask \(id)" && c.contenido == .video("humo.mp4"))
    #expect(c.superficie.redondeo == 0.3 && c.difuminado == 0)
    #expect(convertida(&m, id))
    c = try #require(m.capa(id))
    #expect(c.superficie.forma == .cuadro && c.nombre == "Quad \(id)" && c.superficie.pts == antes.pts)
    // Un nombre puesto a mano no cambia.
    m.capas[0].nombre = "Puerta"
    #expect(convertida(&m, id))
    #expect(m.capa(id)?.nombre == "Puerta")

    // Un proyecto de antes abre sin redondeo.
    var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(antes)) as? [String: Any])
    json["redondeo"] = nil
    let viejo = try JSONDecoder().decode(Superficie.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(viejo.redondeo == nil && viejo.redondeoEfectivo == 0)
}
