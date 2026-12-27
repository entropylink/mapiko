import Foundation
import Testing
@testable import MapikoCore

/// Cuatro superficies: tres cuadros y una máscara; la primera con un shader ya ajustado.
private func escenario() -> (Mapeo, [Int], mascara: Int) {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let ids = [m.nueva(.cuadro), m.nueva(.cuadro), m.nueva(.circulo)]
    let mascara = m.nueva(.mascara)
    m.capas[0].contenido = .shader("a.fs")
    m.capas[0].parametros = ["speed": [0.7], "zoom": [2]]
    m.capas[0].enlacesDeAudio = ["zoom": .kick]
    m.capas[0].agregarEfecto("fx.fs")
    m.capas[0].tenido = 0.4
    m.capas[2].contenido = .video("x.mov")
    m.capas[2].parametros = ["viejo": [1]]
    return (m, ids, mascara)
}

private func cambiar(_ m: inout Mapeo, _ f: (inout Mapeo) -> Void) {
    let antes = m
    f(&m)
    m.igualarVinculadas(desde: antes)
}

@Test("Vincular copia todo lo que se ve y respeta la forma; la máscara no entra")
func vincularCopia() {
    var (m, ids, mascara) = escenario()
    let formas = m.capas.map(\.superficie)
    let listo = m.vincular(Set(ids + [mascara]), con: ids[0], unida: false)
    #expect(listo)
    #expect(m.vinculadas(ids[1]) == ids)
    #expect(m.capas.map(\.superficie) == formas)
    for i in 1...2 {
        #expect(m.capas[i].seVeIgual(a: m.capas[0]))
        #expect(m.capas[i].parametros == ["speed": [0.7], "zoom": [2]])
    }
    #expect(m.capa(mascara)?.vinculo == nil)
    #expect(Set(ids.map { m.capa($0)?.dibujoCompartido }).count == 1)
    // Una sola no se vincula con nadie.
    var sola = escenario().0
    let nada = sola.vincular([mascara], con: ids[0], unida: false)
    #expect(!nada && !sola.hayVinculos)
}

@Test("Lo que cambia en una vinculada cambia en todas, también dos cosas a la vez en dos distintas")
func cambiosSincronizados() {
    var (m, ids, _) = escenario()
    m.vincular(Set(ids), con: ids[0], unida: false)
    cambiar(&m) { $0.capas[2].parametros["speed"] = [0.1] }
    #expect(ids.allSatisfy { m.capa($0)?.parametros["speed"] == [0.1] })
    cambiar(&m) {
        $0.capas[2].parametros["speed"] = [0.9]
        $0.capas[1].parametros["zoom"] = [5]
        $0.capas[1].matiz = 0.25
    }
    for id in ids {
        #expect(m.capa(id)?.parametros == ["speed": [0.9], "zoom": [5]])
        #expect(m.capa(id)?.matiz == 0.25)
    }
    // Otro shader en una borra los valores del viejo en todas.
    cambiar(&m) { ($0.capas[1].contenido, $0.capas[1].parametros) = (.shader("b.fs"), [:]) }
    #expect(ids.allSatisfy { m.capa($0)?.contenido == .shader("b.fs") && m.capa($0)?.parametros == [:] })
    // La opacidad y la geometría son de cada una.
    cambiar(&m) { $0.capas[1].opacidad = 0.3 }
    #expect(m.capas[0].opacidad == 1 && m.capas[1].opacidad == 0.3)
}

@Test("One Picture entre vinculadas no necesita grupo")
func unaImagenVinculada() {
    var (m, ids, _) = escenario()
    m.vincular([ids[0], ids[1]], con: ids[0], unida: true)
    let zona = m.capas[0].zonaUnida.flatMap { m.zonasUnidas()[$0] }
    let xs = (m.capas[0].superficie.pts + m.capas[1].superficie.pts).map(\.x)
    #expect(zona?.min.x == xs.min() && zona?.max.x == xs.max())
    #expect(m.capas[0].grupo == nil)
    // Pasar a copias completas en una pasa en todas.
    cambiar(&m) { $0.capas[1].unida = false }
    #expect(m.capas[0].unida == false && m.zonasUnidas().isEmpty)
}

