// El video de una superficie, para manejarlo en vivo: qué suena y en qué parte va, los botones (anterior,
// atrasar, pausa, adelantar, siguiente), la velocidad, qué pasa al acabar y la playlist. Todo se puede asignar
// a un control MIDI. En el panel va completo; en el modo show, sin editar la playlist.
import MapikoCore
import SwiftUI

struct ControlesDeVideo: View {
    let capa: CapaDeMapeo
    /// Con la playlist para editarla (el panel) o solo para manejarlo (el modo show).
    var completo = true
    private let proyecto = Proyecto.compartido

    private static let botones: [OrdenDeVideo] = [.anterior, .atrasar, .pausa, .adelantar, .siguiente]

    var body: some View {
        if case .video(let nombre) = capa.contenido {
            let ajustes = capa.video ?? AjustesDeVideo()
            let llave = proyecto.llaveDeVideo(capa.id)
            Section {
                TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                    let e = llave.flatMap { Motor.compartido?.medios.estado($0) }
                    VStack(alignment: .leading, spacing: 8) {
                        LabeledContent {
                            Text(Self.tiempo(e)).monospacedDigit()
                        } label: {
                            Label((e?.archivo ?? nombre), systemImage: e?.enPausa == true ? "pause.fill" : "play.fill")
                                .lineLimit(1)
                        }
                        Aprendible(.ajusteDeCapa(capa: capa.id, .posicionDeVideo), "\(capa.nombre) Video Position") {
                            Deslizador(value: Binding(get: { Self.fraccion(e) }, set: {
                                proyecto.hacer(.ajusteDeCapa(capa: capa.id, .posicionDeVideo), $0)
                            }), in: 0...1)
                        }
                        HStack(spacing: 0) {
                            ForEach(Self.botones, id: \.self) { o in
                                BotonMIDI(.ordenDeVideo(capa: capa.id, o)) {
                                    Image(systemName: o == .pausa ? (e?.enPausa == true ? "play.fill" : "pause.fill") : o.icono)
                                        .font(.title3)
                                        .frame(maxWidth: .infinity, minHeight: 40)
                                }
                                .accessibilityLabel(o == .pausa ? (e?.enPausa == true ? "Play" : "Pause") : o.nombre)
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                }
                Aprendible(.ajusteDeCapa(capa: capa.id, .velocidadDeVideo), "\(capa.nombre) Video Speed") {
                    VStack(alignment: .leading, spacing: 2) {
                        LabeledContent("Speed") {
                            HStack(spacing: 10) {
                                if ajustes.velocidad != 1 {
                                    Button("1×") { velocidad(0.5) }.buttonStyle(.borderless)
                                }
                                Text(String(format: "%.2f×", ajustes.velocidad)).monospacedDigit()
                            }
                        }
                        Deslizador(value: Binding(get: { AjustesDeVideo.perilla(velocidad: ajustes.velocidad) },
                                                  set: { velocidad($0) }), in: 0...1)
                    }
                }
                Picker("When It Ends", selection: Binding(get: { ajustes.alTerminar }, set: { a in
                    cambiarAjustes(nombre) { $0.alTerminar = a }
                })) {
                    ForEach(AlTerminarVideo.allCases, id: \.self) { Text($0.nombre).tag($0) }
                }
                if completo {
                    videoLook
                    playlist(nombre, ajustes, llave: llave)
                }
            } header: {
                Text(completo ? "Video" : "Video · \(capa.nombre)")
            } footer: {
                if completo {
                    Text("When It Ends: Loop repeats the video, Next plays the next one in the playlist, Random picks another, Stop holds the last frame. Tap a video in the playlist to play it now. In MIDI Learn, tap any of these to map it to your controller.")
                }
            }
        }
    }

    /// Tamaño, velocidad, reversa, color y deformación, con música, loops y Motion Presets: el efecto Video Look.
    @ViewBuilder
    private var videoLook: some View {
        if capa.efectos.contains(where: { ($0.ruta as NSString).lastPathComponent == Proyecto.archivoDeVideoLook }) {
            Label("Video Look is in Effects, below: size, speed, scratch (forward or backward, like a DJ), color and warp, each with its own music and loop.",
                  systemImage: "slider.horizontal.3")
                .font(.subheadline)
                .foregroundStyle(Marca.tenue)
        } else {
            Button {
                try? proyecto.ponerVideoLook()
            } label: {
                Label("Add Video Look (Size, Speed, Scratch, Color, Warp)", systemImage: "slider.horizontal.3")
            }
        }
    }

    @ViewBuilder
    private func playlist(_ nombre: String, _ ajustes: AjustesDeVideo, llave: String?) -> some View {
        let lista = ajustes.videos(nombre)
        let actual = llave.flatMap { Motor.compartido?.medios.estado($0)?.archivo } ?? nombre
        ForEach(Array(lista.enumerated()), id: \.offset) { i, v in
            Button {
                if let llave { Motor.compartido?.medios.irA(v, llave) }
            } label: {
                HStack {
                    Image(systemName: v == actual ? "speaker.wave.2.fill" : "film")
                        .foregroundStyle(v == actual ? Marca.lima : Marca.tenue)
                        .frame(width: 24)
                    Text(v).lineLimit(1)
                    Spacer()
                    if v == nombre {
                        Text("Start").font(.caption).foregroundStyle(Marca.tenue)
                    }
                }
            }
            .contextMenu {
                Button("Move Up", systemImage: "arrow.up") { mover(nombre, i, -1) }.disabled(i == 0)
                Button("Move Down", systemImage: "arrow.down") { mover(nombre, i, 1) }.disabled(i == lista.count - 1)
                Button("Remove", systemImage: "trash", role: .destructive) { quitar(nombre, i) }.disabled(v == nombre)
            }
            .swipeActions {
                if v != nombre {
                    Button("Remove", role: .destructive) { quitar(nombre, i) }
                }
            }
        }
        let videos = proyecto.medios.compactMap { m -> String? in
            if case .video(let n) = m { return n } else { return nil }
        }
        Menu {
            ForEach(videos, id: \.self) { v in
                Button(v) { cambiarAjustes(nombre) { $0.lista.append(v) } }
            }
        } label: {
            Label("Add Video to Playlist", systemImage: "plus")
        }
        .disabled(videos.isEmpty)
        if lista.count > 1 {
            Text("Touch and hold a video to move it up or down.").font(.caption).foregroundStyle(Marca.tenue)
        }
    }

    private func velocidad(_ perilla: Double) {
        // Cerca de 1× se queda en 1×.
        let x = abs(perilla - 0.5) < 0.02 ? 0.5 : perilla
        proyecto.hacer(.ajusteDeCapa(capa: capa.id, .velocidadDeVideo), x)
    }

    /// Cambia los ajustes de video de esta superficie. La playlist empieza con el video de la superficie.
    private func cambiarAjustes(_ nombre: String, _ cambio: @escaping (inout AjustesDeVideo) -> Void) {
        proyecto.cambiar { m in
            guard let i = m.indice(capa.id) else { return }
            var a = m.capas[i].video ?? AjustesDeVideo()
            if a.lista.isEmpty { a.lista = [nombre] }
            cambio(&a)
            if a.lista == [nombre] { a.lista = [] }
            m.capas[i].video = a == AjustesDeVideo() ? nil : a
        }
    }

    private func mover(_ nombre: String, _ i: Int, _ dir: Int) {
        cambiarAjustes(nombre) { a in
            guard a.lista.indices.contains(i), a.lista.indices.contains(i + dir) else { return }
            a.lista.swapAt(i, i + dir)
        }
    }

    private func quitar(_ nombre: String, _ i: Int) {
        cambiarAjustes(nombre) { a in
            if a.lista.indices.contains(i) { a.lista.remove(at: i) }
        }
    }

    private static func fraccion(_ e: (archivo: String, segundo: Double, duracion: Double, enPausa: Bool)?) -> Double {
        guard let e, e.duracion > 0, e.segundo.isFinite else { return 0 }
        return min(max(e.segundo / e.duracion, 0), 1)
    }

    private static func tiempo(_ e: (archivo: String, segundo: Double, duracion: Double, enPausa: Bool)?) -> String {
        guard let e, e.segundo.isFinite else { return "–" }
        func mmss(_ s: Double) -> String { String(format: "%d:%02d", Int(s) / 60, Int(s) % 60) }
        return "\(mmss(e.segundo)) / \(mmss(e.duracion))"
    }
}
