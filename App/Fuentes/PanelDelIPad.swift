// La pantalla del iPad: qué dice el sistema de la salida, y los datos del iPad que piden las pruebas de la Fase 0.
import MapikoCore
import Metal
import SwiftUI
import UIKit

struct PanelDelIPad: View {
    private let estado = EstadoSalida.compartido

    var body: some View {
        NavigationStack {
            // Se refresca cada 2 segundos para que la temperatura esté al día.
            TimelineView(.periodic(from: .now, by: 2)) { _ in
                List {
                    Section("Proyector") {
                        if let i = estado.info {
                            LabeledContent("Estado", value: "conectado")
                            LabeledContent("Pixeles", value: Self.tam(i.pixeles))
                            LabeledContent("Puntos", value: "\(Self.tam(i.puntos)) a escala \(Double(i.escala))")
                            LabeledContent("Hz máximos", value: "\(i.hzMax)")
                            LabeledContent("Modo actual", value: i.modoActual)
                            LabeledContent("Modo preferido", value: i.modoPreferido)
                            LabeledContent("Modos que ofrece", value: i.modos.joined(separator: ", "))
                            LabeledContent("Compensación de overscan", value: i.overscan)
                        } else {
                            Text("Sin proyector.")
                            Text("Si el adaptador ya está conectado y el proyector muestra la pantalla del iPad, activa la duplicación de pantalla en Ajustes > Pantalla y brillo.")
                                .foregroundStyle(.secondary)
                        }
                    }
                    Section("iPad") {
                        LabeledContent("iPadOS", value: UIDevice.current.systemVersion)
                        LabeledContent("Temperatura", value: Self.termico)
                        LabeledContent("Texturas BC (para HAP)", value: Self.bc)
                        LabeledContent("MapikoCore", value: Self.nucleo)
                    }
                }
            }
            .navigationTitle("Mapiko · prueba de salida")
        }
    }

    private static func tam(_ s: CGSize) -> String {
        "\(Int(s.width))×\(Int(s.height))"
    }

    private static var termico: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: "normal"
        case .fair: "tibio"
        case .serious: "serio"
        case .critical: "crítico"
        @unknown default: "desconocido"
        }
    }

    private static let bc: String = {
        guard let gpu = MTLCreateSystemDefaultDevice() else { return "sin GPU" }
        return gpu.supportsBCTextureCompression ? "sí" : "no"
    }()

    /// Prueba de que MapikoCore se compiló para el iPad: la misma homografía de las pruebas en Windows.
    private static let nucleo: String = {
        let q: [Punto] = [Punto(100, 120), Punto(900, 60), Punto(960, 700), Punto(80, 620)]
        guard let h = Homografia(q) else { return "falló" }
        let c = h.aplicar(0.5, 0.5)
        return "funciona · centro en (\(Int(c.x)), \(Int(c.y)))"
    }()
}
