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
    #expect(Generador.allCases.count == 6 && Mezcla.allCases.count == 4)
}

@Test("un shader con sus valores y su efecto se guarda, y un proyecto viejo abre sin ellos")
func shaderYEfecto() throws {
    var m = Mapeo(lienzo: Punto(1920, 1080))
    let id = m.nueva(.cuadro, contenido: .shader("shaders/rayas/rayas.fs"))
    var c = try #require(m.capa(id))
    c.parametros = ["ancho": [0.3], "colorA": [1, 0, 0, 1]]
    c.efecto = "shaders/caleidoscopio/caleidoscopio.fs"
    c.parametrosDelEfecto = ["lados": [8]]
    #expect(try JSONDecoder().decode(CapaDeMapeo.self, from: JSONEncoder().encode(c)) == c)

    var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(c)) as? [String: Any])
    for k in ["parametros", "efecto", "parametrosDelEfecto"] { json[k] = nil }
    let viejo = try JSONDecoder().decode(CapaDeMapeo.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(viejo.parametros.isEmpty && viejo.efecto == nil && viejo.parametrosDelEfecto.isEmpty)
    #expect(viejo.contenido == .shader("shaders/rayas/rayas.fs"))
}
