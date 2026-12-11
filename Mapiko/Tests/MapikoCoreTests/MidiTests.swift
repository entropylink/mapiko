// Pruebas del MIDI de la Fase 8: asignaciones por controlador y perillas que mueven entradas de shaders.
import Foundation
import Testing
@testable import MapikoCore

@Test("una asignación con aparato solo cuenta lo de ese controlador; sin aparato, de cualquiera")
func midiPorAparato() {
    let perilla = MensajeMIDI(.control, canal: 0, numero: 70)
    var show = Show()
    show.asignar(perilla, aparato: "Oxygen Pro Mini", a: .opacidad(1))
    show.asignar(perilla, a: .opacidad(2))
    // El mismo control de otro aparato (o de cualquiera) es otra asignación: no reemplaza.
    #expect(show.midi.count == 2)
    var d = DespachadorMIDI()
    let oxygen = d.acciones(EventoMIDI(perilla, valor: 127, aparato: "Oxygen Pro Mini"), show.midi).map(\.accion)
    let otro = d.acciones(EventoMIDI(perilla, valor: 127, aparato: "Launchpad"), show.midi).map(\.accion)
    #expect(oxygen == [.opacidad(1), .opacidad(2)])
    #expect(otro == [.opacidad(2)])

    // Un botón se dispara al apretarlo en cada aparato por separado.
    let pad = MensajeMIDI(.nota, canal: 9, numero: 36)
    show.asignar(pad, a: .reproducir)
    #expect(d.acciones(EventoMIDI(pad, valor: 100, aparato: "A"), show.midi).map(\.accion) == [.reproducir])
    #expect(d.acciones(EventoMIDI(pad, valor: 100, aparato: "B"), show.midi).map(\.accion) == [.reproducir])
    #expect(d.acciones(EventoMIDI(pad, valor: 90, aparato: "A"), show.midi).isEmpty)

    // Asignar la misma acción a otro control le quita el anterior.
    show.asignar(MensajeMIDI(.nota, canal: 9, numero: 37), a: .reproducir)
    #expect(show.midi.filter { $0.accion == .reproducir }.map(\.mensaje.numero) == [37])
}

@Test("una perilla mueve una entrada de shader dentro de su mínimo y su máximo")
func perillaEnShader() throws {
    let isf = try analizarISF("""
    /*{ "INPUTS": [
      { "NAME": "vel", "TYPE": "float", "MIN": -2, "MAX": 6, "DEFAULT": 1 },
      { "NAME": "n", "TYPE": "int", "MIN": 0, "MAX": 10 },
      { "NAME": "modo", "TYPE": "long", "VALUES": [0, 5, 9], "LABELS": ["a", "b", "c"] },
      { "NAME": "on", "TYPE": "bool" },
      { "NAME": "centro", "TYPE": "point2D", "MIN": [0, 0], "MAX": [1920, 1080] },
      { "NAME": "tinte", "TYPE": "color", "DEFAULT": [1, 0, 0, 1] },
      { "NAME": "pum", "TYPE": "event" }
    ] }*/
    void main() { gl_FragColor = vec4(0.0); }
    """)
    func e(_ n: String) throws -> EntradaISF { try #require(isf.entradas.first { $0.nombre == n }) }
    #expect(valorMIDI(0.5, para: try e("vel"), componente: 0, actual: []) == [2])
    #expect(valorMIDI(0.26, para: try e("n"), componente: 0, actual: []) == [3])
    #expect(valorMIDI(0.5, para: try e("modo"), componente: 0, actual: []) == [5])
    #expect(valorMIDI(1, para: try e("modo"), componente: 0, actual: []) == [9])
    #expect(valorMIDI(0.7, para: try e("on"), componente: 0, actual: []) == [1])
    #expect(valorMIDI(0.5, para: try e("centro"), componente: 1, actual: [100, 0]) == [100, 540])
    // En un color se mueve solo el componente asignado; sin valor guardado, parte del de por defecto.
    #expect(valorMIDI(0.5, para: try e("tinte"), componente: 2, actual: []) == [1, 0, 0.5, 1])
    #expect(valorMIDI(1, para: try e("pum"), componente: 0, actual: []) == nil)
}

@Test("las asignaciones guardadas antes de la Fase 8 se abren sin aparato")
func midiViejo() throws {
    let json = #"{"mensaje":{"tipo":"nota","canal":0,"numero":36},"accion":{"go":{}}}"#
    let a = try JSONDecoder().decode(AsignacionMIDI.self, from: Data(json.utf8))
    #expect(a.aparato == nil && a.accion == .go)
    let nueva = AsignacionMIDI(mensaje: a.mensaje, accion: .parametro(capa: 2, efecto: true, nombre: "x", componente: 1), aparato: "Oxygen")
    #expect(try JSONDecoder().decode(AsignacionMIDI.self, from: JSONEncoder().encode(nueva)) == nueva)
}
