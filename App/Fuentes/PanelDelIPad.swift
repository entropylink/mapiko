// La pantalla del iPad: el editor de esquinas a la izquierda; a la derecha, qué sale por el proyector,
// el contenido, el medidor y lo que el sistema dice de la salida y del iPad.
import MapikoCore
import Metal
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct PanelDelIPad: View {
    private let estado = EstadoSalida.compartido
    private let medidor = Medidor.compartido
    @Bindable private var proyecto = Proyecto.compartido
    @State private var importando = false
    @State private var hayError = false
    @State private var error = ""

    var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                EditorDeEsquinas()
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(white: 0.08))
                Divider()
                lista
                    .frame(width: 360)
            }
            .navigationTitle("Mapiko")
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(isPresented: $importando, allowedContentTypes: [.image, .movie]) { resultado in
                do {
                    try proyecto.importar(resultado.get())
                } catch {
                    self.error = error.localizedDescription
                    hayError = true
                }
            }
            .alert("No se pudo importar", isPresented: $hayError) {
                Button("OK") {}
            } message: {
                Text(error)
            }
            .onChange(of: proyecto.salida) { proyecto.guardar() }
            .onChange(of: proyecto.contenido) { proyecto.guardar() }
        }
    }

    private var lista: some View {
        List {
            Section("Salida") {
                Picker("Salida", selection: $proyecto.salida) {
                    ForEach(ModoDeSalida.allCases, id: \.self) { Text($0.nombre) }
                }
                .pickerStyle(.segmented)
                if estado.info == nil {
                    Text("Sin proyector. La app sigue; al conectarlo, la salida se retoma sola.")
                        .foregroundStyle(.secondary)
                }
            }
            Section("Contenido de la superficie") {
                Picker("Contenido", selection: $proyecto.contenido) {
                    ForEach(Contenido.allCases, id: \.self) { Text($0.nombre) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                Button("Importar imagen o video…") { importando = true }
                if let a = proyecto.archivoImagen { LabeledContent("Imagen", value: a) }
                if let a = proyecto.archivoVideo { LabeledContent("Video", value: a) }
            }
            Section("Medidor") {
                LabeledContent("Cuadros por segundo", value: "\(medidor.fps) de \(medidor.hz)")
                LabeledContent("Cuadros perdidos", value: "\(medidor.perdidos)")
                LabeledContent("Pausas", value: "\(medidor.pausas)")
                LabeledContent("Tiempo por cuadro", value: String(format: "%.1f ms", medidor.msPorCuadro))
                LabeledContent("Contando desde", value: medidor.desde.formatted(date: .omitted, time: .shortened))
                Button("Reiniciar el contador") { medidor.reiniciar() }
            }
            Section("Proyector") {
                if let i = estado.info {
                    LabeledContent("Pixeles", value: Self.tam(i.pixeles))
                    LabeledContent("Puntos", value: "\(Self.tam(i.puntos)) a escala \(Double(i.escala))")
                    LabeledContent("Hz máximos", value: "\(i.hzMax)")
                    LabeledContent("Modo actual", value: i.modoActual)
                    LabeledContent("Modo preferido", value: i.modoPreferido)
                    LabeledContent("Modos que ofrece", value: i.modos.joined(separator: ", "))
                    LabeledContent("Compensación de overscan", value: i.overscan)
                } else {
                    Text("Si el adaptador ya está conectado y el proyector muestra la pantalla del iPad, activa la duplicación de pantalla en Ajustes > Pantalla y brillo.")
                        .foregroundStyle(.secondary)
                }
            }
            Section("iPad") {
                LabeledContent("iPadOS", value: UIDevice.current.systemVersion)
                // Se refresca cada 2 segundos para que la temperatura esté al día.
                TimelineView(.periodic(from: .now, by: 2)) { _ in
                    LabeledContent("Temperatura", value: Self.termico)
                }
                LabeledContent("Texturas BC (para HAP)", value: Self.bc)
                LabeledContent("MapikoCore", value: Self.nucleo)
            }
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
