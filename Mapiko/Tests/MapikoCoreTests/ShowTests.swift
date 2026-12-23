// Pruebas del show: cues, fundidos y MIDI. La de recalibrar es el criterio de salida de la Fase 5.
import Foundation
import Testing
@testable import MapikoCore

/// Dos superficies: una con la rejilla y otra con un shader.
private func mapeoDePrueba() -> (Mapeo, Int, Int) {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let a = m.nueva(.cuadro, contenido: .alineacion)
    let b = m.nueva(.circulo, contenido: .shader("shaders/rayas/rayas.fs"))
    return (m, a, b)
}

@Test("recalibrar: se mueven las esquinas después de guardar los cues y todos siguen con la geometría nueva")
func recalibrar() throws {
    var (m, a, b) = mapeoDePrueba()
    var show = Show()
    let uno = show.capturar(m)
    m.capas[m.indice(a)!].contenido = .generador(.ondas)
    m.capas[m.indice(b)!].parametros = ["ancho": [0.4]]
    let dos = show.capturar(m)

    // El proyector se movió: se reajusta la superficie a una vez.
    let corrida = m.capas[m.indice(a)!].superficie.pts.map { $0 + Punto(37, -12) }
    m.capas[m.indice(a)!].superficie.pts = corrida

    for id in [uno, dos, uno] {
        try #require(show.cues.first { $0.id == id }).aplicar(a: &m)
        #expect(m.capas[m.indice(a)!].superficie.pts == corrida)
    }
    try #require(show.cues.first { $0.id == dos }).aplicar(a: &m)
    #expect(m.capa(a)?.contenido == .generador(.ondas))
    #expect(m.capa(b)?.parametros == ["ancho": [0.4]])
    try #require(show.cues.first { $0.id == uno }).aplicar(a: &m)
    #expect(m.capa(a)?.contenido == .alineacion)
    #expect(m.capa(b)?.parametros == [:])
}

@Test("una superficie que se agregó después de guardar el cue se queda como está")
func superficieNueva() throws {
    var (m, _, _) = mapeoDePrueba()
    var show = Show()
    let id = show.capturar(m)
    let nueva = m.nueva(.triangulo, contenido: .blanco)
    try #require(show.cues.first { $0.id == id }).aplicar(a: &m)
    #expect(m.capa(nueva)?.contenido == .blanco)
}

@Test("la lista de cues: capturar después del actual, siguiente, anterior, mover, actualizar y borrar")
func listaDeCues() throws {
    let (m, a, _) = mapeoDePrueba()
    var show = Show()
    #expect(show.siguienteCue == nil)
    let uno = show.capturar(m), dos = show.capturar(m)
    show.actual = uno
    let medio = show.capturar(m, nombre: "Medio")
    #expect(show.cues.map(\.id) == [uno, medio, dos])
    #expect(show.siguienteCue?.id == medio)
    show.actual = medio
    #expect(show.cueAnterior?.id == uno && show.siguienteCue?.id == dos)
    show.actual = dos
    #expect(show.siguienteCue == nil)
    show.mover(dos, -1)
    #expect(show.cues.map(\.id) == [uno, dos, medio])

    var otro = m
    otro.capas[otro.indice(a)!].opacidad = 0.3
    show.actualizar(medio, con: otro)
    #expect(show.cues[2].capas[a]?.opacidad == 0.3)
    #expect(show.cues[2].nombre == "Medio")

    show.asignar(MensajeMIDI(.nota, canal: 0, numero: 40), a: .cue(dos))
    show.borrar(dos)
    #expect(show.actual == nil && show.midi.isEmpty && show.cues.count == 2)
    // Los ids no se repiten aunque se borre.
    #expect(show.capturar(m) > medio)
}

