// GENERATORS de los Materials de MadMapper: valores que se calculan en el CPU cada cuadro y llegan al shader
// como un uniform float. Comportamiento según MaterialsDoc.md (madmappersoftware/MadMapper-Materials); lo que
// la documentación no dice (shaper, Noise, el ritmo del damper) es una aproximación. Port de prototipo/generadores.js.
import Foundation

private let formas = ["Smooth", "In", "Out", "Linear", "Cut", "Noise"]

/// Ruido suave de valor en 1D, entre 0 y 1.
private func ruido(_ t: Double) -> Double {
    let i = t.rounded(.down), f = t - i
    func h(_ n: Double) -> Double {
        let x = sin(n * 127.1) * 43758.5453
        return x - x.rounded(.down)
    }
    let s = f * f * (3 - 2 * f)
    return h(i) * (1 - s) + h(i + 1) * s
}

public func formaDeGenerador(_ nombre: String, _ t: Double) -> Double {
    let f = t - t.rounded(.down)
    switch nombre.lowercased() {
    case "in": return f
    case "out": return 1 - f
    case "linear": return 1 - abs(2 * f - 1)
    case "cut": return f < 0.5 ? 0 : 1
    case "noise", "random": return ruido(t)
    default: return 0.5 - 0.5 * cos(2 * .pi * t) // Smooth
    }
}

/// Lo que cada generador recuerda entre cuadros.
private struct Estado {
    var v: Double?
    var interno = 0.0
    var acum = 0.0
    var vel = 0.0
    var bajando = 0.0
    var desde = 0.0
    var hasta: Double?
    var t = 0.0
    var mas = false
    var menos = false
}

public struct Generadores {
    public let definiciones: [GeneradorISF]
    /// Los tipos que Mapiko no conoce; valen 0.
    public let desconocidos: [String]
    public var bpm = 120.0
    public private(set) var valores: [String: Double]
    private let porNombre: [String: EntradaISF]
    private var estado: [String: Estado]
    private var tiempo = 0.0
    private var entradas: [String: [Double]] = [:]

    private static let tipos: Set<String> = ["time_base", "animator", "shape_generator", "shaper", "pass_thru", "damper",
                                             "adsr", "adr", "linear_filter", "ease_filter", "multiplier", "incrementer"]

    public init(_ definiciones: [GeneradorISF], entradas: [EntradaISF] = []) {
        self.definiciones = definiciones
        porNombre = Dictionary(entradas.map { ($0.nombre, $0) }) { a, _ in a }
        estado = Dictionary(definiciones.map { ($0.nombre, Estado()) }) { a, _ in a }
        valores = Dictionary(definiciones.map { ($0.nombre, 0) }) { a, _ in a }
        desconocidos = definiciones.map(\.tipo).filter { !Self.tipos.contains($0) }
    }

    /// Canales de MadMapper que tienen sentido sin el resto del programa.
    private func canal(_ url: String) -> Double {
        let u = url.lowercased()
        if u.hasSuffix("/bpm/bpm") { return bpm }
        if u.hasSuffix("/bpm/bpmpos") { return tiempo * bpm / 60 }
        return 0
    }

    private func leer(_ p: ParametroDeGenerador?, _ porDefecto: Double) -> Double {
        switch p {
        case nil: return porDefecto
        case .numero(let x): return x
        case .texto(let s):
            if s.isEmpty { return porDefecto }
            if let v = valores[s] { return v }
            if let v = entradas[s] { return v.first ?? 0 }
            if s.hasPrefix("/") { return canal(s) }
            if s.lowercased() == "true" { return 1 }
            if s.lowercased() == "false" { return 0 }
            return Double(s.trimmingCharacters(in: .whitespaces)) ?? porDefecto
        }
    }

    /// Un parámetro de texto (shape, type) puede venir escrito o de un "long" con etiquetas.
    private func texto(_ p: ParametroDeGenerador?, _ porDefecto: String, _ lista: [String]? = nil) -> String {
        switch p {
        case nil: return porDefecto
        case .numero(let x):
            let i = Int(x.rounded())
            return lista.flatMap { $0.indices.contains(i) ? $0[i] : nil } ?? porDefecto
        case .texto(let s):
            guard let e = porNombre[s] else { return s }
            let v = entradas[s]?.first ?? 0
            if let etiquetas = e.etiquetas {
                if let valores = e.valores, let i = valores.firstIndex(of: Int(v.rounded())), etiquetas.indices.contains(i) {
                    return etiquetas[i]
                }
                return etiquetas.first ?? porDefecto
            }
            let i = Int(v.rounded())
            return lista.flatMap { $0.indices.contains(i) ? $0[i] : nil } ?? porDefecto
        }
    }

    /// Velocidad de time_base: curva con signo, reversa, y BPM (cuantizada a potencias de 2 del pulso si bpm_sync).
    private func velocidad(_ p: [String: ParametroDeGenerador]) -> Double {
        var s = leer(p["speed"], 1)
        s = (s < 0 ? -1 : 1) * pow(abs(s), leer(p["speed_curve"], 1))
        if leer(p["reverse"], 0) != 0 { s = -s }
        if leer(p["bpm_sync"], 0) != 0 {
            if s == 0 { return 0 }
            let q = pow(2, min(5, max(-6, log2(abs(s)).rounded())))
            return (s < 0 ? -1 : 1) * q * bpm / 60
        }
        if leer(p["link_speed_to_global_bpm"], 0) != 0 { s *= bpm / 120 }
        return s
    }

