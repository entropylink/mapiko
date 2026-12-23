// El audio para los shaders: la onda (entrada "audio") y el espectro (entrada "audioFFT") de lo que entra por
// el micrófono o por una interfaz USB. Aquí solo hay cuentas; la app junta las muestras y las sube a la GPU.
import Foundation

/// La forma de onda para dibujarla: el pico (de 0 a 1) de cada bloque de `n` muestras. Un bloque incompleto al
/// final cuenta también.
public func picos(_ muestras: [Float], porBloque n: Int) -> [Float] {
    guard n > 0 else { return [] }
    return stride(from: 0, to: muestras.count, by: n).map { i in
        min(muestras[i..<min(i + n, muestras.count)].reduce(0) { max($0, abs($1)) }, 1)
    }
}

/// Lo que se oyó hasta ahora, listo para sacarle la onda y el espectro.
public struct CuadroDeAudio: Sendable {
    /// Mono, la más nueva al final, ya con la ganancia.
    public let muestras: [Float]
    public let frecuencia: Double
    /// Magnitud de cada frecuencia, de 0 a la mitad de `frecuencia`; una senoidal a todo volumen da 1.
    private let magnitudes: [Float]

    public init(muestras: [Float], frecuencia: Double, ganancia: Double = 1) {
        let g = Float(ganancia)
        self.muestras = muestras.map { $0 * g }
        self.frecuencia = frecuencia
        // La ventana más grande que quepa, potencia de 2 y a lo más 2048 (43 ms a 48 kHz).
        var n = 1
        while n * 2 <= min(self.muestras.count, 2048) { n *= 2 }
        magnitudes = n >= 64 ? Self.magnitudes(Array(self.muestras.suffix(n))) : []
    }

    /// Las últimas `n` muestras, de -1 a 1. Si no hay tantas, las primeras son silencio.
    public func onda(_ n: Int) -> [Float] {
        let ultimas = muestras.suffix(n).map { min(max($0, -1), 1) }
        return [Float](repeating: 0, count: n - ultimas.count) + ultimas
    }

    /// `n` bandas de 30 Hz a 16 kHz, repartidas como las oye el oído (más bandas en los graves), de 0 a 1:
    /// 0 es -70 dB o menos y 1 es a todo volumen.
    public func espectro(_ n: Int) -> [Float] {
        guard n > 0, !magnitudes.isEmpty else { return [Float](repeating: 0, count: max(n, 0)) }
        let ancho = frecuencia / Double(2 * magnitudes.count)
        let (lo, hi) = (30.0, min(16000, frecuencia / 2))
        return (0..<n).map { b in
            let f0 = lo * pow(hi / lo, Double(b) / Double(n))
            let f1 = lo * pow(hi / lo, Double(b + 1) / Double(n))
            // Una banda más angosta que una frecuencia del análisis toma la más cercana.
            let i0 = min(Int(f0 / ancho), magnitudes.count - 1)
            let i1 = min(max(Int(f1 / ancho), i0 + 1), magnitudes.count)
            let pico = magnitudes[i0..<i1].max() ?? 0
            let db = 20 * log10(max(Double(pico), 1e-9))
            return Float(min(max((db + 70) / 70, 0), 1))
        }
    }

    /// Qué tan fuerte suena, de 0 a 1 (la raíz del promedio de los cuadrados de los últimos 43 ms).
    public var nivel: Float {
        let ultimas = muestras.suffix(2048)
        guard !ultimas.isEmpty else { return 0 }
        return min(sqrt(ultimas.reduce(0) { $0 + $1 * $1 } / Float(ultimas.count)), 1)
    }

    /// FFT de base 2 con ventana de Hann.
    private static func magnitudes(_ x: [Float]) -> [Float] {
        let n = x.count
        var re = [Double](repeating: 0, count: n), im = [Double](repeating: 0, count: n)
        var suma = 0.0
        for i in 0..<n {
            let w = 0.5 - 0.5 * cos(2 * Double.pi * Double(i) / Double(n))
            suma += w
            // En orden de bits invertidos, para la FFT en su lugar.
            var j = 0, k = i, b = n >> 1
            while b > 0 {
                j = (j << 1) | (k & 1)
                k >>= 1
                b >>= 1
            }
            re[j] = Double(x[i]) * w
        }
        var largo = 2
        while largo <= n {
            let paso = -2 * Double.pi / Double(largo)
            // El seno y el coseno se repiten en cada bloque: se sacan una vez.
            let giros = (0..<(largo / 2)).map { (cos(paso * Double($0)), sin(paso * Double($0))) }
            for inicio in stride(from: 0, to: n, by: largo) {
                for k in 0..<(largo / 2) {
                    let (c, s) = giros[k]
                    let (a, b) = (inicio + k, inicio + k + largo / 2)
                    let (tr, ti) = (re[b] * c - im[b] * s, re[b] * s + im[b] * c)
                    (re[b], im[b]) = (re[a] - tr, im[a] - ti)
                    (re[a], im[a]) = (re[a] + tr, im[a] + ti)
                }
            }
            largo *= 2
        }
        return (0..<(n / 2)).map { Float(2 * (re[$0] * re[$0] + im[$0] * im[$0]).squareRoot() / suma) }
    }
}

/// Lo que pide un shader de MadMapper para su espectro: cuánto tarda en subir (ATTACK) y en bajar (RELEASE),
/// y una caída lenta del pico (DECAY: los segundos que tarda un pico en bajar de 1 a 0).
public struct Envolvente: Sendable {
    private var valores: [Float] = []
    private var picos: [Float] = []

    public init() {}

    public mutating func paso(_ nuevo: [Float], dt: Double, ataque: Double, caida: Double, liberacion: Double) -> [Float] {
        if valores.count != nuevo.count {
            valores = nuevo
            picos = nuevo
            return nuevo
        }
        for i in nuevo.indices {
            let tau = nuevo[i] > valores[i] ? ataque : liberacion
            let k = tau <= 0 ? 1 : Float(1 - exp(-dt / tau))
            valores[i] += (nuevo[i] - valores[i]) * k
            picos[i] = caida > 0 ? max(valores[i], picos[i] - Float(dt / caida)) : valores[i]
        }
        return picos
    }
}
