// Pruebas de los puntos agregados y las curvas (Curvas.swift): el + entre puntos, quitar, asas y cómo se
// dobla el contenido con los lados curvos sin perder la perspectiva de los lados rectos.
import Foundation
import Testing
import MapikoCore

private func cerca(_ a: Punto, _ b: Punto, _ tol: Double = 1e-6) -> Bool {
    ((a - b) * (a - b)).sum().squareRoot() <= tol
}

/// Un cuadro con perspectiva fuerte: el lado de arriba más corto que el de abajo.
private let enPerspectiva = [Punto(700, 200), Punto(1200, 220), Punto(1500, 900), Punto(400, 880)]

@Test("la perspectiva al revés regresa cada pixel a su (u, v)")
func inversa() throws {
    let h = try #require(Homografia(enPerspectiva))
    for (u, v) in [(0.0, 0.0), (1, 0), (0.3, 0.7), (0.5, 0.5), (0.9, 0.1)] {
        let uv = try #require(h.inversa(h.aplicar(u, v)))
        #expect(cerca(uv, Punto(u, v), 1e-9))
    }
}

@Test("un punto agregado sin mover no cambia nada: el lado sigue recto y la perspectiva es exacta")
func agregarSinMover() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro)
    let i = try #require(m.indice(id))
    m.capas[i].superficie.pts = enPerspectiva
    let nuevo = m.agregar(id, lado: 0, tramo: 0)
    #expect(nuevo == .nodo(0, 0))
    let s = m.capas[i].superficie
    #expect(s.tieneCurvas)
    #expect(s.nodos(lado: 0).count == 1)
    let h = try #require(Homografia(enPerspectiva))
    for (u, v) in [(0.0, 0.0), (0.25, 0.0), (0.5, 0.5), (0.8, 0.3), (1, 1)] {
        #expect(cerca(s.punto(u, v), h.aplicar(u, v), 1e-6))
    }
}

@Test("mover el punto agregado dobla el lado y el contenido; las esquinas no se mueven")
func doblarUnLado() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro)
    let i = try #require(m.indice(id))
    let antes = m.capas[i].superficie
    m.agregar(id, lado: 0, tramo: 0)
    let a = try #require(Arrastre(m, Toque(id, .nodo(0, 0))))
    a.aplicar(Punto(0, -100), en: &m)
    let s = m.capas[i].superficie
    let nodo = s.nodos(lado: 0)[0].p
    #expect(cerca(nodo, (antes.pts[0] + antes.pts[1]) / 2 + Punto(0, -100)))
    for (k, uv) in [(0.0, 0.0), (1, 0), (1, 1), (0, 1)].enumerated() {
        #expect(cerca(s.punto(uv.0, uv.1), antes.pts[k], 1e-6))
    }
    // El borde de arriba pasa por el punto nuevo, y el centro del contenido sube un poco, no tanto.
    #expect(s.contorno().contains { cerca($0, nodo, 1) })
    let centro = s.punto(0.5, 0.5).y, centroAntes = antes.punto(0.5, 0.5).y
    #expect(centro < centroAntes && centro > centroAntes - 100)
    #expect(cerca(s.punto(0.5, 1), antes.punto(0.5, 1), 1e-6))
    // Con lados curvos se dibuja partido en pedazos, y cada vértice cae donde dice su (u, v).
    let (v, idx) = mallaDeDibujo(s, divisiones: 8)
    #expect(v.count == 81 && idx.count == 8 * 8 * 6)
    for vert in v {
        let p = s.punto(Double(vert.u), Double(vert.v))
        #expect(abs(Double(vert.x) - p.x) < 0.01 && abs(Double(vert.y) - p.y) < 0.01)
    }
}

