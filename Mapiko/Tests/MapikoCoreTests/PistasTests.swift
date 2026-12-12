// Pruebas del análisis en vivo por instrumento (Pistas.swift) con audio sintético: una batería con kick, snare
// y hats en lugares conocidos, y una nota que entra y sale.
import Foundation
import Testing
import MapikoCore

private let sr = 48000.0

/// Ruido determinista, de -1 a 1.
private struct Ruido {
    var s: UInt64 = 0x2545F4914F6CDD1D
    mutating func siguiente() -> Float {
        s = s &* 6364136223846793005 &+ 1442695040888963407
        return Float(Int64(bitPattern: s >> 1) % 2_000_001) / 1_000_000 - 1
    }
}

/// Una batería de 2 s por compás: kick en 0 y 1, snare en 0.5 y 1.5, hats en los cuartos de en medio.
private func bateria(segundos: Double) -> (muestras: [Float], kicks: [Double], snares: [Double], hats: [Double]) {
    let n = Int(segundos * sr)
    var x = [Float](repeating: 0, count: n)
    var ruido = Ruido()
    var kicks: [Double] = [], snares: [Double] = [], hats: [Double] = []
    var t0 = 0.0
    while t0 + 2 <= segundos {
        kicks += [t0, t0 + 1]
        snares += [t0 + 0.5, t0 + 1.5]
        hats += [t0 + 0.25, t0 + 0.75, t0 + 1.25, t0 + 1.75]
        t0 += 2
    }
    for k in kicks {
        for i in 0..<Int(0.3 * sr) where Int(k * sr) + i < n {
            let t = Double(i) / sr
            x[Int(k * sr) + i] += Float(0.8 * sin(2 * .pi * 55 * t) * exp(-t / 0.08))
        }
    }
    for s in snares {
        for i in 0..<Int(0.25 * sr) where Int(s * sr) + i < n {
            let t = Double(i) / sr
            let e = exp(-t / 0.07)
            x[Int(s * sr) + i] += Float(0.4 * sin(2 * .pi * 220 * t) * e) + 0.35 * ruido.siguiente() * Float(e)
        }
    }
    // Hats: ruido que se queda solo con lo agudo (la diferencia entre muestras seguidas, dos veces).
    for h in hats {
        var (a, b) = (Float(0), Float(0))
        for i in 0..<Int(0.06 * sr) where Int(h * sr) + i < n {
            let r = ruido.siguiente()
            let agudo = r - 2 * a + b
            (b, a) = (a, r)
            x[Int(h * sr) + i] += 0.12 * agudo * Float(exp(-Double(i) / sr / 0.015))
        }
    }
    return (x, kicks, snares, hats)
}

/// Pasa el audio por el analizador en bloques de 1024 (como el tap del iPad) y guarda cada señal por bloque.
private func analizar(_ x: [Float]) -> [(t: Double, v: [Senal: Double])] {
    var a = AnalizadorDePistas()
    var out: [(Double, [Senal: Double])] = []
    for i in stride(from: 0, to: x.count, by: 1024) {
        a.procesar(Array(x[i..<min(i + 1024, x.count)]), frecuencia: sr)
        out.append((Double(min(i + 1024, x.count)) / sr, Senal.allCases.reduce(into: [:]) { $0[$1] = a.valor($1) }))
    }
    return out
}

/// El valor más alto de la señal en los 120 ms que siguen a cada golpe, en promedio, después de los primeros 4 s.
private func respuesta(_ r: [(t: Double, v: [Senal: Double])], _ s: Senal, en golpes: [Double]) -> Double {
    let usados = golpes.filter { $0 >= 4 }
    let picos = usados.map { g in r.filter { $0.t > g && $0.t <= g + 0.12 }.map { $0.v[s] ?? 0 }.max() ?? 0 }
    return picos.reduce(0, +) / Double(max(picos.count, 1))
}

@Test("cada golpe de la batería mueve su señal y casi no las otras")
func golpesPorInstrumento() {
    let b = bateria(segundos: 16)
    let r = analizar(b.muestras)
    let kick = (respuesta(r, .kick, en: b.kicks), respuesta(r, .kick, en: b.snares), respuesta(r, .kick, en: b.hats))
    let snare = (respuesta(r, .snare, en: b.snares), respuesta(r, .snare, en: b.kicks), respuesta(r, .snare, en: b.hats))
    let hats = (respuesta(r, .hats, en: b.hats), respuesta(r, .hats, en: b.kicks), respuesta(r, .hats, en: b.snares))
    #expect(kick.0 > 0.6, "kick en sus golpes: \(kick)")
    #expect(kick.0 > 2.5 * max(kick.1, kick.2), "kick: \(kick)")
    #expect(snare.0 > 0.5, "snare en sus golpes: \(snare)")
    #expect(snare.0 > 2 * max(snare.1, snare.2), "snare: \(snare)")
    #expect(hats.0 > 0.5, "hats en sus golpes: \(hats)")
    #expect(hats.0 > 2 * max(hats.1, hats.2), "hats: \(hats)")
}

@Test("una nota sostenida sube la melodía; los golpes solos no")
func melodia() {
    let b = bateria(segundos: 16)
    var x = b.muestras
    // La nota (440 Hz con un armónico) suena de 6 a 10 s y de 12 a 16 s.
    for i in x.indices {
        let t = Double(i) / sr
        if (6..<10).contains(t) || (12..<16).contains(t) {
            x[i] += Float(0.15 * sin(2 * .pi * 440 * t) + 0.05 * sin(2 * .pi * 880 * t))
        }
    }
    let r = analizar(x)
    func promedio(_ a: Double, _ b: Double) -> Double {
        let v = r.filter { $0.t >= a && $0.t < b }.map { $0.v[.melodia] ?? 0 }
        return v.reduce(0, +) / Double(max(v.count, 1))
    }
    let con = (promedio(7, 10) + promedio(13, 16)) / 2, sin = promedio(10.6, 12)
    #expect(con > 0.5, "melodía con nota: \(con)")
    #expect(con > 2 * sin, "melodía con nota \(con), sin nota \(sin)")
}

