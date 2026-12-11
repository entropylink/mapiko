// La app: en el iPad, el editor y el panel; en el proyector, la salida (ver Proyector.swift).
import SwiftUI
import UIKit

@main
struct Aplicacion: App {
    @UIApplicationDelegateAdaptor(Delegado.self) private var delegado

    var body: some Scene {
        WindowGroup {
            PanelDelIPad()
        }
    }
}

/// SwiftUI no crea la escena del proyector: aquí se le dice al sistema qué clase la maneja.
final class Delegado: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting sesion: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: sesion.role)
        if sesion.role == .windowExternalDisplayNonInteractive {
            config.delegateClass = EscenaDelProyector.self
        }
        return config
    }
}
