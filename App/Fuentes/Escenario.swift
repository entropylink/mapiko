// Lo que va abajo de la vista previa: una tira con las superficies (para elegirlas sin tocar el lienzo, donde un
// toque puede moverlas) y otra con las escenas, lo que sale al aire y el botón para mandar la editada al proyector.
import MapikoCore
import SwiftUI

extension TipoDeTransicion {
    var nombre: String {
        switch self {
        case .corte: "Cut"
        case .fundido: "Crossfade"
        case .negro: "Fade Through Black"
        case .destello: "Flash"
        case .izquierda: "Slide Left"
        case .derecha: "Slide Right"
        case .arriba: "Slide Up"
        case .abajo: "Slide Down"
        }
    }

    var icono: String {
        switch self {
        case .corte: "scissors"
        case .fundido: "circle.lefthalf.filled"
        case .negro: "moon.fill"
        case .destello: "bolt.fill"
        case .izquierda: "arrow.left"
        case .derecha: "arrow.right"
        case .arriba: "arrow.up"
        case .abajo: "arrow.down"
        }
    }
}

extension Forma {
    var icono: String {
        switch self {
        case .cuadro: "square"
        case .triangulo: "triangle"
        case .circulo: "circle"
        case .linea: "line.diagonal"
        case .mascara: "scissors"
        }
    }
}

// MARK: Superficies

/// Todas las superficies y máscaras de la escena editada, de la de hasta arriba a la de hasta abajo. Tocar una la
/// elige sin arriesgarse a moverla.
struct TiraDeSuperficies: View {
    private let proyecto = Proyecto.compartido

    var body: some View {
        ScrollViewReader { lector in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(proyecto.mapeo.capas.reversed()) { c in
                        ficha(c).id(c.id)
                    }
                    if proyecto.mapeo.capas.isEmpty {
                        Text("No surfaces in this scene yet. Add one in the Surfaces tab.")
                            .font(.subheadline)
                            .foregroundStyle(Marca.tenue)
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
            .frame(height: 52)
            .onChange(of: proyecto.seleccion?.id) { _, id in
                guard let id else { return }
                withAnimation(.snappy) { lector.scrollTo(id, anchor: .center) }
            }
        }
    }

    private func ficha(_ c: CapaDeMapeo) -> some View {
        let elegida = proyecto.seleccion?.id == c.id
        return Button {
            proyecto.seleccion = Toque(c.id)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: c.oculta ? "eye.slash" : c.superficie.forma.icono)
                Text(c.nombre).lineLimit(1)
                if c.bloqueada { Image(systemName: "lock.fill").font(.caption2) }
            }
            .font(.subheadline.weight(elegida ? .semibold : .regular))
            .foregroundStyle(elegida ? Color.black : (c.oculta ? Marca.tenue : .white))
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .background(elegida ? Marca.lima : Marca.fila, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(elegida ? .isSelected : [])
    }
}

// MARK: Escenas

/// Las escenas. Tocar una la abre en el editor sin cambiar el proyector; "Go Live" la manda al aire con su
/// transición. El monitor de la izquierda enseña siempre lo que está saliendo.
struct TiraDeEscenas: View {
    private let proyecto = Proyecto.compartido
    @State private var renombrando: Escena?
    @State private var nombre = ""
    @State private var porBorrar: Escena?

    private static let duraciones: [Double] = [0.25, 0.5, 1, 1.5, 2, 3, 5]