@Test("el show se guarda y se lee igual, y un show.json sin campos nuevos se abre")
func guardarShow() throws {
    let (m, _, _) = mapeoDePrueba()
    var show = Show()
    let id = show.capturar(m)
    show.cues[0].fundido = 2.5
    show.cues[0].duracion = 10
    show.actual = id
    show.modoShow = true
    show.gananciaDeAudio = 4
    show.asignar(MensajeMIDI(.control, canal: 9, numero: 7), a: .opacidad(1))
    let leido = try JSONDecoder().decode(Show.self, from: JSONEncoder().encode(show))
    #expect(leido == show)
    let viejo = try JSONDecoder().decode(Show.self, from: Data(#"{"cues": []}"#.utf8))
    #expect(viejo.cues.isEmpty && !viejo.modoShow && viejo.actual == nil && viejo.gananciaDeAudio == 1)
}

@Test("fundido con el mismo contenido: una sola superficie con la opacidad y las entradas interpoladas")
func fundidoMismoContenido() {
    var (m, _, b) = mapeoDePrueba()
    let desde = Show.estados(m)
    let i = m.indice(b)!
    m.capas[i].opacidad = 0.5
    m.capas[i].parametros = ["ancho": [0.4], "color": [1, 0, 0, 1]]
    var antes = desde
    antes[b]?.parametros = ["ancho": [0.2], "color": [0, 0, 1, 1]]
    let r = mapeoEnFundido(m, desde: antes, k: 0.5)
    #expect(r.capas.count == 2)
    let c = r.capa(b)!
    #expect(c.opacidad == 0.75)
    #expect(abs(c.parametros["ancho"]![0] - 0.3) < 1e-12)
    #expect(c.parametros["color"] == [0.5, 0, 0.5, 1])
    #expect(mapeoEnFundido(m, desde: antes, k: 1).capa(b)?.parametros == m.capa(b)?.parametros)
}

@Test("fundido con otro contenido: la de antes abajo y la nueva encima, y el resultado es el fundido exacto")
func fundidoOtroContenido() throws {
    var (m, a, _) = mapeoDePrueba()
    let desde = Show.estados(m)
    m.capas[m.indice(a)!].contenido = .blanco
    m.capas[m.indice(a)!].opacidad = 0.8
    for k in [0.0, 0.25, 0.5, 0.9, 1.0] {
        let r = mapeoEnFundido(m, desde: desde, k: k)
        #expect(r.capas.count == 3)
        let vieja = try #require(r.capa(idDeSalida(a)))
        let nueva = try #require(r.capa(a))
        #expect(r.indice(idDeSalida(a))! < r.indice(a)!)
        #expect(vieja.contenido == .alineacion && nueva.contenido == .blanco)
        // Mezcla normal sobre un fondo B, con un color por capa: el resultado debe ser (1-k)·antes + k·después.
        let (colorA, colorN, fondo) = (0.2, 0.9, 0.05)
        let conVieja = colorA * vieja.opacidad + fondo * (1 - vieja.opacidad)
        let final = colorN * nueva.opacidad + conVieja * (1 - nueva.opacidad)
        let esperado = (1 - k) * (colorA * 1 + fondo * 0) + k * (colorN * 0.8 + fondo * 0.2)
        #expect(abs(final - esperado) < 1e-9, "k = \(k)")
    }
}

@Test("fundido hacia una superficie oculta la apaga poco a poco")
func fundidoAOculta() {
    var (m, a, _) = mapeoDePrueba()
    let desde = Show.estados(m)
    m.capas[m.indice(a)!].oculta = true
    let r = mapeoEnFundido(m, desde: desde, k: 0.25)
    #expect(r.capa(a)?.oculta == false)
    #expect(r.capa(a)?.opacidad == 0.75)
    #expect(opacidadQueSale(1, 1, 1) == 0)
}

@Test("MIDI: notas y controles en paquetes UMP de MIDI 1.0")
func ump() {
    #expect(eventoMIDI(ump: 0x2093_247F) == EventoMIDI(MensajeMIDI(.nota, canal: 3, numero: 0x24), valor: 127))
    #expect(eventoMIDI(ump: 0x2083_2440) == EventoMIDI(MensajeMIDI(.nota, canal: 3, numero: 0x24), valor: 0))
    #expect(eventoMIDI(ump: 0x20B0_0740) == EventoMIDI(MensajeMIDI(.control, canal: 0, numero: 7), valor: 64))
    #expect(eventoMIDI(ump: 0x20E0_0040) == nil) // pitch bend
    #expect(eventoMIDI(ump: 0x4093_2400) == nil) // MIDI 2.0
    #expect(MensajeMIDI(.control, canal: 9, numero: 7).texto == "CC 7 · channel 10")
}

@Test("MIDI: un botón se dispara solo al apretarlo y una perilla manda su valor")
func despachador() {
    let pad = MensajeMIDI(.nota, canal: 0, numero: 36), boton = MensajeMIDI(.control, canal: 0, numero: 20)
    let fader = MensajeMIDI(.control, canal: 0, numero: 7)
    let asignaciones = [AsignacionMIDI(mensaje: pad, accion: .go), AsignacionMIDI(mensaje: boton, accion: .apagon),
                        AsignacionMIDI(mensaje: fader, accion: .opacidad(2))]
    var d = DespachadorMIDI()
    func acciones(_ m: MensajeMIDI, _ v: Int) -> [AccionMIDI] { d.acciones(EventoMIDI(m, valor: v), asignaciones).map(\.accion) }
    #expect(acciones(pad, 30) == [.go])
    #expect(acciones(pad, 0).isEmpty)
    #expect(acciones(pad, 100) == [.go])
    #expect(acciones(boton, 127) == [.apagon])
    #expect(acciones(boton, 127).isEmpty)
    #expect(acciones(boton, 0).isEmpty)
    #expect(acciones(boton, 90) == [.apagon])
    let v = d.acciones(EventoMIDI(fader, valor: 127), asignaciones)
    #expect(v.count == 1 && v[0].accion == .opacidad(2) && v[0].valor == 1)
    #expect(acciones(MensajeMIDI(.nota, canal: 1, numero: 36), 127).isEmpty) // otro canal
    #expect(DespachadorMIDI.sirveParaAprender(EventoMIDI(pad, valor: 0)) == false)

    var show = Show()
    show.asignar(pad, a: .go)
    show.asignar(pad, a: .anterior)
    show.asignar(boton, a: .anterior)
    #expect(show.midi == [AsignacionMIDI(mensaje: boton, accion: .anterior)])
}

@Test("un cue guarda también los colores, el acomodo y el video; uno de antes los deja como estén")
func cueConAspecto() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let a = m.nueva(.cuadro, contenido: .video("uno.mp4"))
    m.capas[0].matiz = 0.9
    m.capas[0].acomodo = Acomodo(zoom: 2)
    m.capas[0].video = AjustesDeVideo(velocidad: 0.5)
    var show = Show()
    let id = show.capturar(m)
    let guardado = m.capas[0]
    m.capas[0].matiz = 0.1
    m.capas[0].acomodo = nil
    m.capas[0].video = nil
    let desde = Show.estados(m)

    var r = m
    let cue = try JSONDecoder().decode(Cue.self, from: JSONEncoder().encode(show.cues[0]))
    #expect(cue.id == id)
    cue.aplicar(a: &r)
    #expect(r.capas[0] == guardado)
    // De 0.1 a 0.9 por el lado corto: pasa por 0, no por 0.5.
    let medio = try #require(mapeoEnFundido(r, desde: desde, k: 0.5).capa(a)).matiz
    #expect(abs(medio - medio.rounded()) < 1e-9)

    var viejo = cue
    viejo.capas[a]?.aspecto = nil
    var s = m
    viejo.aplicar(a: &s)
    #expect(s.capas[0].matiz == 0.1 && s.capas[0].video == nil)
}