    private func baseDeTiempo(_ st: inout Estado, _ p: [String: ParametroDeGenerador], _ dt: Double) -> Double {
        if leer(p["reset"], 0) != 0 {
            st.interno = 0
            st.v = 0
            st.acum = 0
        }
        if leer(p["active"], 1) != 0 { st.interno += velocidad(p) * dt }
        let strob = leer(p["strob"], 0)
        if strob > 0 {
            st.acum += dt
            if st.v == nil || st.acum >= strob {
                st.acum = st.acum.truncatingRemainder(dividingBy: strob)
                st.v = st.interno
            }
        } else {
            st.v = st.interno
        }
        return st.v ?? 0
    }

    /// Sigue a un valor de entrada en `duracion` segundos con una curva k -> [0, 1].
    private func filtroHacia(_ st: inout Estado, _ x: Double, _ duracion: Double, _ dt: Double, _ curva: (Double) -> Double) -> Double {
        if st.hasta == nil {
            st.desde = x
            st.hasta = x
            st.v = x
            st.t = 0
        }
        if x != st.hasta {
            st.desde = st.v ?? x
            st.hasta = x
            st.t = 0
        }
        st.t += dt
        let k = duracion > 0 ? min(1, st.t / duracion) : 1
        let v = st.desde + (x - st.desde) * curva(k)
        st.v = v
        return v
    }

    private func calcular(_ d: GeneradorISF, _ st: inout Estado, _ dt: Double) -> Double {
        let p = d.parametros
        switch d.tipo {
        case "time_base":
            return baseDeTiempo(&st, p, dt)
        case "animator", "shape_generator":
            return formaDeGenerador(texto(p["shape"], "Smooth", formas), baseDeTiempo(&st, p, dt))
        case "shaper":
            let x = leer(p["input_value"], 0)
            return leer(p["active"], 1) != 0 ? formaDeGenerador(texto(p["shape"], "Smooth", formas), x) : x
        case "pass_thru":
            return leer(p["input_value"], 0)
        case "damper":
            let x = leer(p["input_value"], 0), dureza = leer(p["hardness"], 0.1), amort = leer(p["damping"], 0.8)
            if st.v == nil {
                st.v = x
                st.vel = 0
            }
            let f = min(dt, 0.25) * 60 // pensado para 60 cuadros por segundo
            st.vel = (st.vel + (x - st.v!) * dureza * f) * pow(amort, f)
            st.v! += st.vel * f
            return st.v!
        case "adsr", "adr":
            let x = leer(p["input_value"], 0)
            var v = st.v ?? x
            func ritmo(_ a: Double) -> Double { max(0.1, 10 * pow(1 - (0.01 + a * 0.99), 3)) * dt }
            if x > v {
                st.bajando = 0
                let a = leer(p["attack"], 0)
                v = a == 0 ? x : min(x, v + ritmo(a))
            } else if x < v {
                st.bajando += dt
                if st.bajando >= leer(p["decay"], 0) {
                    let r = leer(p["release"], 0)
                    v = r == 0 ? x : max(x, v - ritmo(r))
                }
            }
            st.v = v
            return v
        case "linear_filter":
            return filtroHacia(&st, leer(p["input_value"], 0), leer(p["duration"], 0), dt) { $0 }
        case "ease_filter":
            let c = max(1, leer(p["curve"], 2)), tipo = texto(p["type"], "EaseInOut").lowercased()
            let curva: (Double) -> Double = switch tipo {
            case "easein": { pow($0, c) }
            case "easeout": { 1 - pow(1 - $0, c) }
            default: { $0 < 0.5 ? 0.5 * pow(2 * $0, c) : 1 - 0.5 * pow(2 - 2 * $0, c) }
            }
            return filtroHacia(&st, leer(p["input_value"], 0), leer(p["duration"], 0), dt, curva)
        case "multiplier":
            return leer(p["value1"], 1) * leer(p["value2"], 1) * leer(p["value3"], 1) * leer(p["value4"], 1)
        case "incrementer":
            if leer(p["reset"], 0) != 0 { st.v = 0 }
            let mas = leer(p["increment"], 0) != 0, menos = leer(p["decrement"], 0) != 0
            let v = (st.v ?? 0) + (mas && !st.mas ? 1 : 0) - (menos && !st.menos ? 1 : 0)
            st.v = v
            st.mas = mas
            st.menos = menos
            return v
        default:
            return 0
        }
    }

    /// Avanza `dt` segundos. `entradas`: los valores de las INPUTS. Devuelve el valor de cada generador.
    @discardableResult
    public mutating func paso(_ dt: Double, entradas: [String: [Double]]) -> [String: Double] {
        let dt = max(0, min(dt, 0.25))
        tiempo += dt
        self.entradas = entradas
        for d in definiciones {
            var st = estado[d.nombre] ?? Estado()
            let v = calcular(d, &st, dt)
            estado[d.nombre] = st
            valores[d.nombre] = v.isFinite ? v : 0
        }
        return valores
    }
}
