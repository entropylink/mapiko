// App de la Fase 0: saca un patrón de prueba por el proyector y muestra en el iPad
// lo que el sistema dice de esa salida. Todavía no mapea nada.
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
