// Pruebas de girar y escalar superficies enteras y de acomodar su contenido sin deformarlo.
import Foundation
import Testing
import MapikoCore

private func cuadro(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Superficie {
    Superficie(forma: .cuadro, pts: [Punto(x, y), Punto(x + w, y), Punto(x + w, y + h), Punto(x, y + h)])
}

private func cerca(_ a: Punto, _ b: Punto) -> Bool { (((a - b) * (a - b)).sum()).squareRoot() < 1e-6 }

private func aplicar(_ m: [Double], _ u: Double, _ v: Double) -> Punto {
    Punto(m[0] * u + m[1] * v + m[2], m[3] * u + m[4] * v + m[5])
}

@Test("una superficie girada mide lo mismo que derecha")
func tamanoNaturalGirado() {
    let s = cuadro(100, 100, 400, 100)
    let g = s.transformada(giro: .pi / 4, escala: 1, centro: s.centro)
    #expect(abs(g.tamanoNatural.x - 400) < 1e-6 && abs(g.tamanoNatural.y - 100) < 1e-6)
    #expect(cerca(g.centro, s.centro))
    // El triángulo: base y altura.
    let t = Superficie(forma: .triangulo, pts: [Punto(50, 0), Punto(100, 80), Punto(0, 80)])
    #expect(abs(t.tamanoNatural.x - 100) < 1e-9 && abs(t.tamanoNatural.y - 80) < 1e-9)
}

@Test("girar un cuarto de vuelta y escalar al doble alrededor del centro")
func transformada() {
    let s = cuadro(0, 0, 20, 10)
    let g = s.transformada(giro: .pi / 2, escala: 2, centro: Punto(10, 5))
    // La esquina (0, 0) está a (-10, -5) del centro: girada 90° queda en (5, -10), al doble (10, -20).
    #expect(cerca(g.pts[0], Punto(20, -15)))
    #expect(abs(g.tamanoNatural.x - 40) < 1e-6 && abs(g.tamanoNatural.y - 20) < 1e-6)
}

@Test("la manija de girar gira y la de escalar agranda sin deformar")
func manijas() throws {
    var m = Mapeo(lienzo: Punto(1000, 1000))
    let id = m.nueva(.cuadro)
    let i = try #require(m.indice(id))
    m.capas[i].superficie = cuadro(400, 450, 200, 100)
    let antes = m.capas[i].superficie
    let manija = antes.manijas(separacion: 50)
    // Del centro (500, 500) a la manija de arriba (500, 400): moverla a la derecha del centro es un cuarto de vuelta.
    let girar = try #require(Arrastre(m, Toque(id, .girar), desde: manija.girar))
    girar.aplicar(Punto(100, 100), en: &m)
    let g = m.capas[i].superficie
    #expect(abs(g.tamanoNatural.x - 200) < 1e-6 && abs(g.tamanoNatural.y - 100) < 1e-6)
    #expect(cerca(g.pts[0], Punto(550, 400)))
    m.capas[i].superficie = antes
    let escalar = try #require(Arrastre(m, Toque(id, .escalar), desde: Punto(600, 550)))
    escalar.aplicar(Punto(50, 25), en: &m)
    let e = m.capas[i].superficie
    #expect(abs(e.tamanoNatural.x - 300) < 1e-6 && abs(e.tamanoNatural.y - 150) < 1e-6)
    #expect(cerca(e.centro, Punto(500, 500)))
    // El dedo cae en la manija de la elegida.
    #expect(m.tocar(manija.girar, radio: 50 / separacionDeManijas, elegida: id) == Toque(id, .girar))
}

@Test("acomodo: estirar no cambia nada, llenar y caber guardan la proporción")
func acomodo() {
    let nada = matrizDeAcomodo(Acomodo(), forma: 2, contenido: 1)
    #expect(cerca(aplicar(nada, 0.25, 0.75), Punto(0.25, 0.75)))
    // Superficie 2:1 y contenido cuadrado. Llenar: el contenido mide 2×2 (alto), se ve la franja del medio.
    let llenar = matrizDeAcomodo(Acomodo(ajuste: .llenar), forma: 2, contenido: 1)
    #expect(cerca(aplicar(llenar, 0, 0), Punto(0, 0.25)))
    #expect(cerca(aplicar(llenar, 1, 1), Punto(1, 0.75)))
    // Caber: el contenido mide 1×1 y queda centrado; las orillas caen fuera de 0…1.
    let caber = matrizDeAcomodo(Acomodo(ajuste: .caber), forma: 2, contenido: 1)
    #expect(cerca(aplicar(caber, 0.5, 0.5), Punto(0.5, 0.5)))
    #expect(cerca(aplicar(caber, 0.25, 0), Punto(0, 0)))
    #expect(cerca(aplicar(caber, 0, 0.5), Punto(-0.5, 0.5)))
    // Correr un cuarto a la derecha: lo que había en el centro queda en u = 0.75.
    let corrido = matrizDeAcomodo(Acomodo(x: 0.25), forma: 2, contenido: 2)
    #expect(cerca(aplicar(corrido, 0.75, 0.5), Punto(0.5, 0.5)))
    // Zoom al doble: la orilla de la superficie ve el cuarto del contenido.
    let zoom = matrizDeAcomodo(Acomodo(zoom: 2), forma: 1, contenido: 1)
    #expect(cerca(aplicar(zoom, 0, 0), Punto(0.25, 0.25)))
    // Girar 90° (manecillas) un contenido cuadrado: lo que estaba arriba a la izquierda queda arriba a la derecha.
    let girado = matrizDeAcomodo(Acomodo(giro: 90), forma: 1, contenido: 1)
    #expect(cerca(aplicar(girado, 1, 0), Punto(0, 0)))
}

@Test("el acomodo se guarda y un show viejo abre sin él")
func acomodoSeGuarda() throws {
    var c = CapaDeMapeo(id: 1, nombre: "a", superficie: cuadro(0, 0, 1, 1))
    #expect(try JSONDecoder().decode(CapaDeMapeo.self, from: JSONEncoder().encode(c)).acomodo == nil)
    c.acomodo = Acomodo(ajuste: .llenar, zoom: 1.5, x: 0.1, y: -0.2, giro: 30)
    #expect(try JSONDecoder().decode(CapaDeMapeo.self, from: JSONEncoder().encode(c)).acomodo == c.acomodo)
}

@Test("las superficies elegidas se mueven y giran juntas; una con candado se queda")
func elegidasJuntas() throws {
    var m = Mapeo(lienzo: Punto(1000, 1000))
    let a = m.nueva(.cuadro), b = m.nueva(.cuadro), c = m.nueva(.cuadro)
    for (k, id) in [a, b, c].enumerated() { m.capas[m.indice(id)!].superficie = cuadro(Double(k) * 200, 0, 100, 100) }
    m.capas[m.indice(c)!].bloqueada = true
    let antes = m
    let mover = try #require(Arrastre(m, Toque(a), junto: [a, b, c]))
    mover.aplicar(Punto(10, 20), en: &m)
    #expect(cerca(m.capa(a)!.superficie.pts[0], Punto(10, 20)))
    #expect(cerca(m.capa(b)!.superficie.pts[0], Punto(210, 20)))
    #expect(m.capa(c)!.superficie == antes.capa(c)!.superficie)
    // Una esquina sola no arrastra a las demás.
    m = antes
    let esquina = try #require(Arrastre(m, Toque(a, .esquina(0)), junto: [a, b]))
    esquina.aplicar(Punto(5, 5), en: &m)
    #expect(m.capa(b)!.superficie == antes.capa(b)!.superficie)
}
