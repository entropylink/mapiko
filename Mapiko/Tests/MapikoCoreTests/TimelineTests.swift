// Pruebas de la timeline (Fase 7): interpolaciones, marcadores, cómo se ve el mapeo en cada segundo y guardado.
import Foundation
import Testing
@testable import MapikoCore

private func pista(_ ks: [(Double, Double)], _ i: Interpolacion) -> Pista {
    var p = Pista(id: 1, destino: .opacidad(capa: 1))
    for (t, v) in ks { p.poner(Keyframe(t: t, valor: v, interpolacion: i)) }
    return p
}

private func cerca(_ a: Double?, _ b: Double, _ tol: Double = 1e-6) -> Bool {
    a.map { abs($0 - b) < tol } ?? false
}

@Test("las cuatro interpolaciones de MadMapper, y antes y después de los keyframes")
func interpolaciones() {
    #expect(pista([], .lineal).valor(en: 1) == nil)

    let corte = pista([(0, 0), (2, 1)], .ninguna)
    #expect(corte.valor(en: 1.99) == 0)
    #expect(corte.valor(en: 2) == 1)

    let lineal = pista([(1, 0), (3, 1)], .lineal)
    #expect(lineal.valor(en: 0) == 0)
    #expect(cerca(lineal.valor(en: 2), 0.5))
    #expect(lineal.valor(en: 9) == 1)

    // Bezier sin tocar las asas: plana en las puntas, simétrica, pasa por la mitad.
    let bezier = pista([(0, 0), (1, 1)], .bezier)
    #expect(cerca(bezier.valor(en: 0.5), 0.5))
    #expect(bezier.valor(en: 0.1)! < 0.05)
    #expect(bezier.valor(en: 0.9)! > 0.95)
    // Un asa que sube adelanta la curva.
    var asa = bezier
    asa.cambiar(0) { $0.salida = Asa(dt: 0.3, dv: 0.6) }
    #expect(asa.valor(en: 0.3)! > bezier.valor(en: 0.3)!)

    // Curva automática con dos keyframes: plana en las puntas (smoothstep).
    let curva = pista([(0, 0), (1, 1)], .curva)
    #expect(cerca(curva.valor(en: 0.25), 0.15625))
    // Con tres, pasa por el de en medio sin quiebre.
    let tres = pista([(0, 0), (1, 1), (2, 0)], .curva)
    #expect(tres.valor(en: 1) == 1)
    #expect(cerca(tres.valor(en: 0.99), tres.valor(en: 1.01)!, 1e-3))
}

@Test("poner un keyframe encima de otro cambia su valor; moverlo lo reacomoda")
func editarKeyframes() {
    var p = pista([(0, 0), (1, 1)], .bezier)
    p.poner(Keyframe(t: 1.01, valor: 0.3))
    #expect(p.keyframes.count == 2)
    #expect(p.keyframes[1].valor == 0.3)
    #expect(p.keyframes[1].interpolacion == .bezier)
    let i = p.cambiar(0) { $0.t = 5 }
    #expect(i == 1)
    #expect(p.keyframes.map(\.t) == [1, 5])
    p.borrar(0)
    #expect(p.keyframes.map(\.t) == [5])
}

@Test("marcadores: la pausa detiene y el GO sigue; el bucle regresa al marcador anterior; ir a salta")
func marcadores() {
    var tl = Timeline(id: 1, nombre: "T")
    tl.duracion = 30
    let inicio = tl.agregarMarcador(en: 4)
    tl.agregarMarcador(en: 5, accion: .pausa)
    var r = tl.avanzar(desde: 3, 4)
    #expect(r.t == 5 && !r.sigue && r.marcador?.accion == .pausa)
    // Detenida en la pausa, el GO sigue adelante.
    r = tl.avanzar(desde: 5, 1)
    #expect(r.t == 6 && r.sigue)

    tl.agregarMarcador(en: 10, accion: .bucle)
    r = tl.avanzar(desde: 9, 3)
    // 1 s hasta el bucle, regresa a 5 (el marcador anterior) y avanza 2 más.
    #expect(cerca(r.t, 7) && r.sigue)

    var salto = Timeline(id: 2, nombre: "S")
    salto.duracion = 30
    let destino = salto.agregarMarcador(en: 20)
    salto.agregarMarcador(en: 2, accion: .irA(destino))
    r = salto.avanzar(desde: 1, 2)
    #expect(cerca(r.t, 21) && r.sigue)
    // Al final se detiene.
    r = salto.avanzar(desde: 25, 10)
    #expect(r.t == 30 && !r.sigue)
    // Borrar el destino desarma el salto.
    salto.borrarMarcador(destino)
    #expect(salto.marcadores.first?.accion == .seguir)
    _ = inicio
}