    var body: some View {
        let escenas = proyecto.escenas
        let editada = escenas.escena(escenas.editada)
        HStack(alignment: .center, spacing: 14) {
            monitor
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    proyecto.ponerAlAire(escenas.editada)
                } label: {
                    Label(proyecto.editandoAlAire ? "On Air" : "Go Live", systemImage: proyecto.editandoAlAire ? "dot.radiowaves.left.and.right" : "play.fill")
                        .font(.headline)
                        .frame(minWidth: 132, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(proyecto.editandoAlAire ? Color.red.opacity(0.35) : Color.red)
                .disabled(proyecto.editandoAlAire)
                if let e = editada {
                    Text(proyecto.editandoAlAire ? "Changes show live" : "\(e.transicion.tipo.nombre)\(e.transicion.tipo == .corte ? "" : " · \(Self.segundos(e.transicion.duracion))")")
                        .font(.caption)
                        .foregroundStyle(proyecto.editandoAlAire ? Color.red : Marca.tenue)
                }
            }
            Divider().frame(height: 96)
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(escenas.lista) { e in tarjeta(e) }
                    Button {
                        proyecto.agregarEscena()
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "plus").font(.title2)
                            Text("New Scene").font(.caption)
                        }
                        .foregroundStyle(Marca.tenue)
                        .frame(width: 112, height: 63)
                        .background(RoundedRectangle(cornerRadius: 8).strokeBorder(Marca.tenue.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 20)
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Marca.fondo)
        .alert("Rename Scene", isPresented: Binding(get: { renombrando != nil }, set: { if !$0 { renombrando = nil } })) {
            TextField("Name", text: $nombre)
            Button("Rename") {
                if let e = renombrando { proyecto.renombrarEscena(e.id, nombre) }
                renombrando = nil
            }
            Button("Cancel", role: .cancel) { renombrando = nil }
        }
        .confirmationDialog("Delete \(porBorrar?.nombre ?? "")?", isPresented: Binding(get: { porBorrar != nil }, set: { if !$0 { porBorrar = nil } }),
                            titleVisibility: .visible) {
            Button("Delete Scene", role: .destructive) {
                if let e = porBorrar { proyecto.borrarEscena(e.id) }
                porBorrar = nil
            }
        } message: {
            Text("Its surfaces, masks and shaders go with it. This can't be undone.")
        }
    }