@Test("Soltar, quitar de la lista, borrar y duplicar")
func soltarVinculadas() {
    var (m, ids, _) = escenario()
    m.vincular(Set(ids), con: ids[0], unida: true)
    let v = m.capas[0].vinculo
    m.vincular([ids[0], ids[1]], con: ids[0], unida: true)
    #expect(m.capas[0].vinculo == v)
    #expect(m.capas[2].vinculo == nil && !m.capas[2].unida && m.capas[2].contenido == .shader("a.fs"))
    let copia = m.duplicar(ids[1])
    #expect(copia.map { m.vinculadas($0).count } == 3)
    if let copia { m.borrar(copia) }
    m.desvincular([ids[1]])
    // La que quedó sola también se suelta.
    #expect(!m.hayVinculos && !m.capas[0].unida)
    m.vincular([ids[0], ids[1]], con: ids[0], unida: false)
    #expect(m.capas[0].vinculo != v)
}

@Test("Se guarda, y los cues recuerdan los vínculos")
func vinculosEnCues() throws {
    var (m, ids, _) = escenario()
    var show = Show()
    let sueltas = show.capturar(m)
    m.vincular(Set(ids), con: ids[0], unida: true)
    show.actual = sueltas
    let juntas = show.capturar(m)
    let leido = try JSONDecoder().decode(Mapeo.self, from: JSONEncoder().encode(m))
    #expect(leido == m)

    let cue = { (id: Int) in show.cues.first { $0.id == id } }
    var otro = m
    cue(sueltas)?.aplicar(a: &otro)
    otro.igualarVinculadas(desde: m)
    #expect(!otro.hayVinculos && otro.capas[2].contenido == .video("x.mov"))
    let antes = otro
    cue(juntas)?.aplicar(a: &otro)
    otro.igualarVinculadas(desde: antes)
    #expect(otro.vinculadas(ids[0]) == ids && otro.capas[1].unida)

    // Un cue de antes de los vínculos se ve como se guardó.
    var viejo = try #require(cue(sueltas))
    for k in viejo.capas.keys { viejo.capas[k]?.union = nil }
    var n = m
    viejo.aplicar(a: &n)
    n.igualarVinculadas(desde: m)
    #expect(!n.hayVinculos && n.capas[2].contenido == .video("x.mov"))
}

@Test("La timeline mueve un control en una vinculada y se mueve en todas, sobre lo que puso el cue")
func vinculosEnTimeline() {
    var (m, ids, _) = escenario()
    m.vincular(Set(ids), con: ids[0], unida: false)
    var show = Show()
    let cue = show.capturar(m)
    cambiar(&m) { $0.capas[0].parametros["speed"] = [0.2] }
    var tl = Timeline(id: 1, nombre: "T")
    tl.ponerCue(cue, en: 0)
    tl.grabar(.parametro(capa: ids[2], nombre: "speed", componente: 0), 0.55, en: 0)
    let r = tl.aplicar(a: m, en: 5, cues: show.cues)
    #expect(ids.allSatisfy { r.capa($0)?.parametros == ["speed": [0.55], "zoom": [2]] })
}

@Test("En un fundido, las copias de antes no se mezclan con las nuevas")
func vinculosEnFundido() {
    var (m, ids, _) = escenario()
    m.vincular(Set(ids), con: ids[0], unida: false)
    let desde = Show.estados(m)
    cambiar(&m) { ($0.capas[0].contenido, $0.capas[0].parametros) = (.shader("b.fs"), [:]) }
    let f = mapeoEnFundido(m, desde: desde, k: 0.5)
    var r = f
    r.igualarVinculadas(desde: f)
    #expect(r == f)
    var movido = f
    if let i = movido.indice(ids[1]) { movido.capas[i].parametros["speed"] = [0.3] }
    movido.igualarVinculadas(desde: f)
    #expect(ids.allSatisfy { movido.capa($0)?.parametros["speed"] == [0.3] })
    #expect(ids.allSatisfy { movido.capa(idDeSalida($0))?.contenido == .shader("a.fs") })
    #expect(ids.allSatisfy { movido.capa(idDeSalida($0))?.parametros["speed"] == [0.7] })
}