@Test("la timeline pone cues con su fundido y encima las pistas, sin tocar la geometría")
func aplicarTimeline() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let a = m.nueva(.cuadro, contenido: .alineacion)
    let b = m.nueva(.circulo, contenido: .shader("shaders/rayas/rayas.fs"))
    m.capas[m.indice(b)!].parametros = ["ancho": [0.2], "color": [1, 0, 0, 1]]
    var show = Show()
    let uno = show.capturar(m)
    m.capas[m.indice(a)!].contenido = .generador(.ondas)
    let dos = show.capturar(m)
    show.cues[show.indice(dos)!].fundido = 2

    let id = show.nuevaTimeline()
    var tl = try #require(show.timelines.first { $0.id == id })
    tl.ponerCue(uno, en: 0)
    tl.ponerCue(dos, en: 10)
    tl.grabar(.opacidad(capa: b), 0, en: 0)
    tl.grabar(.opacidad(capa: b), 1, en: 4)
    tl.grabar(.parametro(capa: b, nombre: "color", componente: 1), 0.5, en: 0)

    // El proyector se movió después: la timeline no toca la geometría.
    let corrida = m.capas[m.indice(a)!].superficie.pts.map { $0 + Punto(20, 5) }
    m.capas[m.indice(a)!].superficie.pts = corrida

    let en2 = tl.aplicar(a: m, en: 2, cues: show.cues)
    #expect(en2.capa(a)?.contenido == .alineacion)
    #expect(en2.capa(a)?.superficie.pts == corrida)
    #expect(cerca(en2.capa(b)?.opacidad, 0.5))
    #expect(en2.capa(b)?.parametros["color"] == [1, 0.5, 0, 1])

    // A la mitad del fundido de 2 s es lo mismo que el fundido de la lista de cues.
    var desde = m, hacia = m
    show.cues[show.indice(uno)!].aplicar(a: &desde)
    show.cues[show.indice(dos)!].aplicar(a: &hacia)
    var esperado = mapeoEnFundido(hacia, desde: Show.estados(desde), k: 0.5)
    esperado.capas[esperado.indice(b)!].opacidad = 1
    esperado.capas[esperado.indice(b)!].parametros["color"] = [1, 0.5, 0, 1]
    #expect(tl.aplicar(a: m, en: 11, cues: show.cues) == esperado)
    #expect(tl.aplicar(a: m, en: 12, cues: show.cues).capa(a)?.contenido == .generador(.ondas))

    // Silenciada, la pista no cuenta. Un parámetro que la superficie no tiene se ignora.
    tl.pistas[0].silenciada = true
    tl.grabar(.parametro(capa: b, nombre: "no-existe", componente: 0), 3, en: 0)
    #expect(tl.aplicar(a: m, en: 2, cues: show.cues).capa(b)?.opacidad == m.capa(b)?.opacidad)
}

@Test("las timelines se guardan; un show de antes se abre sin ellas; borrar un cue lo quita de la pista")
func guardarTimelines() throws {
    var show = Show()
    var m = Mapeo(lienzo: Punto(1920, 1080))
    m.nueva(.cuadro)
    let cue = show.capturar(m)
    let id = show.nuevaTimeline()
    let i = try #require(show.indice(timeline: id))
    show.timelines[i].ponerCue(cue, en: 3)
    show.timelines[i].grabar(.efecto(capa: 1, nombre: "x", componente: 0), 0.7, en: 1, interpolacion: .curva)
    show.timelines[i].agregarMarcador(en: 8, accion: .pausa)
    show.abierta = id
    show.posicion = 8

    let datos = try JSONEncoder().encode(show)
    let leido = try JSONDecoder().decode(Show.self, from: datos)
    #expect(leido == show)
    // Lo que se crea después no repite ids.
    var siguiente = leido
    let nueva = siguiente.nuevaTimeline()
    #expect(nueva > max(cue, id))

    let viejo = try JSONDecoder().decode(Show.self, from: Data(#"{"cues":[],"midi":[]}"#.utf8))
    #expect(viejo.timelines.isEmpty && viejo.abierta == nil && viejo.posicion == 0)

    show.borrar(cue)
    #expect(show.timelines[i].cues.isEmpty)
}

@Test("una pista de audio suena solo en su tramo, alarga la timeline y se guarda; una timeline sin audio se abre")
func pistasDeAudio() throws {
    var tl = Timeline(id: 1, nombre: "T")
    tl.duracion = 30
    let marcador = tl.agregarMarcador(en: 2)
    let id = tl.agregarAudio("cancion.m4a", duracion: 95.5, en: 10)
    #expect(id != marcador)
    #expect(tl.duracion == 106)
    let a = try #require(tl.audios.first)
    #expect(a.enArchivo(9.9) == nil)
    #expect(a.enArchivo(10) == 0)
    #expect(a.enArchivo(40) == 30)
    #expect(a.enArchivo(105.5) == nil)

    let leida = try JSONDecoder().decode(Timeline.self, from: JSONEncoder().encode(tl))
    #expect(leida == tl)
    let vieja = try JSONDecoder().decode(Timeline.self, from: Data(#"{"id":3,"nombre":"V","duracion":20,"pistas":[],"cues":[],"marcadores":[{"id":4,"t":1,"nombre":"M","accion":{"pausa":{}}}]}"#.utf8))
    #expect(vieja.audios.isEmpty && vieja.marcadores.count == 1)
    var otra = vieja
    #expect(otra.agregarMarcador(en: 5) == 5)
}

@Test("la forma de onda toma el pico de cada bloque")
func formaDeOnda() {
    #expect(picos([0.1, -0.5, 0.2, 0.3, -2, 0], porBloque: 2) == [0.5, 0.3, 1])
    #expect(picos([0.1, 0.4, 0.2], porBloque: 2) == [0.4, 0.2])
    #expect(picos([], porBloque: 4).isEmpty)
}

@Test("una pista mueve un control aunque el cue se haya guardado antes de tocarlo")
func pistaConCueViejo() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let a = m.nueva(.cuadro, contenido: .shader("shaders/rayas/rayas.fs"))
    var show = Show()
    let cue = show.capturar(m)
    m.capas[0].parametros["ancho"] = [0.2]
    let id = show.nuevaTimeline()
    var tl = try #require(show.timelines.first { $0.id == id })
    tl.ponerCue(cue, en: 0)
    tl.grabar(.parametro(capa: a, nombre: "ancho", componente: 0), 0.9, en: 0)
    #expect(tl.aplicar(a: m, en: 5, cues: show.cues).capa(a)?.parametros["ancho"] == [0.9])
}
