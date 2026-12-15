// Pruebas de renombrar archivos del show y del Heat Saver.
import Foundation
import Testing
@testable import MapikoCore

@Test("renombrar un video lo cambia en el contenido, la playlist y las pistas, pero no en los nombres de las superficies")
func renombrarVideo() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let a = m.nueva(.cuadro, contenido: .video("humo.mp4"))
    let b = m.nueva(.cuadro, contenido: .imagen("fondo.png"))
    m.capas[0].video = AjustesDeVideo(lista: ["humo.mp4", "agua.mp4"])
    m.capas[1].nombre = "humo.mp4"
    m.capas[1].parametros = ["humo.mp4": [0.5]]
    let r = renombrarArchivo(m, de: "humo.mp4", a: "niebla.mp4")
    #expect(r.capa(a)?.contenido == .video("niebla.mp4"))
    #expect(r.capa(a)?.video?.lista == ["niebla.mp4", "agua.mp4"])
    #expect(r.capa(b)?.contenido == .imagen("fondo.png"))
    // Lo que nombró la persona se queda, aunque se llame igual que el archivo.
    #expect(r.capa(b)?.nombre == "humo.mp4" && r.capa(b)?.parametros["humo.mp4"] == [0.5])

    let pista = PistaDeAudio(id: 1, archivo: "rola.mp3", inicio: 0, duracion: 10)
    #expect(renombrarArchivo(pista, de: "rola.mp3", a: "tema.mp3").archivo == "tema.mp3")
    // Sin nada que cambiar, sale igual.
    #expect(renombrarArchivo(m, de: "nada.mp4", a: "otro.mp4") == m)
}

@Test("renombrar el .fs de un shader cambia su ruta como contenido, como efecto y en un cue")
func renombrarShader() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let a = m.nueva(.cuadro, contenido: .shader("shaders/rayas/rayas.fs"))
    m.capas[0].efectos = [EfectoDeCapa(id: 0, ruta: "shaders/rayas/rayas.fs"), EfectoDeCapa(id: 1, ruta: "shaders/blur/blur.fs")]
    m.capas[0].parametros = ["speed": [2]]
    let r = renombrarArchivo(m, de: "shaders/rayas/rayas.fs", a: "shaders/rayas/Franjas.fs")
    #expect(r.capa(a)?.contenido == .shader("shaders/rayas/Franjas.fs"))
    #expect(r.capa(a)?.efectos.map(\.ruta) == ["shaders/rayas/Franjas.fs", "shaders/blur/blur.fs"])
    #expect(r.capa(a)?.parametros == ["speed": [2]])

    let cue = EstadoDeCapa(m.capas[0])
    #expect(renombrarArchivo(cue, de: "shaders/rayas/rayas.fs", a: "shaders/rayas/Franjas.fs").contenido == .shader("shaders/rayas/Franjas.fs"))
}

@Test("renombrar una pintura no toca una superficie que se llame igual")
func renombrarPintura() {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let a = m.nueva(.cuadro, contenido: .pintura("Paint 1"))
    m.capas[0].nombre = "Paint 1"
    let r = renombrarArchivo(m, de: "Paint 1", a: "Flores")
    #expect(r.capa(a)?.contenido == .pintura("Flores") && r.capa(a)?.nombre == "Paint 1")
}

@Test("nombres de archivo válidos, y el Heat Saver quita de 1/8 a 1/64 del trabajo y se guarda")
func nombresYAhorro() throws {
    #expect(nombreDeArchivoValido("Mi video") && !nombreDeArchivoValido("  ") && !nombreDeArchivoValido("a/b")
            && !nombreDeArchivoValido(".oculto"))
    #expect(abs(Ahorro.ligero.trabajo - 1.0 / 8) < 1e-12)
    #expect(abs(Ahorro.fuerte.trabajo - 1.0 / 27) < 1e-12)
    #expect(abs(Ahorro.maximo.trabajo - 1.0 / 64) < 1e-12)
    var m = Mapeo(lienzo: Punto(1920, 1080))
    m.nueva(.cuadro, contenido: .shader("shaders/x/x.fs"))
    var c = m.capas[0]
    #expect(c.ahorro == nil)
    c.ahorro = .fuerte
    #expect(try JSONDecoder().decode(CapaDeMapeo.self, from: JSONEncoder().encode(c)) == c)
}
