// Pruebas de la Fase 4: la revisión de videos al importarlos, la mezcla y la opacidad, y los generadores.
import Foundation
import Testing
import MapikoCore

@Test("un video H.264 o HEVC de hasta 4K a 60 cuadros no lleva avisos")
func videoBueno() {
    #expect(revisarVideo(codec: "avc1", ancho: 1920, alto: 1080, cuadros: 30).isEmpty)
    #expect(revisarVideo(codec: "hvc1", ancho: 3840, alto: 2160, cuadros: 59.94).isEmpty)
    #expect(revisarVideo(codec: "hev1", ancho: 2160, alto: 3840, cuadros: 60).isEmpty)
}

@Test("HAP, lo que no se abre y lo rápido no se arreglan convirtiendo; ProRes y lo grande sí")
func videoConAvisos() {
    #expect(revisarVideo(codec: "Hap1", ancho: 1920, alto: 1080, cuadros: 30) == [.hap])
    #expect(revisarVideo(codec: "HapY", ancho: 8000, alto: 8000, cuadros: 120) == [.hap])
    #expect(revisarVideo(codec: "Hap5", ancho: 1920, alto: 1080, cuadros: 30, legible: false) == [.hap])
    #expect(revisarVideo(codec: nil, ancho: 0, alto: 0, cuadros: 0) == [.noSeAbre])
    #expect(revisarVideo(codec: "avc1", ancho: 1920, alto: 1080, cuadros: 30, legible: false) == [.noSeAbre])
    #expect(![AvisoDeVideo.hap, .noSeAbre].contains { $0.seArreglaConvirtiendo })

    let pesado = revisarVideo(codec: "apcn", ancho: 5120, alto: 2880, cuadros: 120)
    #expect(pesado == [.prores, .muyGrande(ancho: 5120, alto: 2880), .muchosCuadros(120)])
    #expect(pesado.map(\.seArreglaConvirtiendo) == [true, true, false])
    #expect(revisarVideo(codec: "mp4v", ancho: 640, alto: 480, cuadros: 25) == [.codecRaro("mp4v")])
    #expect(pesado.allSatisfy { !$0.texto.isEmpty })
}

@Test("la opacidad, la mezcla y los generadores se guardan, y un proyecto viejo abre con opacidad 1 y mezcla normal")
func mezclaYGeneradores() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro, contenido: .generador(.ondas))
    var c = try #require(m.capa(id))
    #expect(c.opacidad == 1 && c.mezcla == .normal)
    c.opacidad = 0.4
    c.mezcla = .suma
    #expect(try JSONDecoder().decode(CapaDeMapeo.self, from: JSONEncoder().encode(c)) == c)

    var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(c)) as? [String: Any])
    json["opacidad"] = nil
    json["mezcla"] = nil
    let viejo = try JSONDecoder().decode(CapaDeMapeo.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(viejo.opacidad == 1 && viejo.mezcla == .normal && viejo.contenido == .generador(.ondas))
    #expect(Generador.allCases.count == 6 && Mezcla.allCases.count == 6)
}

@Test("una máscara de contenido tapa con lo negro, deja pasar lo blanco, en gris o en color, y se invierte")
func mascaraDeContenido() throws {
    let negro = pasoDeMascara([0, 0, 0], deColor: false, invertida: false)
    let blanco = pasoDeMascara([1, 1, 1], deColor: false, invertida: false)
    #expect(negro == [0, 0, 0] && blanco == [1, 1, 1])
    // El negro y el blanco de un video comprimido también tapan y dejan pasar del todo.
    #expect(pasoDeMascara([0.015, 0.01, 0.02], deColor: false, invertida: false) == [0, 0, 0])
    #expect(pasoDeMascara([0.985, 0.99, 0.98], deColor: false, invertida: false) == [1, 1, 1])
    // En gris, el rojo puro deja pasar lo mismo en los tres canales; en color, solo el rojo.
    let gris = pasoDeMascara([1, 0, 0], deColor: false, invertida: false)
    #expect(gris[0] == gris[1] && gris[1] == gris[2] && gris[0] > 0.19 && gris[0] < 0.21)
    #expect(pasoDeMascara([1, 0, 0], deColor: true, invertida: false) == [1, 0, 0])
    #expect(pasoDeMascara([0, 0, 0], deColor: false, invertida: true) == [1, 1, 1])
    #expect(pasoDeMascara([1, 0, 0], deColor: true, invertida: true) == [0, 1, 1])
    // Un gris medio deja pasar la mitad.
    #expect(abs(pasoDeMascara([0.5, 0.5, 0.5], deColor: false, invertida: false)[0] - 0.5) < 1e-9)
    #expect(Mezcla.mascara.esMascara && Mezcla.mascaraDeColor.esMascara && !Mezcla.multiplicar.esMascara)

    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro, contenido: .video("humo.mp4"))
    var c = try #require(m.capa(id))
    c.mezcla = .mascaraDeColor
    c.invertida = true
    #expect(try JSONDecoder().decode(CapaDeMapeo.self, from: JSONEncoder().encode(c)) == c)
}

