// Escenas (Escenas.swift) y colores que se mueven con el audio (Pistas.swift, Mapeo.swift).
import Foundation
import Testing
import MapikoCore

private func mapeoCon(_ formas: [Forma]) -> Mapeo {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    for f in formas { m.nueva(f) }
    return m
}

@Test("un proyecto de antes queda como una sola escena, al aire y editada")
func primeraEscena() {
    let e = Escenas(primera: mapeoCon([.cuadro]))
    #expect(e.lista.count == 1)
    #expect(e.alAire == e.lista[0].id && e.editada == e.lista[0].id)
    #expect(e.lista[0].mapeo.capas.count == 1)
}

@Test("agregar, clonar, mover, renombrar y borrar escenas")
func operaciones() throws {
    var e = Escenas(primera: mapeoCon([.cuadro, .mascara]))
    let a = e.lista[0].id
    let b = e.agregar(lienzo: Punto(1920, 1080))
    #expect(e.escena(b)?.mapeo.capas.isEmpty == true)
    let clon = e.clonar(a)
    let c = try #require(clon)
    #expect(e.lista.map(\.id) == [a, c, b])
    #expect(e.escena(c)?.mapeo == e.escena(a)?.mapeo)
    #expect(e.escena(c)?.nombre == "Scene 1 copy")
    e.mover(b, -1)
    #expect(e.lista.map(\.id) == [a, b, c])
    e.renombrar(b, "  Intro  ")
    #expect(e.escena(b)?.nombre == "Intro")
    e.renombrar(b, "   ")
    #expect(e.escena(b)?.nombre == "Intro")
    // Borrar la que está al aire y editada: su lugar lo toma la de al lado.
    e.alAire = b
    e.editada = b
    e.borrar(b)
    #expect(e.lista.map(\.id) == [a, c])
    #expect(e.alAire == c && e.editada == c)
    e.borrar(a)
    e.borrar(c)
    #expect(e.lista.count == 1)
}

@Test("cambiar el mapeo de una escena no toca a su clon")
func clonIndependiente() throws {
    var e = Escenas(primera: mapeoCon([.cuadro]))
    let a = e.lista[0].id
    let clon = e.clonar(a)
    let c = try #require(clon)
    var m = try #require(e.escena(a)?.mapeo)
    m.nueva(.circulo)
    e.guardar(m, en: a)
    #expect(e.escena(a)?.mapeo.capas.count == 2)
    #expect(e.escena(c)?.mapeo.capas.count == 1)
}

@Test("las escenas se guardan y se leen iguales")
func guardadas() throws {
    var e = Escenas(primera: mapeoCon([.cuadro]))
    let b = e.agregar(lienzo: Punto(1920, 1080))
    e.cambiarTransicion(b, Transicion(.izquierda, duracion: 0.5))
    let leida = try JSONDecoder().decode(Escenas.self, from: JSONEncoder().encode(e))
    #expect(leida == e)
    // Un id nuevo después de leer no repite uno que ya existe.
    var l = leida
    let n = l.agregar(lienzo: Punto(1920, 1080))
    #expect(!e.lista.map(\.id).contains(n))
}

@Test("todas las escenas se escalan con el lienzo")
func escalarTodas() {
    var e = Escenas(primera: mapeoCon([.cuadro]))
    e.agregar(lienzo: Punto(1920, 1080))
    e.escalar(a: Punto(1280, 720))
    #expect(e.lista.allSatisfy { $0.mapeo.lienzo == Punto(1280, 720) })
}

@Test("el avance de una transición va de 0 a 1 y termina; un corte no dura")
func avance() {
    let t = Transicion(.fundido, duracion: 2)
    #expect(t.avance(0) == 0)
    #expect(t.avance(1) == 0.5)
    #expect(t.avance(2) == nil)
    #expect(Transicion(.corte, duracion: 2).avance(0.5) == nil)
    #expect(Transicion(.destello, duracion: 0).avance(0) == nil)
}

private func cerca(_ a: [Double], _ b: [Double]) -> Bool {
    zip(a, b).allSatisfy { abs($0 - $1) < 1e-6 }
}

@Test("girar el tono: una vuelta lo deja igual, el gris no cambia y el rojo pasa a verde y a azul")
func matiz() {
    let rojo = [1.0, 0, 0]
    #expect(cerca(girarMatiz(rojo, 1), rojo))
    #expect(cerca(girarMatiz([0.5, 0.5, 0.5], 0.3), [0.5, 0.5, 0.5]))
    #expect(cerca(girarMatiz(rojo, 1 / 3), [0, 1, 0]))
    #expect(cerca(girarMatiz(rojo, 2 / 3), [0, 0, 1]))
}

