// Cuánto trabajo se le deja hacer al iPad según el calor. iPadOS solo dice cuatro niveles, y los dice tarde: cuando
// avisa "serio", el cuerpo del iPad ya está caliente y el chip está por bajar su velocidad. Por eso no se espera a
// ese aviso: desde que se entibia se baja un paso, y si no basta, otro. Cuando se enfría se sube de a uno; si subir
// lo volvió a calentar, la siguiente vez se espera el doble. Así cada iPad encuentra solo el ritmo que aguanta horas.

public struct Termostato: Sendable, Equatable {
    /// Los cuatro niveles de iPadOS, en su orden.
    public enum Calor: Int, Comparable, Sendable {
        case normal, tibio, serio, critico
        public static func < (a: Calor, b: Calor) -> Bool { a.rawValue < b.rawValue }
    }

    /// Qué se puede gastar en un paso.
    public struct Ritmo: Sendable, Equatable {
        /// La fracción del tiempo de la GPU para los shaders.
        public let presupuesto: Double
        /// Cuadros por segundo de los shaders, del proyector y de la vista previa del iPad (0, detenida).
        public let shaders: Int
        public let salida: Int
        public let vista: Int
    }

    /// Del más suelto al más frío. Primero se quita lo que no se nota: la vista previa y los shaders a 30.
    public static let pasos: [Ritmo] = [
        Ritmo(presupuesto: 0.50, shaders: 60, salida: 60, vista: 30),
        Ritmo(presupuesto: 0.40, shaders: 60, salida: 60, vista: 30),
        Ritmo(presupuesto: 0.32, shaders: 30, salida: 60, vista: 20),
        Ritmo(presupuesto: 0.28, shaders: 30, salida: 30, vista: 15),
        Ritmo(presupuesto: 0.20, shaders: 30, salida: 30, vista: 0),
        Ritmo(presupuesto: 0.12, shaders: 30, salida: 30, vista: 0),
    ]
    /// El Modo Frío nunca va más suelto que este paso.
    public static let pasoFrio = 3

    /// Cuánto se aguanta caliente antes de bajar otro paso, y normal antes de subir uno (en segundos).
    static let paciencia = 180.0
    static let esperaInicial = 300.0
    static let esperaMaxima = 2400.0

    public private(set) var paso = 0
    private var calor = Calor.normal
    private var desde: Double?
    private var espera = Termostato.esperaInicial
    private var ultimaSubida: Double?

    public init() {}

    public func ritmo(frio: Bool) -> Ritmo { Self.pasos[frio ? max(paso, Self.pasoFrio) : paso] }

    /// Se llama con cada aviso de iPadOS y cada pocos segundos. `ahora`, en segundos de un reloj que no se detiene.
    public mutating func actualizar(_ nuevo: Calor, ahora: Double) {
        let ultimo = Self.pasos.count - 1
        // Lo menos y lo más que se baja en cada nivel. Tibio se puede quedar horas: no hace falta bajar más de 2.
        let (minimo, tope): (Int, Int) = switch nuevo {
        case .normal: (0, 0)
        case .tibio: (1, 2)
        case .serio: (4, ultimo)
        case .critico: (ultimo, ultimo)
        }
        guard let desde, nuevo == calor else {
            if nuevo > calor {
                if let s = ultimaSubida, ahora - s < 2 * espera { espera = min(espera * 2, Self.esperaMaxima) }
                ultimaSubida = nil
                paso = min(max(paso + 1, minimo), ultimo)
            }
            calor = nuevo
            self.desde = ahora
            return
        }
        let lleva = ahora - desde
        if paso < tope, lleva >= Self.paciencia {
            paso += 1
        } else if paso > tope, lleva >= (nuevo == .normal ? espera : 2 * espera) {
            paso -= 1
            ultimaSubida = ahora
        } else {
            return
        }
        self.desde = ahora
    }
}

/// Qué fracción del tiempo estuvo ocupada la GPU. Los paquetes de trabajo se enciman (la GPU empieza uno sin acabar
/// el otro): sumar lo que tardó cada uno cuenta dos veces lo mismo. Aquí lo encimado cuenta una vez.
public struct MedidorDeOcupacion: Sendable {
    private var hasta = 0.0
    private var ocupado = 0.0
    private var inicio: Double?

    public init() {}

    /// Un paquete que corrió de `a` a `b`. Cada `ventana` segundos devuelve la fracción ocupada, y empieza otra.
    /// Si pasó mucho sin trabajo, esa ventana no dice nada del costo y se tira.
    public mutating func anotar(de a: Double, a b: Double, ventana: Double = 0.5) -> Double? {
        guard b >= a, b - a < 1, a > 0 else { return nil }
        if inicio == nil { (inicio, hasta) = (a, a) }
        ocupado += max(0, b - max(a, hasta))
        hasta = max(hasta, b)
        let largo = hasta - inicio!
        guard largo >= ventana else { return nil }
        let r = ocupado / largo
        (inicio, ocupado) = (hasta, 0)
        return largo > ventana * 3 ? nil : min(r, 1)
    }

    public mutating func reiniciar() { self = MedidorDeOcupacion() }
}
