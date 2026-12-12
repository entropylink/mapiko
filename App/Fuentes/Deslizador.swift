// El deslizador de Mapiko, en lugar del Slider de iOS: se arrastra desde cualquier parte de su barra, no solo
// desde la bolita, y el valor sigue al dedo en relativo (no brinca al tocar), así que nunca se traba en las
// orillas. Solo toma los arrastres de lado: uno hacia arriba o abajo sigue siendo para recorrer la lista.
import SwiftUI
import UIKit

struct Deslizador: UIViewRepresentable {
    @Binding var value: Double
    var rango: ClosedRange<Double>
    var alEditar: ((Bool) -> Void)?

    init(value: Binding<Double>, in rango: ClosedRange<Double> = 0...1, onEditingChanged alEditar: ((Bool) -> Void)? = nil) {
        _value = value
        self.rango = rango
        self.alEditar = alEditar
    }

    func makeUIView(context: Context) -> BarraDeslizable {
        let b = BarraDeslizable()
        b.alCambiar = { context.coordinator.cambiar($0) }
        b.alEditar = { context.coordinator.editar($0) }
        return b
    }

    func updateUIView(_ b: BarraDeslizable, context: Context) {
        context.coordinator.padre = self
        let ancho = rango.upperBound - rango.lowerBound
        let fraccion = ancho > 0 ? (value - rango.lowerBound) / ancho : 0
        if !b.arrastrando { b.fraccion = min(max(fraccion, 0), 1) }
    }

    func sizeThatFits(_ propuesta: ProposedViewSize, uiView: BarraDeslizable, context: Context) -> CGSize? {
        CGSize(width: propuesta.width ?? 200, height: 36)
    }

    func makeCoordinator() -> Coordinador { Coordinador(self) }

    final class Coordinador {
        var padre: Deslizador

        init(_ padre: Deslizador) { self.padre = padre }

        func cambiar(_ fraccion: Double) {
            let r = padre.rango
            padre.value = r.lowerBound + fraccion * (r.upperBound - r.lowerBound)
        }

        func editar(_ si: Bool) { padre.alEditar?(si) }
    }
}

/// La barra que se dibuja y se arrastra. `fraccion` va de 0 a 1.
final class BarraDeslizable: UIView, UIGestureRecognizerDelegate {
    var alCambiar: ((Double) -> Void)?
    var alEditar: ((Bool) -> Void)?
    private(set) var arrastrando = false
    var fraccion = 0.0 { didSet { setNeedsLayout() } }

    private let fondo = UIView()
    private let lleno = UIView()
    private let bolita = UIView()
    private static let lado: CGFloat = 26

    override init(frame: CGRect) {
        super.init(frame: frame)
        for v in [fondo, lleno, bolita] {
            v.isUserInteractionEnabled = false
            addSubview(v)
        }
        fondo.backgroundColor = UIColor(white: 1, alpha: 0.16)
        lleno.backgroundColor = UIColor(Marca.lima)
        bolita.backgroundColor = .white
        bolita.layer.cornerRadius = Self.lado / 2
        bolita.layer.shadowColor = UIColor.black.cgColor
        bolita.layer.shadowOpacity = 0.35
        bolita.layer.shadowRadius = 3
        bolita.layer.shadowOffset = CGSize(width: 0, height: 1)
        let arrastre = UIPanGestureRecognizer(target: self, action: #selector(arrastrar(_:)))
        arrastre.delegate = self
        addGestureRecognizer(arrastre)
        isAccessibilityElement = true
        accessibilityTraits = .adjustable
    }

    required init?(coder: NSCoder) { fatalError("no se crea desde un storyboard") }

    /// Lo que recorre la bolita: el ancho menos ella misma.
    private var recorrido: CGFloat { max(bounds.width - Self.lado, 1) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let alto: CGFloat = 6, y = bounds.midY
        let x = Self.lado / 2 + recorrido * CGFloat(fraccion)
        fondo.frame = CGRect(x: Self.lado / 2, y: y - alto / 2, width: recorrido, height: alto)
        lleno.frame = CGRect(x: Self.lado / 2, y: y - alto / 2, width: x - Self.lado / 2, height: alto)
        fondo.layer.cornerRadius = alto / 2
        lleno.layer.cornerRadius = alto / 2
        bolita.frame = CGRect(x: x - Self.lado / 2, y: y - Self.lado / 2, width: Self.lado, height: Self.lado)
        accessibilityValue = "\(Int((fraccion * 100).rounded())) %"
    }

    @objc private func arrastrar(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began:
            arrastrando = true
            alEditar?(true)
        case .changed:
            // Relativo: lo que se mueve el dedo es lo que se mueve la bolita, empiece donde empiece.
            let dx = g.translation(in: self).x
            g.setTranslation(.zero, in: self)
            let nueva = min(max(fraccion + Double(dx / recorrido), 0), 1)
            if nueva != fraccion {
                fraccion = nueva
                alCambiar?(nueva)
            }
        default:
            if arrastrando {
                arrastrando = false
                alEditar?(false)
            }
        }
    }

    /// Solo arrastres de lado; los de arriba o abajo son para la lista.
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard let p = g as? UIPanGestureRecognizer else { return true }
        let v = p.velocity(in: self)
        return abs(v.x) > abs(v.y)
    }

    /// La lista espera a saber si el arrastre es de lado antes de recorrerse, para no robárselo al deslizador.
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy otro: UIGestureRecognizer) -> Bool {
        otro.view is UIScrollView
    }

    override func accessibilityIncrement() { mover(0.05) }
    override func accessibilityDecrement() { mover(-0.05) }

    private func mover(_ d: Double) {
        fraccion = min(max(fraccion + d, 0), 1)
        alCambiar?(fraccion)
    }
}