@Test("el + está a la mitad de cada tramo largo, se toca, y quitar el punto deja el lado como estaba")
func masYQuitar() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro)
    let s = try #require(m.capa(id)).superficie
    let marcas = s.marcasParaAgregar(minimo: 50)
    #expect(marcas.count == 4)
    let mitad = (s.pts[1] + s.pts[2]) / 2
    #expect(m.tocar(mitad, radio: 20, elegida: id) == Toque(id, .agregar(1, 0)))
    #expect(m.tocar(s.pts[2] + Punto(3, 3), radio: 20, elegida: id) == Toque(id, .esquina(2)))
    // Sin elegirla, el + no existe: tocar junto a la mitad del lado agarra la superficie entera.
    #expect(m.tocar(mitad - Punto(5, 0), radio: 20) == Toque(id))
    // Un tramo más corto que el mínimo no lleva +.
    #expect(s.marcasParaAgregar(minimo: 10_000).isEmpty)

    m.agregar(id, lado: 1, tramo: 0)
    #expect(m.capa(id)!.superficie.marcasParaAgregar(minimo: 50).count == 5)
    #expect(m.sePuedeQuitar(id, .nodo(1, 0)))
    #expect(!m.sePuedeQuitar(id, .esquina(0)))
    m.quitar(id, .nodo(1, 0))
    #expect(m.capa(id)!.superficie == s)
    // Las esquinas de un cuadro no se quitan: dan la perspectiva.
    m.quitar(id, .esquina(0))
    #expect(m.capa(id)!.superficie.pts.count == 4)
}

@Test("hacer curva un punto le pone asas a lo largo del lado; sus asas se arrastran y la otra queda opuesta")
func asas() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro)
    let s0 = try #require(m.capa(id)).superficie
    m.agregar(id, lado: 0, tramo: 0)
    #expect(!m.esCurva(id, .nodo(0, 0)))
    m.alternarCurva(id, .nodo(0, 0))
    #expect(m.esCurva(id, .nodo(0, 0)))
    let s = m.capa(id)!.superficie
    // Las asas automáticas siguen al lado (de la esquina 0 a la 1): horizontal, un sexto del camino.
    #expect(cerca(s.asaEfectiva(.nodo(0, 0)), (s0.pts[1] - s0.pts[0]) / 6))
    // Lado recto todavía: el punto está en la recta y las asas también.
    #expect(cerca(s.punto(0.5, 0.5), s0.punto(0.5, 0.5), 1e-6))

    let n = s.nodos(lado: 0)[0].p
    #expect(m.tocar(n + s.asaEfectiva(.nodo(0, 0)), radio: 10, elegida: id, punto: .nodo(0, 0))
        == Toque(id, .asa(.nodo(0, 0), salida: true)))
    // Las asas solo se agarran del punto elegido.
    #expect(m.tocar(n + s.asaEfectiva(.nodo(0, 0)), radio: 10, elegida: id) != Toque(id, .asa(.nodo(0, 0), salida: true)))
    let a = try #require(Arrastre(m, Toque(id, .asa(.nodo(0, 0), salida: false))))
    a.aplicar(Punto(0, 30), en: &m)
    #expect(cerca(m.capa(id)!.superficie.asaEfectiva(.nodo(0, 0)), (s0.pts[1] - s0.pts[0]) / 6 - Punto(0, 30)))

    m.alternarCurva(id, .nodo(0, 0))
    #expect(m.capa(id)!.superficie.nodos(lado: 0)[0].asa == nil)
    // Una esquina también puede hacer curva, y vuelve a esquina.
    m.alternarCurva(id, .esquina(2))
    #expect(m.esCurva(id, .esquina(2)))
    m.alternarCurva(id, .esquina(2))
    #expect(m.capa(id)!.superficie.asas == nil)
}

@Test("mover la superficie entera, duplicarla o cambiar de proyector se lleva sus puntos agregados")
func moverConPuntos() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro)
    m.agregar(id, lado: 2, tramo: 0)
    m.alternarCurva(id, .nodo(2, 0))
    let n = m.capa(id)!.superficie.nodos(lado: 2)[0]
    let a = try #require(Arrastre(m, Toque(id)))
    a.aplicar(Punto(10, 20), en: &m)
    #expect(cerca(m.capa(id)!.superficie.nodos(lado: 2)[0].p, n.p + Punto(10, 20)))
    let duplicada = m.duplicar(id)
    let copia = try #require(duplicada)
    #expect(cerca(m.capa(copia)!.superficie.nodos(lado: 2)[0].p, n.p + Punto(50, 60)))
    m.escalar(a: Punto(3840, 2160))
    let s = m.capa(id)!.superficie
    #expect(cerca(s.nodos(lado: 2)[0].p, (n.p + Punto(10, 20)) * 2))
    #expect(cerca(s.asaEfectiva(.nodo(2, 0)), n.asa! * 2))
}

