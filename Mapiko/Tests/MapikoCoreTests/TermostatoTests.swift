import XCTest
@testable import MapikoCore

final class TermostatoTests: XCTestCase {
    func testNormalNoCambiaNada() {
        var t = Termostato()
        for s in stride(from: 0.0, to: 20000, by: 5) { t.actualizar(.normal, ahora: s) }
        XCTAssertEqual(t.paso, 0)
        XCTAssertEqual(t.ritmo(frio: false).salida, 60)
        XCTAssertEqual(t.ritmo(frio: true).salida, 30)
    }

    func testTibioBajaPeroElProyectorSigueA60() {
        var t = Termostato()
        t.actualizar(.normal, ahora: 0)
        t.actualizar(.tibio, ahora: 100)
        XCTAssertEqual(t.paso, 1)
        for s in stride(from: 105.0, to: 10000, by: 5) { t.actualizar(.tibio, ahora: s) }
        XCTAssertEqual(t.paso, 2)
        XCTAssertEqual(t.ritmo(frio: false).salida, 60)
        XCTAssertEqual(t.ritmo(frio: false).shaders, 30)
    }

    func testSerioDetieneLaVistaPreviaYSeRecuperaDeAUno() {
        var t = Termostato()
        t.actualizar(.normal, ahora: 0)
        t.actualizar(.serio, ahora: 10)
        XCTAssertEqual(t.paso, 4)
        XCTAssertEqual(t.ritmo(frio: false).vista, 0)
        t.actualizar(.normal, ahora: 60)
        XCTAssertEqual(t.paso, 4, "al enfriarse no brinca de golpe")
        for s in stride(from: 65.0, through: 361, by: 1) { t.actualizar(.normal, ahora: s) }
        XCTAssertEqual(t.paso, 3)
        for s in stride(from: 362.0, through: 3000, by: 1) { t.actualizar(.normal, ahora: s) }
        XCTAssertEqual(t.paso, 0)
    }

    /// Un iPad de mentiras: se calienta con lo que gasta y se enfría solo. Seis horas con un shader pesado que
    /// siempre usa todo su presupuesto: nunca debe llegar a serio, ni quedarse brincando de un paso a otro.
    func testSeisHorasSinLlegarASerio() {
        var t = Termostato()
        var grados = 25.0, serio = 0, cambios = 0
        for s in 0..<(6 * 3600) {
            let r = t.ritmo(frio: false)
            let watts = 3.5 + 11 * r.presupuesto + Double(r.vista) * 0.01
            grados += (watts * 2.2 - (grados - 25)) / 1500
            let c: Termostato.Calor = grados > 43 ? .serio : grados > 38 ? .tibio : .normal
            if c >= .serio { serio += 1 }
            let antes = t.paso
            t.actualizar(c, ahora: Double(s))
            if t.paso != antes { cambios += 1 }
        }
        XCTAssertEqual(serio, 0)
        XCTAssertLessThan(cambios, 40)
    }

    func testLoEncimadoCuentaUnaVez() {
        var m = MedidorDeOcupacion()
        var r: Double?
        for k in 0..<60 {
            let t = 10 + Double(k) / 60
            for d in [0, 0.001] {
                if let x = m.anotar(de: t + d, a: t + d + 0.004) { r = x }
            }
        }
        XCTAssertEqual(r ?? 0, 0.3, accuracy: 0.03)
        // Diez segundos sin shaders no cuentan como diez segundos de GPU libre.
        XCTAssertNil(m.anotar(de: 30, a: 30.004))
    }
}
