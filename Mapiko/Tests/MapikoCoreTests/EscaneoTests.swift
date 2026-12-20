import Foundation
import Testing
@testable import MapikoCore

@Test("Código Gray: ida y vuelta, y dos franjas vecinas cambian un solo bit")
func codigoGris() {
    for n in 0..<1024 {
        #expect(CodigoGris.binario(CodigoGris.gris(n)) == n)
        if n > 0 { #expect((CodigoGris.gris(n) ^ CodigoGris.gris(n - 1)).nonzeroBitCount == 1) }
    }
}

/// Una cámara de 160 × 120 que ve el lienzo de 1920 × 1080 en perspectiva (la cámara no está en el lente) y con algo
/// de ruido: lo que vería de cada patrón del escaneo.
private func escaneoSimulado(_ dondeCae: (Double, Double) -> Punto?) -> Correspondencia {
    let (w, h, bits) = (160, 120, 8)
    let lienzo = Punto(1920, 1080)
    var d = Decodificador(ancho: w, alto: h, bitsX: bits, bitsY: bits)
    var generador = SystemRandomNumberGenerator()
    for eje in 0..<2 {
        for k in 0..<bits {
            var normal = [UInt8](repeating: 0, count: w * h), invertido = normal
            for j in 0..<h {
                for i in 0..<w {
                    guard let p = dondeCae(Double(i) + 0.5, Double(j) + 0.5),
                          p.x >= 0, p.y >= 0, p.x < lienzo.x, p.y < lienzo.y else {
                        // Fuera de la proyección: la misma pared oscura en las dos fotos, con ruido.
                        normal[j * w + i] = UInt8.random(in: 18...24, using: &generador)
                        invertido[j * w + i] = UInt8.random(in: 18...24, using: &generador)
                        continue
                    }
                    let t = eje == 0 ? p.x / lienzo.x : p.y / lienzo.y
                    let franja = min(Int(t * Double(1 << bits)), (1 << bits) - 1)
                    let b = CodigoGris.blanco(franja, bit: k, bits: bits)
                    let ruido = UInt8.random(in: 0...12, using: &generador)
                    normal[j * w + i] = (b ? 200 : 30) + ruido
                    invertido[j * w + i] = (b ? 30 : 200) + ruido
                }
            }
            d.sumar(eje: eje, bit: k, normal: normal, invertido: invertido)
        }
    }
    return d.correspondencia(lienzo: lienzo)
}

@Test("Escaneo: de un punto de la cámara al proyector con menos de un pixel de error, aunque la franja mida 7.5")
func escaneoPreciso() throws {
    let h = try #require(Homografia([Punto(-200, -120), Punto(2150, 60), Punto(2000, 1250), Punto(-80, 1150)]))
    func dondeCae(_ i: Double, _ j: Double) -> Punto? { h.aplicar(i / 160, j / 120) }
    let c = escaneoSimulado(dondeCae)
    #expect(c.cubierta > 0.6)
    for (i, j) in [(40.3, 30.7), (80.0, 60.0), (120.5, 90.2), (25.0, 100.0)] {
        let q = try #require(c.proyector(en: Punto(i, j)))
        let real = dondeCae(i, j)!
        #expect(abs(q.x - real.x) < 1.0 && abs(q.y - real.y) < 1.0, "\(q) contra \(real)")
    }
}

@Test("Escaneo: en la orilla de un objeto, solo los vecinos de adentro; donde la cámara no ve la proyección, nada")
func escaneoOrilla() throws {
    // Un objeto delante de la pared: a la izquierda de i = 80 cae en otro lugar del proyector (está más cerca).
    func dondeCae(_ i: Double, _ j: Double) -> Punto? {
        guard i < 140 else { return nil }
        return i < 80 ? Punto(i * 12 + 150, j * 9) : Punto(i * 12, j * 9)
    }
    let c = escaneoSimulado(dondeCae)
    let q = try #require(c.proyector(en: Punto(79.9, 60), dentro: { i, _ in i < 80 }))
    let real = Punto(79.9 * 12 + 150, 60 * 9)
    // Esta cámara de juguete ve 12 pixeles del lienzo por punto (una de verdad, unos 2): media franja de error.
    #expect(abs(q.x - real.x) < c.franja.x / 2 && abs(q.y - real.y) < c.franja.y / 2, "\(q) contra \(real)")
    #expect(c.proyector(en: Punto(155, 60)) == nil)
}

@Test("Esquinas en el orden de Mapiko, vengan como vengan (también en espejo)")
func esquinasOrdenadas() {
    let bien = [Punto(100, 100), Punto(300, 110), Punto(310, 260), Punto(90, 250)]
    #expect(ordenarEsquinas([bien[2], bien[0], bien[3], bien[1]]) == bien)
    #expect(ordenarEsquinas([bien[1], bien[0], bien[3], bien[2]]) == bien)
}

@Test("Simplificar una orilla: un círculo de 400 puntos queda en pocos, sin alejarse más de la tolerancia")
func orillaSimplificada() {
    let circulo = (0..<400).map { k -> Punto in
        let a = Double(k) / 400 * 2 * Double.pi
        return Punto(500 + 200 * cos(a), 400 + 200 * sin(a))
    }
    let s = simplificar(circulo, tolerancia: 0.75)
    #expect(s.count < 80 && s.count > 12)
    // Cada punto del círculo queda a menos de 0.75 de algún lado del polígono simplificado.
    func aLado(_ p: Punto, _ a: Punto, _ b: Punto) -> Double {
        let ab = b - a
        let t = min(max(((p - a) * ab).sum() / (ab * ab).sum(), 0), 1)
        let d = p - (a + ab * t)
        return (d * d).sum().squareRoot()
    }
    for p in circulo {
        let cerca = s.indices.map { aLado(p, s[$0], s[($0 + 1) % s.count]) }.min()!
        #expect(cerca <= 0.75 + 1e-9)
    }
}

@Test("AI mapping: los cuadros quedan con sus esquinas y las figuras como un cuadro recortado a su orilla")
func agregarEncontrados() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let triangulo = [Punto(1000, 200), Punto(1200, 600), Punto(800, 600)]
    let ids = m.agregarEncontrados([
        ElementoEncontrado(puntos: [Punto(300, 110), Punto(100, 100), Punto(90, 250), Punto(310, 260)], esCuadro: true),
        ElementoEncontrado(puntos: triangulo, esCuadro: false),
        ElementoEncontrado(puntos: [Punto(5, 5), Punto(6, 5), Punto(6, 6)], esCuadro: false)])
    #expect(ids.count == 2)
    let cuadro = try #require(m.capa(ids[0]))
    #expect(cuadro.superficie.pts == [Punto(100, 100), Punto(300, 110), Punto(310, 260), Punto(90, 250)])
    #expect(cuadro.superficie.figura == nil && cuadro.contenido == .alineacion && cuadro.grupo == "AI Map")
    #expect(cuadro.nombre == "AI Quad 1")
    let figura = try #require(m.capa(ids[1]))
    #expect(figura.superficie.pts == [Punto(800, 200), Punto(1200, 200), Punto(1200, 600), Punto(800, 600)])
    let enLienzo = try #require(figura.superficie.figuraEnLienzo)
    for (a, b) in zip(enLienzo, triangulo) { #expect(abs(a.x - b.x) < 1e-6 && abs(a.y - b.y) < 1e-6) }
    // Si el cuadro se mueve, la figura lo sigue.
    var s = figura.superficie
    s.pts = s.pts.map { $0 + Punto(50, 0) }
    #expect(abs(s.figuraEnLienzo![0].x - 1050) < 1e-6)
    // Se guarda y se vuelve a abrir igual.
    let datos = try JSONEncoder().encode(m)
    #expect(try JSONDecoder().decode(Mapeo.self, from: datos) == m)
}

@Test("La orilla de la mancha más grande, en orden y sin repetir la vuelta")
func orillaDeMascara() {
    let (w, h) = (40, 30)
    var m = [Bool](repeating: false, count: w * h)
    // Un cuadro de 10 × 6 y una manchita de 2 × 2 que no cuenta.
    for y in 5..<11 { for x in 8..<18 { m[y * w + x] = true } }
    for y in 20..<22 { for x in 30..<32 { m[y * w + x] = true } }
    let o = orilla(de: m, ancho: w, alto: h)
    #expect(o.count == 2 * (10 + 6) - 4)
    #expect(o.first == Punto(8.5, 5.5))
    #expect(Set(o.map { "\($0.x),\($0.y)" }).count == o.count)
    #expect(o.allSatisfy { $0.x >= 8.5 && $0.x <= 17.5 && $0.y >= 5.5 && $0.y <= 10.5 })
    // Va con las manecillas: el segundo punto está a la derecha del primero.
    #expect(o[1] == Punto(9.5, 5.5))
    #expect(orilla(de: [Bool](repeating: false, count: 4), ancho: 2, alto: 2).isEmpty)
}
