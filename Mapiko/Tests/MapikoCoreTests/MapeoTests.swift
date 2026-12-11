// Pruebas del mapeo con varias superficies y de las reglas del editor. Correr con: swift test
import Foundation
import Testing
import MapikoCore

private func cuadro(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> [Punto] {
    [Punto(x, y), Punto(x + w, y), Punto(x + w, y + h), Punto(x, y + h)]
}

/// Dos cuadros lado a lado que comparten el borde x = 100: la esquina 1 de A es la 0 de B, y la 2 de A es la 3 de B.
private func dosPegados() -> (Mapeo, Int, Int) {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let a = m.nueva(.cuadro)
    let b = m.nueva(.cuadro)
    m.capas[0].superficie.pts = cuadro(0, 0, 100, 100)
    m.capas[1].superficie.pts = cuadro(100, 0, 100, 100)
    return (m, a, b)
}

@Test("nueva, duplicar, mover y borrar mantienen el orden y los nombres")
func listaDeSuperficies() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let a = m.nueva(.cuadro)
    let b = m.nueva(.triangulo)
    let copia = m.duplicar(a)
    let c = try #require(copia)
    #expect(m.capas.map(\.id) == [a, c, b])
    #expect(m.capas[1].nombre == "Cuadro 1 copia")
    #expect(m.capas[1].superficie.pts[0] == m.capas[0].superficie.pts[0] + Punto(40, 40))
    #expect(m.capas[2].superficie.pts.count == 3)
    m.mover(a, 1)
    #expect(m.capas.map(\.id) == [c, a, b])
    m.mover(b, 1)
    #expect(m.capas.map(\.id) == [c, a, b])
    m.borrar(a)
    #expect(m.capas.map(\.id) == [c, b])
    #expect(m.nueva(.circulo) == 4)
}

@Test("el toque prefiere los puntos de la elegida, luego esquinas, luego el interior de la de arriba")
func prioridadDelToque() {
    var (m, a, b) = dosPegados()
    // En la esquina compartida ganan las esquinas de la de arriba (b), salvo que a esté elegida.
    #expect(m.tocar(Punto(101, 1), radio: 10) == Toque(b, .esquina(0)))
    #expect(m.tocar(Punto(101, 1), radio: 10, elegida: a) == Toque(a, .esquina(1)))
    #expect(m.tocar(Punto(50, 50), radio: 10) == Toque(a))
    #expect(m.tocar(Punto(500, 500), radio: 10) == nil)
    m.capas[1].oculta = true
    #expect(m.tocar(Punto(150, 50), radio: 10) == nil)
    // Con malla, sus puntos interiores se tocan solo si la superficie está elegida.
    m.cambiarMalla(a, a: 3)
    #expect(m.tocar(Punto(50, 50), radio: 10, elegida: a) == Toque(a, .malla(1, 1)))
    #expect(m.tocar(Punto(50, 50), radio: 10) == Toque(a))
}

@Test("arrastrar una esquina soldada mueve también la de la vecina")
func esquinaSoldada() throws {
    var (m, a, b) = dosPegados()
    let arr = try #require(Arrastre(m, Toque(a, .esquina(1))))
    arr.aplicar(Punto(5, 7), en: &m)
    #expect(m.capa(a)?.superficie.pts[1] == Punto(105, 7))
    #expect(m.capa(b)?.superficie.pts[0] == Punto(105, 7))
    // Sin soldar, cada una va por su lado.
    var (m2, a2, b2) = dosPegados()
    m2.soldar = false
    try #require(Arrastre(m2, Toque(a2, .esquina(1)))).aplicar(Punto(5, 7), en: &m2)
    #expect(m2.capa(b2)?.superficie.pts[0] == Punto(100, 0))
}

@Test("al soltar una esquina cerca de otra ajena, se pega a ella")
func iman() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let a = m.nueva(.cuadro)
    m.nueva(.cuadro)
    m.capas[0].superficie.pts = cuadro(0, 0, 100, 100)
    m.capas[1].superficie.pts = cuadro(200, 0, 100, 100)
    let arr = try #require(Arrastre(m, Toque(a, .esquina(1))))
    arr.aplicar(Punto(96, 3), en: &m, iman: 10)
    #expect(m.capa(a)?.superficie.pts[1] == Punto(200, 0))
    arr.aplicar(Punto(60, 3), en: &m, iman: 10)
    #expect(m.capa(a)?.superficie.pts[1] == Punto(160, 3))
}

@Test("mover la superficie entera, mover un punto de malla y el candado")
func moverEnteraYMalla() throws {
    var (m, a, _) = dosPegados()
    try #require(Arrastre(m, Toque(a))).aplicar(Punto(10, 20), en: &m)
    #expect(m.capa(a)?.superficie.pts == cuadro(10, 20, 100, 100))
    m.cambiarMalla(a, a: 3)
    let arr = try #require(Arrastre(m, Toque(a, .malla(1, 1))))
    arr.aplicar(Punto(4, -2), en: &m)
    arr.aplicar(Punto(6, -3), en: &m)
    #expect(m.capa(a)?.superficie.malla?.off[4] == Punto(6, -3))
    m.capas[0].bloqueada = true
    #expect(Arrastre(m, Toque(a)) == nil)
}

@Test("los triángulos no llevan malla y la malla se quita con 0")
func tamanoDeMalla() {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let t = m.nueva(.triangulo)
    let c = m.nueva(.circulo)
    m.cambiarMalla(t, a: 4)
    m.cambiarMalla(c, a: 4)
    #expect(m.capa(t)?.superficie.malla == nil)
    #expect(m.capa(c)?.superficie.malla?.nx == 4)
    m.cambiarMalla(c, a: 0)
    #expect(m.capa(c)?.superficie.malla == nil)
}

@Test("cambiar de proyector escala todas las superficies")
func escalarMapeo() {
    var (m, a, b) = dosPegados()
    m.escalar(a: Punto(3840, 2160))
    #expect(m.lienzo == Punto(3840, 2160))
    #expect(m.capa(a)?.superficie.pts[2] == Punto(200, 200))
    #expect(m.capa(b)?.superficie.pts[1] == Punto(400, 0))
}

@Test("deshacer y rehacer, y un cambio nuevo borra el rehacer")
func historial() {
    var h = Historial<Int>(limite: 3)
    #expect(!h.puedeDeshacer)
    h.registrar(1)
    h.registrar(2)
    #expect(h.deshacer(3) == 2)
    #expect(h.deshacer(2) == 1)
    #expect(h.deshacer(1) == nil)
    #expect(h.rehacer(1) == 2)
    h.registrar(2)
    #expect(!h.puedeRehacer)
    for k in 10..<20 { h.registrar(k) }
    #expect(h.deshacer(0) == 19 && h.deshacer(19) == 18 && h.deshacer(18) == 17 && h.deshacer(17) == nil)
}

@Test("el mapeo con varias superficies se guarda y se lee igual")
func guardarMapeo() throws {
    var (m, a, _) = dosPegados()
    m.capas[0].contenido = .video("caja.mov")
    m.capas[1].contenido = .imagen("pared.heic")
    m.capas[1].difuminado = 0.1
    m.cambiarMalla(a, a: 4)
    let leido = try JSONDecoder().decode(Mapeo.self, from: JSONEncoder().encode(m))
    #expect(leido == m)
    var copia = leido
    #expect(copia.nueva(.cuadro) == 3)
}
