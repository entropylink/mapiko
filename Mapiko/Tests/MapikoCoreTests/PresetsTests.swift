// Pruebas de los presets de movimiento: qué papel le toca a cada slider y qué pone cada preset.
import Foundation
import Testing
@testable import MapikoCore

private func entrada(_ nombre: String, _ etiqueta: String? = nil, min: Double = 0, max: Double = 1) -> EntradaISF {
    let json = """
    /*{"INPUTS":[{"NAME":"\(nombre)","TYPE":"float","MIN":\(min),"MAX":\(max),"DEFAULT":\(min)\(etiqueta.map { ",\"LABEL\":\"\($0)\"" } ?? "")}]}*/
    void main(){}
    """
    return try! analizarISF(json).entradas[0]
}

@Test("cada slider recibe el papel que le queda por su nombre y su grupo")
func papeles() {
    #expect(papel(de: entrada("mat_zoom", "Vista/Zoom")) == .pulso)
    #expect(papel(de: entrada("mat_tono", "Color/Tono")) == .color)
    #expect(papel(de: entrada("mat_giro", "Vista/Giro")) == .movimiento)
    #expect(papel(de: entrada("mat_chispas", "Efecto/Chispas")) == .detalle)
    #expect(papel(de: entrada("mat_turbulencia", "Forma/Turbulencia")) == .forma)
    #expect(papel(de: entrada("glowAmount")) == .pulso)
    #expect(papel(de: entrada("mat_cuernos", "Figura/Cuernos")) == .otro)
    // Lo que no se toca: maestros, respuestas de audio, posición, los que cambian de figura, y los que ya
    // siguen solos a una señal.
    #expect(papel(de: entrada("mat_intensity", "Master/Intensidad")) == nil)
    #expect(papel(de: entrada("mat_blackout", "Master/Blackout")) == nil)
    #expect(papel(de: entrada("mat_r_kick", "Respuesta/Kick")) == nil)
    #expect(papel(de: entrada("mat_x", "Posicion/X")) == nil)
    #expect(papel(de: entrada("mat_lados", "Figura/Lados")) == nil)
    #expect(papel(de: entrada("mat_loop_seconds", "Segundos por loop")) == nil)
    #expect(papel(de: entrada("mat_kick")) == nil)
}

@Test("Smart Mix: kick al tamaño, hats al detalle, melodía al color, nada a los maestros")
func mezcla() {
    let es = [entrada("mat_zoom", "Vista/Zoom"), entrada("mat_chispas", "Efecto/Chispas"), entrada("mat_tono", "Color/Tono"),
              entrada("mat_intensity", "Master/Intensidad")]
    let a = PresetDeFabrica.mezcla.ajustes(entradas: es, valores: [:])
    #expect(a["mat_zoom"]?.senal == .kick)
    #expect(a["mat_chispas"]?.senal == .hats)
    #expect(a["mat_tono"]?.senal == .melodia)
    #expect(a["mat_intensity"] == nil)
    // Nunca a todo lo que da: la música lo lleva una parte del camino, con subida y bajada.
    #expect((a["mat_zoom"]?.respuesta?.profundidad ?? 1) < 1)
}

@Test("Smooth Random cambia con la semilla, es suave y siempre da un sonido")
func suaveAlAzar() {
    let es = (0..<8).map { entrada("mat_cosa\($0)", "Forma/Cosa \($0)") }
    let a = PresetDeFabrica.suaveAlAzar.ajustes(entradas: es, valores: [:], semilla: 1)
    let b = PresetDeFabrica.suaveAlAzar.ajustes(entradas: es, valores: [:], semilla: 2)
    #expect(a == PresetDeFabrica.suaveAlAzar.ajustes(entradas: es, valores: [:], semilla: 1))
    #expect(a != b)
    #expect(a.values.allSatisfy { $0.senal != nil && ($0.respuesta?.subida ?? 0) >= 0.2 && ($0.respuesta?.bajada ?? 0) >= 0.8 })
}

@Test("Breathe: loops alrededor de donde está cada slider, sin música, desfasados")
func respirar() {
    let es = [entrada("mat_zoom", "Vista/Zoom", min: 0, max: 2), entrada("mat_onda", "Forma/Onda")]
    let a = PresetDeFabrica.respirar.ajustes(entradas: es, valores: ["mat_zoom": [1]])
    let z = a["mat_zoom"]?.loop
    #expect(a["mat_zoom"]?.senal == nil)
    #expect(abs((z?.desde ?? 0) - 0.35) < 1e-9 && abs((z?.hasta ?? 0) - 0.65) < 1e-9)
    #expect(a["mat_onda"]?.loop?.fase != z?.fase)
}

@Test("una respuesta guardada antes de la profundidad abre con profundidad 1")
func respuestaVieja() throws {
    let r = try JSONDecoder().decode(Respuesta.self, from: Data(#"{"subida":0.1,"bajada":0.5}"#.utf8))
    #expect(r == Respuesta(subida: 0.1, bajada: 0.5, profundidad: 1))
}

@Test("la profundidad limita cuánto lleva la música al slider")
func profundidadDeAudio() {
    let e = entrada("pattern", max: 10)
    var v: [String: [Double]] = ["pattern": [2]]
    aplicarAudio(&v, entradas: [e], enlaces: ["pattern": .kick], senales: [.kick: 1], respuestas: ["pattern": Respuesta(profundidad: 0.5)])
    let sinLimite = { () -> Double in
        var w: [String: [Double]] = ["pattern": [2]]
        aplicarAudio(&w, entradas: [e], enlaces: ["pattern": .kick], senales: [.kick: 1])
        return w["pattern"]![0]
    }()
    #expect(v["pattern"]![0] > 2 && v["pattern"]![0] < sinLimite)
}

@Test("valores al azar de un efecto: cerca del defecto, dentro del rango, sin tocar Mix ni lo que descansa en 0")
func valoresDeEfectoAlAzar() {
    var zoom = entrada("zoom", "Zoom", min: 0, max: 2)
    zoom.defecto = [1]
    var destello = entrada("destello", "Flash")
    destello.defecto = [0]
    var mezcla = entrada("mezcla", "Master/Mix")
    mezcla.defecto = [1]
    var modo = EntradaISF(nombre: "modo", tipo: .long)
    modo.valores = [0, 1, 2]
    var fuente = modo
    fuente.nombre = "fuente"
    fuente.comoDefine = true
    let es = [zoom, destello, mezcla, modo, fuente]
    var distintos = Set<Double>()
    for semilla in UInt64(0)..<20 {
        let v = valoresAlAzar(es, semilla: semilla)
        let z = v["zoom"]?.first ?? -1
        #expect(z >= 0.5 && z <= 1.5)
        distintos.insert(z)
        #expect(v["destello"] == nil && v["mezcla"] == nil && v["fuente"] == nil)
        #expect([0, 1, 2].contains(v["modo"]?.first ?? -1))
    }
    #expect(distintos.count > 10)
}
