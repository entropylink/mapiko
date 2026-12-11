// Pruebas de la segunda mitad del editor: línea, máscaras con curva, grupos y recorte de entrada.
import Foundation
import Testing
import MapikoCore

private func cerca(_ a: Punto, _ b: Punto, _ tol: Double = 1e-9) -> Bool {
    ((a - b) * (a - b)).sum().squareRoot() <= tol
}

@Test("la línea es un rectángulo de su grosor, se toca cerca de su eje y no lleva malla")
func linea() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.linea)
    let i = try #require(m.indice(id))
    #expect(m.capas[i].nombre == "Línea 1")
    m.capas[i].superficie.pts = [Punto(100, 100), Punto(300, 100)]
    m.capas[i].superficie.grosor = 10
    let s = m.capas[i].superficie
    #expect(s.contorno() == [Punto(100, 95), Punto(300, 95), Punto(300, 105), Punto(100, 105)])
    let (v, ind) = mallaDeDibujo(s, divisiones: 32)
    #expect(v.count == 4 && ind == [0, 1, 2, 0, 2, 3])
    #expect(v[1] == VerticeDeDibujo(x: 300, y: 95, u: 1, v: 0, w: 1))
    // Una línea de 10 px se toca a 20 px de su eje con un radio de 15.
    #expect(m.tocar(Punto(200, 120), radio: 15) == Toque(id))
    #expect(m.tocar(Punto(200, 130), radio: 15) == nil)
    #expect(m.tocar(Punto(302, 101), radio: 15) == Toque(id, .esquina(1)))
    m.cambiarMalla(id, a: 4)
    #expect(m.capas[i].superficie.malla == nil)
    m.escalar(a: Punto(3840, 2160))
    #expect(m.capas[i].superficie.grosor == 20)
    #expect(m.capas[i].superficie.pts[1] == Punto(600, 200))
}

@Test("la curva de la máscara pasa por sus puntos; con todos en pico es el polígono")
func curvaDeMascara() {
    let pts = [Punto(0, 0), Punto(100, 0), Punto(100, 100), Punto(0, 100)]
    let suave = curvaCerrada(pts, picos: nil, pasos: 8)
    #expect(suave.count == 32)
    for k in 0..<4 { #expect(cerca(suave[k * 8], pts[k])) }
    // Haciendo curva, a la mitad del lado de arriba se sale del cuadro; con picos, se queda en el lado.
    #expect(suave[4].y < -1)
    let duro = curvaCerrada(pts, picos: [true, true, true, true], pasos: 8)
    #expect(cerca(duro[4], Punto(50, 0)))
    #expect(duro.allSatisfy { $0.x >= -1e-9 && $0.x <= 100 + 1e-9 && $0.y >= -1e-9 && $0.y <= 100 + 1e-9 })
    // Un solo pico: sus dos tramos llegan rectos a él, los demás siguen curvos.
    let uno = tramosBezier(pts, picos: [true, false, false, false])
    #expect(uno[0].c1 == pts[0] && uno[3].c2 == pts[0])
    #expect(uno[1].c1 != pts[1])
}

@Test("a una máscara se le agregan y quitan puntos, y se cambian de curva a pico")
func puntosDeMascara() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.mascara)
    let i = try #require(m.indice(id))
    #expect(m.capas[i].superficie.pts.count == 4)
    #expect(mallaDeDibujo(m.capas[i].superficie, divisiones: 1).indices.isEmpty)
    let tramo = tramosBezier(m.capas[i].superficie.pts, picos: m.capas[i].superficie.picos)[1]
    #expect(m.agregarPunto(id, despuesDe: 1) == 2)
    #expect(m.capas[i].superficie.pts.count == 5)
    #expect(m.capas[i].superficie.pts[2] == tramo.punto(0.5))
    m.alternarPico(id, 2)
    #expect(m.capas[i].superficie.picos == [false, false, true, false, false])
    m.quitarPunto(id, 0)
    #expect(m.capas[i].superficie.picos == [false, true, false, false])
    m.quitarPunto(id, 0)
    m.quitarPunto(id, 0)
    #expect(m.capas[i].superficie.pts.count == 3)
    // Fuera de las máscaras no hace nada.
    let c = m.nueva(.cuadro)
    #expect(m.agregarPunto(c, despuesDe: 0) == nil)
    m.alternarPico(c, 0)
    #expect(m.capa(c)?.superficie.picos == nil)
    #expect(m.capa(c)?.superficie.pts.count == 4)
}

@Test("arrastrar una superficie entera mueve su grupo, menos las que tienen candado")
func grupos() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let (a, b, c, d) = (m.nueva(.cuadro), m.nueva(.circulo), m.nueva(.cuadro), m.nueva(.linea))
    for id in [a, b, d] { m.capas[m.indice(id)!].grupo = "Fachada" }
    m.capas[m.indice(d)!].bloqueada = true
    #expect(m.grupos == ["Fachada"])
    #expect(m.miembros(a) == [a, b, d])
    #expect(m.miembros(c) == [c])
    let antes = m
    let arr = try #require(Arrastre(m, Toque(a)))
    arr.aplicar(Punto(10, -5), en: &m)
    for id in [a, b] {
        #expect(m.capa(id)?.superficie.pts == antes.capa(id)?.superficie.pts.map { $0 + Punto(10, -5) })
    }
    #expect(m.capa(c) == antes.capa(c))
    #expect(m.capa(d) == antes.capa(d))
    // Una esquina sola no arrastra al grupo.
    m = antes
    try #require(Arrastre(m, Toque(a, .esquina(0)))).aplicar(Punto(3, 3), en: &m)
    #expect(m.capa(b) == antes.capa(b))
}

@Test("el recorte se queda dentro de la imagen")
func recorte() {
    #expect(Recorte(x: 0.8, y: -0.2, ancho: 0.5, alto: 0.5).limitado() == Recorte(x: 0.5, y: 0, ancho: 0.5, alto: 0.5))
    #expect(Recorte(x: 0, y: 0, ancho: 2, alto: 0).limitado() == Recorte(x: 0, y: 0, ancho: 1, alto: 0.01))
    #expect(Recorte.completo.limitado() == .completo)
}

@Test("un proyecto guardado antes de los grupos y el recorte se sigue abriendo, y lo nuevo se guarda")
func compatibilidad() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro)
    var c = try #require(m.capa(id))
    var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(c)) as? [String: Any])
    for k in ["grupo", "recorte", "invertida", "oculta", "bloqueada", "difuminado"] { json[k] = nil }
    var sup = try #require(json["superficie"] as? [String: Any])
    sup["grosor"] = nil
    sup["picos"] = nil
    json["superficie"] = sup
    let viejo = try JSONDecoder().decode(CapaDeMapeo.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(viejo == c)
    c.grupo = "Fondo"
    c.recorte = Recorte(x: 0.5, y: 0, ancho: 0.5, alto: 1)
    c.invertida = true
    #expect(try JSONDecoder().decode(CapaDeMapeo.self, from: JSONEncoder().encode(c)) == c)
}
