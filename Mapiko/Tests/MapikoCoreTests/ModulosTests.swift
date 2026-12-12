// Pruebas de los módulos de la Fase 8: osciladores, tap tempo y reloj MIDI.
import Foundation
import Testing
@testable import MapikoCore

@Test("las formas de onda dan lo que deben a lo largo de una vuelta")
func formasDeOnda() {
    var o = Oscilador(id: 1, nombre: "o")
    o.periodo = 4  // una vuelta cada 4 tiempos
    func v(_ forma: FormaDeOnda, _ pulso: Double) -> Double {
        o.forma = forma
        return o.valor(pulso: pulso, segundos: 0)
    }
    #expect(abs(v(.seno, 0)) < 1e-9)
    #expect(abs(v(.seno, 2) - 1) < 1e-9)
    #expect(abs(v(.triangulo, 1) - 0.5) < 1e-9)
    #expect(abs(v(.triangulo, 3) - 0.5) < 1e-9)
    #expect(abs(v(.sierra, 3) - 0.75) < 1e-9)
    #expect(v(.cuadrada, 1) == 1 && v(.cuadrada, 3) == 0)
    // La vuelta se repite.
    #expect(abs(v(.sierra, 7) - v(.sierra, 3)) < 1e-9)

    // El azar es el mismo cada vez, va de 0 a 1 y empieza cada vuelta en su valor.
    let a = (0..<40).map { v(.azar, Double($0) * 0.37) }
    #expect(a == (0..<40).map { v(.azar, Double($0) * 0.37) })
    #expect(a.allSatisfy { $0 >= 0 && $0 <= 1 })
    #expect(abs(v(.azar, 4) - Oscilador.azar(1)) < 1e-9)

    // Fase, rango y segundos.
    o.forma = .sierra
    o.fase = 0.5
    #expect(abs(o.valor(pulso: 0, segundos: 0) - 0.5) < 1e-9)
    o.fase = 0
    (o.desde, o.hasta) = (0.2, 0.6)
    #expect(abs(o.valor(pulso: 2, segundos: 0) - 0.4) < 1e-9)
    o.alTempo = false
    o.periodo = 10
    #expect(abs(o.valor(pulso: 999, segundos: 5) - 0.4) < 1e-9)
}

@Test("el tap tempo promedia los últimos golpes y empieza de nuevo tras una pausa")
func tapTempo() {
    var tap = TapTempo()
    #expect(tap.golpe(10) == nil)
    #expect(tap.golpe(10.5) == 120)
    #expect(tap.golpe(11.0) == 120)
    #expect(tap.golpe(11.6) == 112.5)  // 1.6 s en 3 intervalos
    // Una pausa larga empieza a contar de nuevo.
    #expect(tap.golpe(20) == nil)
    #expect(tap.golpe(20.4) == 150)
}

@Test("el reloj MIDI da el tempo de sus pulsos y se reinicia si se detiene")
func relojMIDI() {
    var reloj = RelojMIDI()
    let porPulso = 60 / 128.0 / 24
    var ultimo: Double?
    for i in 0..<30 { ultimo = reloj.pulso(Double(i) * porPulso) }
    #expect(ultimo == 128)
    #expect(reloj.pulso(30 * porPulso + 1) == nil)

    #expect(tiempoMIDI(ump: 0x10F8_0000) == .pulso)
    #expect(tiempoMIDI(ump: 0x10FA_0000) == .inicio)
    #expect(tiempoMIDI(ump: 0x10FC_0000) == .parar)
    #expect(tiempoMIDI(ump: 0x2090_3C64) == nil)  // una nota
}

@Test("los osciladores y el tempo se guardan con el show; los shows viejos abren con 120")
func guardarModulos() throws {
    var show = Show()
    let id = show.nuevoOscilador()
    show.osciladores[0].destino = .opacidad(3)
    show.osciladores[0].forma = .triangulo
    show.tempo = 96
    show.asignar(MensajeMIDI(.nota, canal: 0, numero: 40), a: .tap)
    show.asignar(MensajeMIDI(.control, canal: 0, numero: 20), a: .tempo)
    show.asignar(MensajeMIDI(.nota, canal: 0, numero: 41), a: .oscilador(id))
    let otra = try JSONDecoder().decode(Show.self, from: JSONEncoder().encode(show))
    #expect(otra == show)
    #expect(otra.nuevoOscilador_siguiente() != id)

    let viejo = try JSONDecoder().decode(Show.self, from: Data("{}".utf8))
    #expect(viejo.tempo == 120 && viejo.osciladores.isEmpty)
    #expect(!AccionMIDI.tempo.esBoton && AccionMIDI.tap.esBoton)
}

private extension Show {
    /// El id que daría el próximo oscilador, sin cambiar el show.
    func nuevoOscilador_siguiente() -> Int {
        var copia = self
        return copia.nuevoOscilador()
    }
}

@Test("bajada: baja de arriba a abajo y vuelve a empezar arriba")
func formaBajada() {
    var o = Oscilador(id: 1, nombre: "a")
    o.forma = .bajada
    o.alTempo = false
    o.periodo = 2
    #expect(o.valor(pulso: 0, segundos: 0) == 1)
    #expect(abs(o.valor(pulso: 0, segundos: 1) - 0.5) < 1e-9)
    #expect(abs(o.valor(pulso: 0, segundos: 1.9) - 0.05) < 1e-9)
}

@Test("la perilla de velocidad: al tempo salta entre vueltas, en segundos va de 60 a 0.5")
func velocidadConPerilla() {
    var o = Oscilador(id: 1, nombre: "a")
    o.ponerVelocidad(0)
    #expect(o.periodo == 64)
    o.ponerVelocidad(1)
    #expect(o.periodo == 0.25)
    o.ponerVelocidad(0.5)
    #expect(o.periodo == 4)
    o.alTempo = false
    o.ponerVelocidad(0)
    #expect(o.periodo == 60)
    o.ponerVelocidad(1)
    #expect(o.periodo == 0.5)
}

@Test("el loop de un slider: se crea una vez y después se encuentra")
func loopDeSlider() {
    var show = Show()
    let destino = AccionMIDI.parametro(capa: 3, efecto: false, nombre: "pattern", componente: 0)
    let id = show.oscilador(para: destino, nombre: "Loop · pattern")
    #expect(show.oscilador(para: destino, nombre: "otro") == id)
    #expect(show.osciladores.count == 1)
    #expect(show.osciladores[0].forma == .triangulo && show.osciladores[0].destino == destino)
    #expect(show.osciladores[0].nombre == "Loop · pattern")
}