@Test("una superficie gira su tono con su señal del audio")
func tonoDeCapa() {
    var c = CapaDeMapeo(id: 1, nombre: "a", superficie: Superficie(forma: .cuadro, pts: [Punto(0, 0), Punto(1, 0), Punto(1, 1), Punto(0, 1)]))
    c.matiz = 0.1
    #expect(c.giroDeTono([.kick: 1]) == 0.1)
    c.colorConAudio = .kick
    c.giroConAudio = 0.4
    #expect(abs(c.giroDeTono([.kick: 0.5]) - 0.3) < 1e-9)
    #expect(abs(c.giroDeTono([.kick: 3]) - 0.5) < 1e-9)
}

@Test("un color enlazado a una señal gira su tono; sin enlace no se mueve aunque se llame kick")
func colorEnlazado() throws {
    let fuente = """
    /*{ "INPUTS": [
      { "NAME": "tinta", "TYPE": "color", "DEFAULT": [1, 0, 0, 1] },
      { "NAME": "kick", "TYPE": "color", "DEFAULT": [1, 0, 0, 1] } ] }*/
    void main() { gl_FragColor = vec4(0.0); }
    """
    let entradas = try analizarISF(fuente).entradas
    var v = valoresPorDefecto(entradas)
    aplicarAudio(&v, entradas: entradas, enlaces: ["tinta": .bajo], senales: [.bajo: 1, .kick: 1])
    #expect(cerca(try #require(v["tinta"]), girarMatiz([1, 0, 0], giroDeColorConAudio) + [1]))
    #expect(v["kick"] == [1, 0, 0, 1])
}

private func orden(_ m: Mapeo) -> [Int] { m.capas.map(\.id) }

@Test("varias superficies suben y bajan juntas, sin cambiar su orden y sin pasarse del borde")
func moverVarias() {
    var m = mapeoCon([.cuadro, .triangulo, .circulo, .linea, .mascara])
    let ids = orden(m)  // [1, 2, 3, 4, 5], la última encima
    m.mover([ids[0], ids[2]], 1)
    #expect(orden(m) == [ids[1], ids[0], ids[3], ids[2], ids[4]])
    m.mover([ids[0], ids[2]], 1)
    #expect(orden(m) == [ids[1], ids[3], ids[0], ids[4], ids[2]])
    // La de hasta arriba ya no sube; la otra se le junta abajo.
    m.mover([ids[0], ids[2]], 1)
    #expect(orden(m) == [ids[1], ids[3], ids[4], ids[0], ids[2]])
    m.mover([ids[0], ids[2]], 1)
    #expect(orden(m) == [ids[1], ids[3], ids[4], ids[0], ids[2]])
    m.mover([ids[1]], -1)
    #expect(orden(m) == [ids[1], ids[3], ids[4], ids[0], ids[2]])
}

@Test("llevar varias hasta arriba o hasta abajo conserva su orden")
func llevarVarias() {
    var m = mapeoCon([.cuadro, .triangulo, .circulo, .linea])
    let ids = orden(m)
    m.llevar([ids[0], ids[2]], arriba: true)
    #expect(orden(m) == [ids[1], ids[3], ids[0], ids[2]])
    m.llevar([ids[2], ids[3]], arriba: false)
    #expect(orden(m) == [ids[3], ids[2], ids[1], ids[0]])
}

@Test("teñir: lo blanco queda del color del tinte, lo negro sigue negro, y 0 no cambia nada")
func tenido() {
    let magenta = [1.0, 0.2, 0.6]
    #expect(cerca(tenir([1, 1, 1], magenta, 1), magenta))
    #expect(cerca(tenir([0, 0, 0], magenta, 1), [0, 0, 0]))
    #expect(cerca(tenir([0.3, 0.5, 0.7], magenta, 0), [0.3, 0.5, 0.7]))
}

@Test("las superficies nuevas de una escena no repiten el id de las de otra; las copias sí conservan el suyo")
func idsEntreEscenas() throws {
    var e = Escenas(primera: mapeoCon([.cuadro, .circulo, .cuadro]))
    let a = e.lista[0].id
    let b = e.agregar(lienzo: Punto(1920, 1080))
    var m = try #require(e.paraEditar(b))
    let nueva = m.nueva(.cuadro)
    #expect(e.escena(a)?.mapeo.capa(nueva) == nil)
    e.guardar(m, en: b)
    // De regreso en la primera, tampoco repite el de la segunda.
    var primera = try #require(e.paraEditar(a))
    #expect(primera.nueva(.cuadro) != nueva)
    let copia = e.clonar(a)
    let clon = try #require(copia)
    #expect(e.escena(clon)?.mapeo.capas.map(\.id) == e.escena(a)?.mapeo.capas.map(\.id))
}