@Test("en silencio todo está en cero")
func silencio() {
    let r = analizar([Float](repeating: 0, count: Int(4 * sr)))
    for s in Senal.allCases { #expect((r.last?.v[s] ?? 0) == 0) }
}

@Test("las entradas que se llaman como una señal se mueven solas con ella")
func nombres() {
    #expect(senalAutomatica(paraEntrada: "mat_kick") == .kick)
    #expect(senalAutomatica(paraEntrada: "Snare") == .snare)
    #expect(senalAutomatica(paraEntrada: "mat_bajo") == .bajo)
    #expect(senalAutomatica(paraEntrada: "bass") == .bajo)
    #expect(senalAutomatica(paraEntrada: "mat_melodia") == .melodia)
    #expect(senalAutomatica(paraEntrada: "melody") == .melodia)
    #expect(senalAutomatica(paraEntrada: "mat_r_kick") == nil)
    #expect(senalAutomatica(paraEntrada: "speed") == nil)
    #expect(abs(modular(base: 0.2, maximo: 1, senal: 0.5) - 0.6) < 1e-9)
    #expect(modular(base: 0, maximo: 2, senal: 3) == 2)
}

@Test("el audio mueve las entradas enlazadas y las que se llaman como una señal, desde el valor del deslizador")
func aplicar() throws {
    let fuente = """
    /*{ "INPUTS": [
      { "NAME": "mat_kick", "TYPE": "float", "DEFAULT": 0, "MIN": 0, "MAX": 1 },
      { "NAME": "speed", "TYPE": "float", "DEFAULT": 1, "MIN": 0, "MAX": 3 },
      { "NAME": "mat_snare", "TYPE": "float", "DEFAULT": 0, "MIN": 0, "MAX": 1 },
      { "NAME": "hats", "TYPE": "bool", "DEFAULT": false } ] }*/
    void main() { gl_FragColor = vec4(0.0); }
    """
    let entradas = try analizarISF(fuente).entradas
    var v: [String: [Double]] = ["mat_kick": [0.25], "speed": [1], "mat_snare": [0], "hats": [0]]
    aplicarAudio(&v, entradas: entradas, enlaces: ["speed": .bajo, "mat_snare": .ninguna],
                 senales: [.kick: 1, .bajo: 0.5, .snare: 1, .hats: 1])
    #expect(v["mat_kick"] == [1])
    #expect(v["speed"] == [2])
    #expect(v["mat_snare"] == [0])
    #expect(v["hats"] == [0])
}

@Test("los enlaces de audio se guardan y un proyecto viejo sin ellos abre")
func enlacesGuardados() throws {
    var c = CapaDeMapeo(id: 1, nombre: "a", superficie: Superficie(forma: .cuadro, pts: [Punto(0, 0), Punto(1, 0), Punto(1, 1), Punto(0, 1)]))
    c.enlacesDeAudio = ["speed": .kick]
    let datos = try JSONEncoder().encode(c)
    #expect(try JSONDecoder().decode(CapaDeMapeo.self, from: datos).enlacesDeAudio == ["speed": .kick])
    var viejo = try #require(try JSONSerialization.jsonObject(with: datos) as? [String: Any])
    viejo["enlacesDeAudio"] = nil
    let sinEnlaces = try JSONDecoder().decode(CapaDeMapeo.self, from: JSONSerialization.data(withJSONObject: viejo))
    #expect(sinEnlaces.enlacesDeAudio.isEmpty)
}

@Test("un deslizador con respuesta sube y baja cada quien a su paso")
func respuestaDeDeslizador() {
    let r = Respuesta(subida: 0.05, bajada: 1)
    #expect(seguir(0, hacia: 1, dt: 0.1, Respuesta()) == 1)
    // Sube rápido: en 0.1 s ya casi llegó (dos constantes de tiempo, 86 %).
    let arriba = seguir(0, hacia: 1, dt: 0.1, r)
    #expect(abs(arriba - (1 - exp(-2))) < 1e-9)
    // Baja lento: en 0.1 s apenas se movió 10 %.
    let abajo = seguir(1, hacia: 0, dt: 0.1, r)
    #expect(abajo > 0.9 && abajo < 0.91)
    // No importa cuántos cuadros: diez de 0.01 s dan lo mismo que uno de 0.1 s.
    var x = 1.0
    for _ in 0..<10 { x = seguir(x, hacia: 0, dt: 0.01, r) }
    #expect(abs(x - abajo) < 1e-9)
}

@Test("la respuesta se guarda en la superficie y un show viejo abre sin ella")
func respuestaSeGuarda() throws {
    var c = CapaDeMapeo(id: 1, nombre: "a", superficie: Superficie(forma: .cuadro, pts: [Punto(0, 0), Punto(1, 0), Punto(1, 1), Punto(0, 1)]))
    c.respuestas["scale"] = Respuesta(subida: 0.1, bajada: 2)
    let vuelta = try JSONDecoder().decode(CapaDeMapeo.self, from: JSONEncoder().encode(c))
    #expect(vuelta.respuestas["scale"] == Respuesta(subida: 0.1, bajada: 2))
    #expect(vuelta.respuestasDelEfecto.isEmpty)
}
