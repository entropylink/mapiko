// Playlists y velocidad de los videos (Videos.swift), escenas por MIDI (Escenas.swift) y perillas de superficie.
import Foundation
import Testing
import MapikoCore

@Test("la playlist da la vuelta hacia adelante y hacia atrás; sin lista es solo el video de la superficie")
func playlistVecinos() {
    let a = AjustesDeVideo(lista: ["a.mp4", "b.mp4", "c.mp4"])
    #expect(a.vecino(de: "a.mp4", paso: 1, dela: "a.mp4") == "b.mp4")
    #expect(a.vecino(de: "c.mp4", paso: 1, dela: "a.mp4") == "a.mp4")
    #expect(a.vecino(de: "a.mp4", paso: -1, dela: "a.mp4") == "c.mp4")
    // Si el que suena ya no está en la lista, vuelve al primero.
    #expect(a.vecino(de: "x.mp4", paso: 1, dela: "a.mp4") == "a.mp4")
    let sola = AjustesDeVideo()
    #expect(sola.videos("v.mov") == ["v.mov"])
    #expect(sola.vecino(de: "v.mov", paso: 1, dela: "v.mov") == "v.mov")
}

@Test("al acabar: repetir y detener no cambian de video; siguiente y al azar sí, y al azar nunca repite")
func alAcabarUnVideo() {
    var a = AjustesDeVideo(lista: ["a", "b", "c"])
    #expect(a.alAcabar("a", dela: "a", azar: 0.5) == nil)
    a.alTerminar = .detener
    #expect(a.alAcabar("a", dela: "a", azar: 0.5) == nil)
    a.alTerminar = .siguiente
    #expect(a.alAcabar("b", dela: "a", azar: 0.5) == "c")
    a.alTerminar = .alAzar
    for x in stride(from: 0.0, through: 1.0, by: 0.1) {
        let s = a.alAcabar("b", dela: "a", azar: x)
        #expect(s != nil && s != "b")
    }
    #expect(AjustesDeVideo(alTerminar: .alAzar).alAcabar("v", dela: "v", azar: 0.3) == "v")
}

@Test("la perilla de velocidad va de ¼ a 4 con 1 a la mitad, y se puede volver de la velocidad a la perilla")
func perillaDeVelocidad() {
    #expect(abs(AjustesDeVideo.velocidad(perilla: 0) - 0.25) < 1e-9)
    #expect(abs(AjustesDeVideo.velocidad(perilla: 0.5) - 1) < 1e-9)
    #expect(abs(AjustesDeVideo.velocidad(perilla: 1) - 4) < 1e-9)
    #expect(abs(AjustesDeVideo.perilla(velocidad: 2) - 0.75) < 1e-9)
}

@Test("las perillas de superficie mueven velocidad, tono, tinte y zoom; la posición no toca el mapeo")
func perillasDeSuperficie() {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    m.nueva(.cuadro)
    var c = m.capas[0]
    ajustar(&c, .velocidadDeVideo, 1)
    #expect(c.video?.velocidad == 4)
    ajustar(&c, .matiz, 0.25)
    #expect(c.matiz == 0.25)
    ajustar(&c, .tenido, 2)
    #expect(c.tenido == 1)
    ajustar(&c, .zoom, 0.5)
    #expect(c.acomodo?.zoom == 1)
    let antes = c
    ajustar(&c, .posicionDeVideo, 0.7)
    #expect(c == antes)
    #expect(!AjusteDeCapa.posicionDeVideo.conOscilador && AjusteDeCapa.zoom.conOscilador)
}

@Test("escena siguiente y anterior dan la vuelta desde la que está al aire")
func escenasVecinas() {
    var e = Escenas(primera: Mapeo(lienzo: Punto(1920, 1080)))
    let dos = e.agregar(lienzo: Punto(1920, 1080))
    let tres = e.agregar(lienzo: Punto(1920, 1080))
    #expect(e.vecinaDelAire(1) == dos)
    #expect(e.vecinaDelAire(-1) == tres)
    e.alAire = tres
    #expect(e.vecinaDelAire(1) == 1)
}

@Test("los ajustes de video y las acciones nuevas se guardan y se leen; un proyecto de antes no trae video")
func videoCodable() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    m.nueva(.cuadro)
    m.capas[0].video = AjustesDeVideo(lista: ["a", "b"], alTerminar: .alAzar, velocidad: 2)
    let leido = try JSONDecoder().decode(Mapeo.self, from: JSONEncoder().encode(m))
    #expect(leido.capas[0].video == m.capas[0].video)
    m.capas[0].video = nil
    let viejo = try JSONDecoder().decode(Mapeo.self, from: JSONEncoder().encode(m))
    #expect(viejo.capas[0].video == nil)
    let acciones: [AccionMIDI] = [.escena(2), .escenaSiguiente, .ordenDeVideo(capa: 1, .adelantar),
                                  .ajusteDeCapa(capa: 1, .zoom), .mostrar(3), .modoFrio, .vistaPrevia]
    #expect(try JSONDecoder().decode([AccionMIDI].self, from: JSONEncoder().encode(acciones)) == acciones)
    #expect(!AccionMIDI.ajusteDeCapa(capa: 1, .matiz).esBoton && AccionMIDI.escena(1).esBoton)
}
