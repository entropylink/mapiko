import Foundation
import Testing
@testable import MapikoCore

@Test("Scale to Screen: un cuadro en perspectiva queda con las esquinas en las de la pantalla")
func cuadroAPantalla() {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro)
    var s = m.capa(id)!.superficie
    s.pts[1] += Punto(40, -30)
    s.pts[3] += Punto(-25, 60)
    m.capas[m.capas.firstIndex { $0.id == id }!].superficie = s
    let cambio = m.aPantalla(id)
    #expect(cambio)
    #expect(m.capa(id)!.superficie.pts == [Punto(0, 0), Punto(1920, 0), Punto(1920, 1080), Punto(0, 1080)])
}

@Test("Scale to Screen: un triángulo y una máscara se estiran hasta las orillas; una línea no cambia")
func otrasAPantalla() {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    for forma in [Forma.triangulo, .mascara, .circulo] {
        let id = m.nueva(forma)
        let cambio = m.aPantalla(id)
    #expect(cambio)
        let p = m.capa(id)!.superficie.pts
        #expect(abs((p.map(\.x).min() ?? -1)) < 1e-9 && abs((p.map(\.x).max() ?? 0) - 1920) < 1e-9, "\(forma)")
        #expect(abs((p.map(\.y).min() ?? -1)) < 1e-9 && abs((p.map(\.y).max() ?? 0) - 1080) < 1e-9, "\(forma)")
    }
    let linea = m.nueva(.linea)
    let antes = m.capa(linea)!.superficie
    let cambioLinea = m.aPantalla(linea)
    #expect(!cambioLinea)
    #expect(m.capa(linea)!.superficie == antes)
}

@Test("Arrastrar en la lista: las superficies quedan en el orden nuevo y ninguna se pierde")
func ordenarCapas() {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let a = m.nueva(.cuadro), b = m.nueva(.circulo), c = m.nueva(.triangulo)
    m.ordenar([c, a, b])
    #expect(m.capas.map(\.id) == [c, a, b])
    m.ordenar([b])
    #expect(m.capas.map(\.id) == [b, c, a])
}

@Test func nuevaSaleVacia() {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro)
    #expect(m.capa(id)?.contenido == .nada)
    let d = try? JSONDecoder().decode(Contenido.self, from: JSONEncoder().encode(Contenido.nada))
    #expect(d == .nada)
}

@Test func efectoHastaAbajo() {
    var c = CapaDeMapeo(id: 1, nombre: "A", superficie: Superficie(forma: .cuadro, pts: [Punto(0, 0), Punto(1, 0), Punto(1, 1), Punto(0, 1)]))
    let a = c.agregarEfecto("a.fs")
    let b = c.agregarEfecto("b.fs")
    c.llevarEfectoAbajo(b.id)
    #expect(c.efectos.map(\.id) == [b.id, a.id])
}

@Test func scratchComoDisco() {
    var e = EntradaISF(nombre: "scratch", tipo: .float)
    (e.defecto, e.minimo, e.maximo, e.etiqueta) = ([0], [0], [1], "Playback/Scratch: Forward ↔ Backward")
    #expect(papel(de: e) == .scratch)
    let mezcla = PresetDeFabrica.mezcla.ajustes(entradas: [e], valores: [:])["scratch"]
    #expect(mezcla?.senal == .kick && (mezcla?.respuesta?.profundidad ?? 0) >= 0.8)
    let respirar = PresetDeFabrica.respirar.ajustes(entradas: [e], valores: ["scratch": [0]])["scratch"]?.loop
    #expect(respirar?.desde == 0 && respirar?.hasta == 1)
}
