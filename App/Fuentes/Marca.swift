// Los colores de Entropy (los de entropy.com.mx) y las piezas que repiten las pantallas del iPad.
// Fondo grafito, lima como único acento (lo elegido, lo que sale al proyector, la acción principal) y cian
// solo para "Aprender MIDI". Sobre lima, el texto va en grafito.
import SwiftUI
import UIKit

nonisolated enum Marca {
    static let fondo = Color(red: 0x10 / 255, green: 0x11 / 255, blue: 0x11 / 255)
    static let alto = Color(red: 0x17 / 255, green: 0x18 / 255, blue: 0x18 / 255)
    static let fila = Color(red: 0x22 / 255, green: 0x23 / 255, blue: 0x23 / 255)
    static let lienzo = Color(red: 0x0a / 255, green: 0x0b / 255, blue: 0x0b / 255)
    static let tenue = Color(red: 0xb0 / 255, green: 0xb0 / 255, blue: 0xb0 / 255)
    static let lima = Color(red: 0xa8 / 255, green: 0xd3 / 255, blue: 0)
    static let cian = Color(red: 0, green: 1, blue: 1)

    /// El renglón elegido en una lista.
    static let elegido = lima.opacity(0.16)
    /// El renglón que espera su control MIDI.
    static let aprendiendo = cian.opacity(0.22)

    /// Lo que no alcanza SwiftUI: el control segmentado, con la parte elegida en lima.
    @MainActor static func aplicar() {
        let s = UISegmentedControl.appearance()
        s.selectedSegmentTintColor = UIColor(lima)
        s.setTitleTextAttributes([.foregroundColor: UIColor(fondo), .font: UIFont.systemFont(ofSize: 15, weight: .semibold)], for: .selected)
        s.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 15, weight: .medium)], for: .normal)
    }
}

/// El logo de Mapiko, para la barra de arriba.
struct LogoDeMapiko: View {
    var body: some View {
        Image("Logo").accessibilityLabel("Mapiko")
    }
}

extension View {
    /// Una lista sobre el grafito, con renglones un tono arriba.
    func listaDeMapiko() -> some View {
        scrollContentBackground(.hidden)
            .background(Marca.fondo)
            .listSectionSpacing(.compact)
    }
}

/// Un botón que, si se deja apretado, repite: una vez al tocar, y tras una pausa corta, cada vez más rápido
/// hasta soltar. Sirve igual con dedo, Pencil o mouse. Con VoiceOver es un botón normal.
struct BotonQueRepite<Etiqueta: View>: View {
    let accion: () -> Void
    @ViewBuilder let etiqueta: () -> Etiqueta
    @State private var repitiendo: Task<Void, Never>?
    @State private var apretado = false
    /// Vuelve solo a `false` aunque el sistema corte el toque; `onEnded` no llega y el botón seguía empujando.
    @GestureState private var dedo = false

    var body: some View {
        etiqueta()
            .frame(minWidth: 44, minHeight: 44)
            .background(apretado ? Marca.lima.opacity(0.3) : Marca.fila, in: .rect(cornerRadius: 10))
            .contentShape(.rect(cornerRadius: 10))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($dedo) { _, abajo, _ in abajo = true }
                    .onChanged { _ in empezar() }
                    .onEnded { _ in parar() }
            )
            .onChange(of: dedo) { if !dedo { parar() } }
            .onDisappear { parar() }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { accion() }
    }

    private func empezar() {
        guard repitiendo == nil else { return }
        apretado = true
        accion()
        repitiendo = Task {
            try? await Task.sleep(for: .milliseconds(350))
            var veces = 0
            while !Task.isCancelled {
                accion()
                veces += 1
                // Primero de a poco, para poder atinar; luego rápido, para recorrer distancia.
                try? await Task.sleep(for: .milliseconds(veces < 12 ? 70 : 25))
            }
        }
    }

    private func parar() {
        repitiendo?.cancel()
        repitiendo = nil
        apretado = false
    }
}

/// Un aviso a lo ancho de la columna: qué está pasando y, si hace falta, qué hacer.
struct Aviso: View {
    let icono: String
    let texto: String
    var color: Color = Marca.lima

    var body: some View {
        Label {
            Text(texto).font(.subheadline)
        } icon: {
            Image(systemName: icono).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(color.opacity(0.12), in: .rect(cornerRadius: 10))
    }
}
