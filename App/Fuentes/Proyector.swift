// La escena del proyector: una ventana sin interfaz que llena la pantalla externa y dibuja la salida.
// Así funciona en iPadOS 26. iPadOS 27 pide además registrar un "scene accessory"; se agrega cuando actualices.
import Observation
import SwiftUI
import UIKit
import os

private let registro = Logger(subsystem: "mx.entropy.mapiko", category: "proyector")

#if !targetEnvironment(macCatalyst)
final class EscenaDelProyector: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var salida: ControlDeSalida?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let escena = scene as? UIWindowScene else { return }
        let pantalla = escena.screen
        // Sin compensación de overscan: el sistema no encoge la imagen y cada pixel del cuadro llega al proyector.
        pantalla.overscanCompensation = UIScreen.OverscanCompensation.none
        // Si el proyector es de otra resolución que el anterior, la superficie se escala antes del primer cuadro.
        Proyecto.compartido.ajustarLienzo(pantalla.nativeBounds.size)
        let control = ControlDeSalida(pantalla: pantalla)
        let ventana = UIWindow(windowScene: escena)
        ventana.rootViewController = control
        ventana.isHidden = false
        window = ventana
        salida = control
        control.arrancar()
        // Que el iPad no se bloquee solo mientras hay salida.
        UIApplication.shared.isIdleTimerDisabled = true
        EstadoSalida.compartido.conectar(pantalla)
        Bitacora.compartido.anotar("Projector connected: \(Int(pantalla.nativeBounds.width))×\(Int(pantalla.nativeBounds.height)).")
        registro.info("proyector conectado: \(Int(pantalla.nativeBounds.width), privacy: .public)x\(Int(pantalla.nativeBounds.height), privacy: .public)")
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        // El proyecto, el video y el medidor viven fuera de la escena: al reconectar, todo sigue donde iba.
        salida?.detener()
        salida = nil
        window = nil
        UIApplication.shared.isIdleTimerDisabled = Proyecto.compartido.show.modoShow
        EstadoSalida.compartido.desconectar()
        Bitacora.compartido.anotar("Projector disconnected.")
        registro.info("proyector desconectado")
    }
}
#endif

/// Lo que el sistema dice de la salida, para mostrarlo en el iPad.
@Observable
final class EstadoSalida {
    static let compartido = EstadoSalida()

    struct Info {
        var pixeles: CGSize
        var puntos: CGSize
        var escala: CGFloat
        var hzMax: Int
        var modoActual: String
        var modoPreferido: String
        var modos: [String]
        var overscan: String
    }

    private(set) var info: Info?

    #if !targetEnvironment(macCatalyst)
    func conectar(_ p: UIScreen) {
        info = Info(
            pixeles: p.nativeBounds.size,
            puntos: p.bounds.size,
            escala: p.scale,
            hzMax: p.maximumFramesPerSecond,
            modoActual: Self.texto(p.currentMode),
            modoPreferido: Self.texto(p.preferredMode),
            modos: p.availableModes.map { Self.texto($0) },
            overscan: p.overscanCompensation == UIScreen.OverscanCompensation.none ? "off" : "on"
        )
    }

    private static func texto(_ m: UIScreenMode?) -> String {
        guard let m else { return "?" }
        return "\(Int(m.size.width))×\(Int(m.size.height))"
    }
    #endif

    /// En la Mac: la ventana Projector, del tamaño que tenga (en pantalla completa, el del proyector).
    func conectar(ventana pixeles: CGSize, puntos: CGSize, escala: CGFloat, hz: Int) {
        let modo = "\(Int(pixeles.width))×\(Int(pixeles.height))"
        info = Info(pixeles: pixeles, puntos: puntos, escala: escala, hzMax: hz, modoActual: modo, modoPreferido: modo,
                    modos: [modo], overscan: "off")
    }

    func desconectar() {
        info = nil
    }
}