@Test("un triángulo con lados curvos se parte en pedazos; sin doblar es el mismo triángulo de siempre")
func trianguloCurvo() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.triangulo)
    let p = m.capa(id)!.superficie.pts
    m.agregar(id, lado: 1, tramo: 0)
    let s = m.capa(id)!.superficie
    let (v, _) = mallaDeDibujo(s, divisiones: 6)
    #expect(v.count == 49)
    // Afín: (u, v) → punta + v·(mitad de la base − punta) + (u − ½)·(esquina 1 − esquina 2).
    for vert in v {
        let (u, w) = (Double(vert.u), Double(vert.v))
        let esperado = p[0] + w * ((p[1] + p[2]) / 2 - p[0]) + (u - 0.5) * (p[1] - p[2])
        #expect(cerca(Punto(Double(vert.x), Double(vert.y)), esperado, 0.01))
    }
    // Al bajar el punto de la base, la base se curva hacia abajo.
    let a = try #require(Arrastre(m, Toque(id, .nodo(1, 0))))
    a.aplicar(Punto(0, 80), en: &m)
    let curvo = m.capa(id)!.superficie
    let bajo = curvo.contorno().map(\.y).max()!
    #expect(abs(bajo - (p[1].y + 80)) < 1)
}

@Test("una línea con puntos agregados es una cinta que sigue la curva y se toca a lo largo")
func lineaCurva() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.linea)
    let p = m.capa(id)!.superficie.pts
    m.agregar(id, lado: 0, tramo: 0)
    let a = try #require(Arrastre(m, Toque(id, .nodo(0, 0))))
    a.aplicar(Punto(0, -200), en: &m)
    let s = m.capa(id)!.superficie
    let arriba = (p[0] + p[1]) / 2 + Punto(0, -200)
    #expect(s.contiene(arriba))
    #expect(!s.contiene((p[0] + p[1]) / 2))
    let (v, idx) = mallaDeDibujo(s, divisiones: 32)
    #expect(v.count >= 4 && v.count % 2 == 0 && idx.count == (v.count / 2 - 1) * 6)
    #expect(v.first!.u == 0 && v.last!.u == 1)
    // Los extremos de una línea solo muestran el asa que va hacia adentro.
    m.alternarCurva(id, .esquina(0))
    #expect(m.capa(id)!.superficie.asasVisibles(.esquina(0)) == [true])
}

@Test("en una máscara el + agrega un punto de la máscara y un asa movida a mano manda sobre la automática")
func mascaraConAsas() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.mascara)
    #expect(m.agregar(id, lado: 1, tramo: 0) == .esquina(2))
    #expect(m.capa(id)!.superficie.pts.count == 5)
    #expect(m.esCurva(id, .esquina(0)))
    let auto = m.capa(id)!.superficie.asaEfectiva(.esquina(0))
    let a = try #require(Arrastre(m, Toque(id, .asa(.esquina(0), salida: true))))
    a.aplicar(Punto(25, 0), en: &m)
    let s = m.capa(id)!.superficie
    #expect(cerca(s.asaEfectiva(.esquina(0)), auto + Punto(25, 0)))
    #expect(cerca(tramosBezier(s.pts, picos: s.picos, asas: s.asas)[0].c1, s.pts[0] + auto + Punto(25, 0)))
    // Hacer pico quita el asa a mano; volver a curva usa la automática.
    m.alternarCurva(id, .esquina(0))
    #expect(!m.esCurva(id, .esquina(0)))
    m.alternarCurva(id, .esquina(0))
    #expect(cerca(m.capa(id)!.superficie.asaEfectiva(.esquina(0)), auto))
    // Quitar un punto se lleva su asa.
    m.quitar(id, .esquina(1))
    #expect(m.capa(id)!.superficie.asas?.count ?? 4 == 4)
}

@Test("los puntos y las asas se guardan, y un proyecto de antes abre sin ellos")
func guardarCurvas() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro)
    m.agregar(id, lado: 3, tramo: 0)
    m.alternarCurva(id, .nodo(3, 0))
    m.alternarCurva(id, .esquina(1))
    let datos = try JSONEncoder().encode(m)
    #expect(try JSONDecoder().decode(Mapeo.self, from: datos) == m)
    let viejo = #"{"forma":"cuadro","pts":[[0,0],[10,0],[10,10],[0,10]]}"#
    let s = try JSONDecoder().decode(Superficie.self, from: Data(viejo.utf8))
    #expect(s.nodos == nil && s.asas == nil && !s.tieneCurvas)
}
