// Pruebas del audio para los shaders: la onda, el espectro, la envolvente de MadMapper y cómo se leen del encabezado.
import Foundation
import Testing
@testable import MapikoCore

private func senoidal(_ hz: Double, amplitud: Float = 1, n: Int = 4096, frecuencia: Double = 48000) -> [Float] {
    (0..<n).map { amplitud * Float(sin(2 * Double.pi * hz * Double($0) / frecuencia)) }
}

@Test("el espectro de una senoidal tiene su pico en la banda de su frecuencia, a todo volumen")
func espectroDeUnaSenoidal() {
    let a = CuadroDeAudio(muestras: senoidal(1000), frecuencia: 48000)
    let bandas = a.espectro(64)
    #expect(bandas.count == 64)
    let mayor = bandas.indices.max { bandas[$0] < bandas[$1] }!
    // La banda b va de 30·(16000/30)^(b/64) a la siguiente: 1 kHz cae en la 35.
    #expect(abs(mayor - 35) <= 1)
    #expect(bandas[mayor] > 0.95)
    // Lejos de 1 kHz casi no hay nada.
    #expect(bandas[5] < 0.4 && bandas[60] < 0.4)
}

@Test("más fuerte da más espectro, el silencio da cero, y la ganancia sube el nivel")
func volumenYGanancia() {
    let fuerte = CuadroDeAudio(muestras: senoidal(200), frecuencia: 48000).espectro(16).max()!
    let quedito = CuadroDeAudio(muestras: senoidal(200, amplitud: 0.01), frecuencia: 48000).espectro(16).max()!
    #expect(fuerte > quedito && quedito > 0)
    // 0.01 es -40 dB: de 0 a 1 entre -70 y 0 dB, queda en 30/70.
    #expect(abs(quedito - 30.0 / 70) < 0.03)
    let silencio = CuadroDeAudio(muestras: [Float](repeating: 0, count: 2048), frecuencia: 48000)
    #expect(silencio.espectro(16).allSatisfy { $0 == 0 } && silencio.nivel == 0)
    let subido = CuadroDeAudio(muestras: senoidal(200, amplitud: 0.01), frecuencia: 48000, ganancia: 10)
    #expect(subido.espectro(16).max()! > quedito)
    #expect(abs(CuadroDeAudio(muestras: senoidal(200), frecuencia: 48000).nivel - 0.7071) < 0.01)
    // Sin muestras todavía, el espectro sale en ceros y del tamaño pedido.
    #expect(CuadroDeAudio(muestras: [], frecuencia: 48000).espectro(8) == [Float](repeating: 0, count: 8))
}

@Test("la onda: las últimas muestras en orden, de -1 a 1, con silencio al principio si faltan")
func onda() {
    let a = CuadroDeAudio(muestras: [0.1, 0.2, 3, -4], frecuencia: 48000)
    #expect(a.onda(3) == [0.2, 1, -1])
    #expect(a.onda(6) == [0, 0, 0.1, 0.2, 1, -1])
}

@Test("la envolvente: ATTACK y RELEASE suavizan al subir y al bajar, DECAY hace caer el pico despacio")
func envolvente() {
    var e = Envolvente()
    #expect(e.paso([0, 0], dt: 0, ataque: 0, caida: 0, liberacion: 0.2) == [0, 0])
    // Sin ataque sube de golpe; con liberación baja a e^-1 en 0.2 s.
    #expect(e.paso([1, 1], dt: 0.1, ataque: 0, caida: 0, liberacion: 0.2) == [1, 1])
    let bajando = e.paso([0, 0], dt: 0.2, ataque: 0, caida: 0, liberacion: 0.2)
    #expect(abs(bajando[0] - Float(exp(-1.0))) < 1e-5)

    var p = Envolvente()
    _ = p.paso([0], dt: 0, ataque: 0, caida: 0.4, liberacion: 0)
    #expect(p.paso([1], dt: 0.1, ataque: 0, caida: 0.4, liberacion: 0) == [1])
    // El valor cae a 0 de golpe, pero el pico baja 1 en 0.4 s: 0.25 cada 0.1 s.
    #expect(abs(p.paso([0], dt: 0.1, ataque: 0, caida: 0.4, liberacion: 0)[0] - 0.75) < 1e-6)
    #expect(abs(p.paso([0], dt: 0.1, ataque: 0, caida: 0.4, liberacion: 0)[0] - 0.5) < 1e-6)

    var a = Envolvente()
    _ = a.paso([0], dt: 0, ataque: 0.2, caida: 0, liberacion: 0)
    #expect(abs(a.paso([1], dt: 0.2, ataque: 0.2, caida: 0, liberacion: 0)[0] - Float(1 - exp(-1.0))) < 1e-5)
}

@Test("las entradas de audio de un Material: tamaño, envolvente y el nombre_size de MadMapper")
func entradasDeAudio() throws {
    let fuente = """
    /*{
        "RESOURCE_TYPE": "Material For MadMapper",
        "INPUTS": [
            { "NAME": "espectro", "TYPE": "audioFFT", "SIZE": 16, "ATTACK": 0.1, "DECAY": 0.4, "RELEASE": 0.2 },
            { "NAME": "onda", "TYPE": "audio" },
            { "NAME": "onda_isf", "TYPE": "audio", "MAX": 128 },
        ]
    }*/
    vec4 materialColorForPixel(vec2 texCoord) {
        return vec4(IMG_NORM_PIXEL(espectro, vec2(texCoord.x, 0)).r + 1.0 / onda_size.x);
    }
    """
    let isf = try analizarISF(fuente)
    let e = try #require(isf.entradas.first { $0.nombre == "espectro" })
    #expect(e.tipo == .audiofft && e.muestras == 16 && e.ataque == 0.1 && e.caida == 0.4 && e.liberacion == 0.2)
    #expect(isf.entradas.first { $0.nombre == "onda" }?.muestras == nil)
    #expect(isf.entradas.first { $0.nombre == "onda_isf" }?.muestras == 128)
    #expect(try traducirISF(isf).fragmento.contains("#define onda_size _onda_imgSize"))
}
