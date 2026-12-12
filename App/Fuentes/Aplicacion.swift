// La app: en el iPad, el editor y el panel; en el proyector, la salida (ver Proyector.swift).
import SwiftUI
import UIKit

@main
struct Aplicacion: App {
    @UIApplicationDelegateAdaptor(Delegado.self) private var delegado
    @Environment(\.scenePhase) private var fase

    init() {
        Bitacora.compartido.abrir()
        Marca.aplicar()
    }

    var body: some Scene {
        WindowGroup {
            PanelDelIPad()
                // Siempre oscura: el show casi siempre es a oscuras y la pantalla no debe alumbrar el lugar.
                .preferredColorScheme(.dark)
                .tint(Marca.lima)
        }
        .onChange(of: fase) { _, f in
            if f == .background {
                Proyecto.compartido.guardar()
                Bitacora.compartido.alFrente(false)
            }
            if f == .active { Bitacora.compartido.alFrente(true) }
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
