// La pantalla del iPad también calienta: es la luz más grande que lleva adentro. En modo show, con el proyector
// conectado y el iPad tibio o en Modo Frío, si nadie lo toca en un minuto se baja el brillo. Al tocarlo (o al salir
// de la app, del modo show o al quitar el proyector) vuelve al que tenía. El proyector no cambia.
import UIKit
import UIKit.UIGestureRecognizerSubclass

#if !targetEnvironment(macCatalyst)
final class Descanso {
    static let compartido = Descanso()

    private static let espera: CFTimeInterval = 60
    private static let brillo: CGFloat = 0.15
    private var ultimoToque = CACurrentMediaTime()
    /// El brillo de antes, mientras descansa.
    private var antes: CGFloat?
    private weak var ventana: UIWindow?
    private var aviso: (any NSObjectProtocol)?

    private init() {
        aviso = NotificationCenter.default.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Descanso.compartido.despertar() }
        }
    }

    /// Cada pocos segundos, desde el Vigilante.
    func revisar() {
        sentirToques()
        let v = Vigilante.compartido
        let toca = Proyecto.compartido.show.modoShow && EstadoSalida.compartido.info != nil
            && (v.modoFrio || v.termico != .nominal)
        guard toca else {
            despertar()
            return
        }
        guard antes == nil, CACurrentMediaTime() - ultimoToque > Self.espera,
              UIApplication.shared.applicationState == .active,
              let pantalla = ventana?.windowScene?.screen, pantalla.brightness > Self.brillo else { return }
        antes = pantalla.brightness
        pantalla.brightness = Self.brillo
        Bitacora.compartido.anotar("iPad screen dimmed to stay cool. Touch it to bring it back.")
    }

    fileprivate func despertar() {
        ultimoToque = CACurrentMediaTime()
        guard let b = antes else { return }
        antes = nil
        // Si alguien movió el brillo mientras, se queda como lo dejó.
        if let pantalla = ventana?.windowScene?.screen, abs(pantalla.brightness - Self.brillo) < 0.03 { pantalla.brightness = b }
    }

    /// Pone en la ventana del iPad un gesto que solo oye: ve cada toque y nunca se lo quita a los botones.
    private func sentirToques() {
        guard ventana == nil else { return }
        for case let e as UIWindowScene in UIApplication.shared.connectedScenes where e.session.role == .windowApplication {
            guard let w = e.keyWindow ?? e.windows.first else { continue }
            let oido = OidoDeToques(target: nil, action: nil)
            oido.cancelsTouchesInView = false
            oido.delaysTouchesBegan = false
            oido.delaysTouchesEnded = false
            w.addGestureRecognizer(oido)
            ventana = w
            return
        }
    }
}

private final class OidoDeToques: UIGestureRecognizer {
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        Descanso.compartido.despertar()
        state = .failed
    }
}
#endif