@Test("un shader con sus valores y su efecto se guarda, y un proyecto viejo abre sin ellos")
func shaderYEfecto() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro, contenido: .shader("shaders/rayas/rayas.fs"))
    var c = try #require(m.capa(id))
    c.parametros = ["ancho": [0.3], "colorA": [1, 0, 0, 1]]
    c.agregarEfecto("shaders/caleidoscopio/caleidoscopio.fs")
    c.parametrosDelEfecto = ["lados": [8]]
    #expect(try JSONDecoder().decode(CapaDeMapeo.self, from: JSONEncoder().encode(c)) == c)

    var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(c)) as? [String: Any])
    for k in ["parametros", "efectos", "parametrosDelEfecto"] { json[k] = nil }
    let viejo = try JSONDecoder().decode(CapaDeMapeo.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(viejo.parametros.isEmpty && viejo.efectos.isEmpty && viejo.parametrosDelEfecto.isEmpty)
    #expect(viejo.contenido == .shader("shaders/rayas/rayas.fs"))
}

@Test("varios efectos: un proyecto o un cue de antes abre con su efecto, cada uno lleva sus valores y quitar uno no toca a los otros")
func variosEfectos() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let nueva = m.nueva(.cuadro, contenido: .shader("a.fs"))
    var c = try #require(m.capa(nueva))
    // Un proyecto de antes: "efecto" con su ruta.
    var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(c)) as? [String: Any])
    json["efectos"] = nil
    json["efecto"] = "fx/Glitch.fs"
    json["parametrosDelEfecto"] = ["cantidad": [0.5]]
    let viejo = try JSONDecoder().decode(CapaDeMapeo.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(viejo.efectos == [EfectoDeCapa(id: 0, ruta: "fx/Glitch.fs")])
    #expect(viejo.ajustes(de: viejo.efectos[0]).parametros == ["cantidad": [0.5]])
    var cue = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(EstadoDeCapa(viejo))) as? [String: Any])
    cue["efectos"] = nil
    cue["efecto"] = "fx/Glitch.fs"
    #expect(try JSONDecoder().decode(EstadoDeCapa.self, from: JSONSerialization.data(withJSONObject: cue)).efectos == viejo.efectos)

    c = viejo
    let b = c.agregarEfecto("fx/Mirror.fs")
    let d = c.agregarEfecto("fx/Glitch.fs")
    #expect(b.id == 1 && d.id == 2 && b.clave("zoom") == "1·zoom")
    c.parametrosDelEfecto[b.clave("zoom")] = [2]
    c.parametrosDelEfecto[d.clave("cantidad")] = [0.9]
    c.enlacesDeAudioDelEfecto[d.clave("cantidad")] = .kick
    #expect(c.ajustes(de: b).parametros == ["zoom": [2]])
    #expect(c.ajustes(de: d).parametros == ["cantidad": [0.9]] && c.ajustes(de: d).enlaces == ["cantidad": .kick])
    #expect(c.ajustes(de: c.efectos[0]).parametros == ["cantidad": [0.5]])
    c.moverEfecto(d.id, -1)
    #expect(c.efectos.map(\.id) == [0, 2, 1])
    c.quitarEfecto(0)
    #expect(c.efectos.map(\.id) == [2, 1] && c.parametrosDelEfecto["cantidad"] == nil && c.parametrosDelEfecto["2·cantidad"] == [0.9])
    c.cambiarEfecto(2, a: "fx/Blur.fs")
    #expect(c.parametrosDelEfecto["2·cantidad"] == nil && c.enlacesDeAudioDelEfecto.isEmpty)
    #expect(try JSONDecoder().decode(CapaDeMapeo.self, from: JSONEncoder().encode(c)) == c)
    // El sonido por nombre y el papel de un slider ven el nombre sin el id del efecto.
    #expect(senalAutomatica(paraEntrada: "3·kick") == .kick)
}