    private var monitor: some View {
        VStack(alignment: .leading, spacing: 4) {
            MonitorDePrograma()
                .frame(width: 171, height: 96)
                .clipShape(.rect(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.red, lineWidth: 2))
            HStack(spacing: 5) {
                Circle().fill(Color.red).frame(width: 7, height: 7)
                Text("ON AIR · \(proyecto.escenas.escena(proyecto.escenas.alAire)?.nombre ?? "")")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("On air: \(proyecto.escenas.escena(proyecto.escenas.alAire)?.nombre ?? "")")
    }

    private func tarjeta(_ e: Escena) -> some View {
        let escenas = proyecto.escenas
        let editada = e.id == escenas.editada
        let alAire = e.id == escenas.alAire
        let i = escenas.indice(e.id) ?? 0
        return VStack(alignment: .leading, spacing: 4) {
            Croquis(mapeo: editada ? proyecto.mapeo : e.mapeo)
                .frame(width: 112, height: 63)
                .background(Color.black, in: .rect(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(editada ? Marca.lima : Color.white.opacity(0.12), lineWidth: editada ? 3 : 1))
                .overlay(alignment: .topLeading) {
                    if alAire {
                        Text("LIVE")
                            .font(.caption2.weight(.heavy))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.red, in: Capsule())
                            .padding(5)
                    }
                }
            HStack(spacing: 4) {
                Image(systemName: e.transicion.tipo.icono).font(.caption2).foregroundStyle(Marca.tenue)
                Text(e.nombre).font(.caption.weight(editada ? .semibold : .regular)).lineLimit(1)
            }
            .frame(width: 112, alignment: .leading)
        }
        .contentShape(Rectangle())
        .onTapGesture { proyecto.editar(e.id) }
        .contextMenu {
            Button("Go Live", systemImage: "play.fill") { proyecto.ponerAlAire(e.id) }
                .disabled(alAire)
            Button("Edit", systemImage: "pencil") { proyecto.editar(e.id) }
                .disabled(editada)
            Button("Duplicate", systemImage: "plus.square.on.square") { proyecto.clonarEscena(e.id) }
            Button("Rename…", systemImage: "character.cursor.ibeam") {
                nombre = e.nombre
                renombrando = e
            }
            Menu("Transition In", systemImage: e.transicion.tipo.icono) {
                Picker("Transition", selection: Binding(get: { e.transicion.tipo }, set: { t in
                    proyecto.cambiarTransicion(e.id, Transicion(t, duracion: e.transicion.duracion))
                })) {
                    ForEach(TipoDeTransicion.allCases, id: \.self) { t in
                        Label(t.nombre, systemImage: t.icono).tag(t)
                    }
                }
            }
            Menu("Duration · \(Self.segundos(e.transicion.duracion))", systemImage: "timer") {
                Picker("Duration", selection: Binding(get: { e.transicion.duracion }, set: { d in
                    proyecto.cambiarTransicion(e.id, Transicion(e.transicion.tipo, duracion: d))
                })) {
                    ForEach(Self.duraciones, id: \.self) { d in Text(Self.segundos(d)).tag(d) }
                }
            }
            .disabled(e.transicion.tipo == .corte)
            Button("Move Left", systemImage: "arrow.left") { proyecto.moverEscena(e.id, -1) }
                .disabled(i == 0)
            Button("Move Right", systemImage: "arrow.right") { proyecto.moverEscena(e.id, 1) }
                .disabled(i == escenas.lista.count - 1)
            Button("Delete", systemImage: "trash", role: .destructive) { porBorrar = e }
                .disabled(escenas.lista.count == 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(e.nombre)\(alAire ? ", live" : "")\(editada ? ", editing" : "")")
        .accessibilityAddTraits(.isButton)
    }

    private static func segundos(_ d: Double) -> String {
        d == d.rounded() ? "\(Int(d)) s" : String(format: "%g s", d)
    }
}

/// Un dibujo chico de las superficies de una escena, para reconocerla en la tira sin gastar GPU.
private struct Croquis: View {
    let mapeo: Mapeo

    var body: some View {
        Canvas { ctx, tam in
            let f = min(tam.width / max(mapeo.lienzo.x, 1), tam.height / max(mapeo.lienzo.y, 1))
            for c in mapeo.capas where !c.oculta {
                let pts = c.superficie.contorno(porLado: 4)
                guard let primero = pts.first else { continue }
                var camino = Path()
                camino.move(to: CGPoint(x: primero.x * f, y: primero.y * f))
                for p in pts.dropFirst() { camino.addLine(to: CGPoint(x: p.x * f, y: p.y * f)) }
                camino.closeSubpath()
                if c.superficie.forma == .mascara {
                    ctx.fill(camino, with: .color(.black))
                    ctx.stroke(camino, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                } else {
                    ctx.fill(camino, with: .color(Self.color(c.contenido).opacity(0.55 * c.opacidad + 0.15)))
                    ctx.stroke(camino, with: .color(.white.opacity(0.5)), lineWidth: 0.75)
                }
            }
        }
        .clipShape(.rect(cornerRadius: 8))
    }

    private static func color(_ c: Contenido) -> Color {
        switch c {
        case .shader: Marca.lima
        case .imagen, .video: .white
        case .generador: .cyan
        case .blanco: .white
        case .alineacion: .gray
        }
    }
}

/// Lo que sale por el proyector, en chico (ver VistaPrevia en Salida.swift). Los shaders que ya dibujó el
/// proyector en este cuadro no se vuelven a dibujar: solo se componen otra vez.
private struct MonitorDePrograma: UIViewRepresentable {
    func makeUIView(context: Context) -> VistaPrevia {
        let v = VistaPrevia(frame: .zero)
        v.programa = true
        return v
    }

    func updateUIView(_ vista: VistaPrevia, context: Context) {}
}
