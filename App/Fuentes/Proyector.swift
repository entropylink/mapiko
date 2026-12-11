// La escena del proyector: una ventana sin interfaz que llena la pantalla externa y dibuja la salida.
// Así funciona en iPadOS 26. iPadOS 27 pide además registrar un "scene accessory"; se agrega cuando actualices.
import Observation
import SwiftUI
import UIKit
import os

private let registro = Logger(subsystem: "mx.entropy.mapiko", category: "proyector")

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
        Bitacora.compartido.anotar("Proyector conectado: \(Int(pantalla.nativeBounds.width))×\(Int(pantalla.nativeBounds.height)).")
        registro.info("proyector conectado: \(Int(pantalla.nativeBounds.width), privacy: .public)x\(Int(pantalla.nativeBounds.height), privacy: .public)")
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        // El proyecto, el video y el medidor viven fuera de la escena: al reconectar, todo sigue donde iba.
        salida?.detener()
        salida = nil
        window = nil
        UIApplication.shared.isIdleTimerDisabled = false
        EstadoSalida.compartido.desconectar()
        Bitacora.compartido.anotar("Proyector desconectado.")
        registro.info("proyector desconectado")
    }
}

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

    func conectar(_ p: UIScreen) {
        info = Info(
            pixeles: p.nativeBounds.size,
            puntos: p.bounds.size,
            escala: p.scale,
            hzMax: p.maximumFramesPerSecond,
            modoActual: Self.texto(p.currentMode),
            modoPreferido: Self.texto(p.preferredMode),
            modos: p.availableModes.map { Self.texto($0) },
            overscan: p.overscanCompensation == UIScreen.OverscanCompensation.none ? "apagada" : "encendida"
        )
    }

    func desconectar() {
        info = nil
    }

    private static func texto(_ m: UIScreenMode?) -> String {
        guard let m else { return "?" }
        return "\(Int(m.size.width))×\(Int(m.size.height))"
    }
}
