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
/// elige sin arriesgarse a moverla; con Select se eligen varias, y lo que se haga en el panel les toca a todas.
/// Dejarla presionada o tocarla dos veces abre su menú; presionada y arrastrada sobre otra, cambia de lugar.
struct TiraDeSuperficies: View {
    @Bindable private var proyecto = Proyecto.compartido
    @State private var menuDe: Int?
    @State private var renombrando: Int?
    @State private var nombre = ""

    var body: some View {
        let ids = Set(proyecto.idsElegidos)
        HStack(spacing: 8) {
            boton("arrow.up", "Raise") { proyecto.cambiar { $0.mover(ids, 1) } }
                .disabled(ids.isEmpty)
            boton("arrow.down", "Lower") { proyecto.cambiar { $0.mover(ids, -1) } }
                .disabled(ids.isEmpty)
            Toggle(isOn: $proyecto.seleccionMultiple) {
                Label("Select", systemImage: "checkmark.circle")
            }
            .toggleStyle(.button)
            .buttonStyle(.bordered)
            .tint(proyecto.seleccionMultiple ? Marca.lima : .white)
            .accessibilityHint("Pick several surfaces to change them together")
            Divider().frame(height: 28)
            ScrollViewReader { lector in
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(proyecto.mapeo.capas.reversed()) { c in
                            ficha(c, ids: ids).id(c.id)
                        }
                        if proyecto.mapeo.capas.isEmpty {
                            Text("No surfaces in this scene yet. Add one in the Surfaces tab.")
                                .font(.subheadline)
                                .foregroundStyle(Marca.tenue)
                        }
                    }
                    .padding(.trailing, 16)
                }
                .scrollIndicators(.hidden)
                .onChange(of: proyecto.seleccion?.id) { _, id in
                    guard let id else { return }
                    withAnimation(.snappy) { lector.scrollTo(id, anchor: .center) }
                }
            }
        }
        .padding(.leading, 16)
        .frame(height: 56)
        .alert("Rename Surface", isPresented: Binding(get: { renombrando != nil }, set: { if !$0 { renombrando = nil } })) {
            TextField("Name", text: $nombre)
            Button("Rename") {
                let n = nombre.trimmingCharacters(in: .whitespaces)
                if let id = renombrando, !n.isEmpty {
                    proyecto.cambiar { m in if let i = m.indice(id) { m.capas[i].nombre = String(n.prefix(40)) } }
                }
                renombrando = nil
            }
            Button("Cancel", role: .cancel) { renombrando = nil }
        }
    }

    private func boton(_ icono: String, _ nombre: String, _ hacer: @escaping () -> Void) -> some View {
        Button(action: hacer) {
            Image(systemName: icono).font(.body.weight(.semibold)).frame(width: 30, height: 28)
        }
        .buttonStyle(.bordered)
        .tint(.white)
        .accessibilityLabel(nombre)
    }

    private func ficha(_ c: CapaDeMapeo, ids: Set<Int>) -> some View {
        let principal = proyecto.seleccion?.id == c.id
        let elegida = ids.contains(c.id)
        return HStack(spacing: 0) {
            Button {
                if proyecto.seleccionMultiple {
                    proyecto.alternarEnSeleccion(c.id)
                } else {
                    proyecto.seleccion = Toque(c.id)
                }
            } label: {
                HStack(spacing: 6) {
                    if proyecto.seleccionMultiple {
                        Image(systemName: elegida ? "checkmark.circle.fill" : "circle")
                    }
                    Image(systemName: c.oculta ? "eye.slash" : c.superficie.forma.icono)
                    Text(c.nombre).lineLimit(1)
                    if c.vinculo != nil { Image(systemName: "link").font(.caption2).accessibilityLabel("Linked") }
                }
                .font(.subheadline.weight(elegida ? .semibold : .regular))
                .foregroundStyle(principal ? Color.black : (c.oculta ? Marca.tenue : .white))
                .padding(.leading, 14)
                .frame(minHeight: 40)
                .contentShape(.rect)
            }
            .simultaneousGesture(TapGesture(count: 2).onEnded { menuDe = c.id })
            // El candado, a un toque: cerrado, los dedos ya no mueven la superficie.
            Button { alternarCandado(c, ids: ids) } label: {
                Image(systemName: c.bloqueada ? "lock.fill" : "lock.open")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(principal ? Color.black.opacity(c.bloqueada ? 1 : 0.5) : (c.bloqueada ? Marca.lima : Marca.tenue))
                    .frame(width: 44, height: 40)
                    .contentShape(.rect)
            }
            .accessibilityLabel(c.bloqueada ? "Unlock \(c.nombre)" : "Lock \(c.nombre)")
        }
        .background(principal ? Marca.lima : (elegida ? Marca.lima.opacity(0.3) : Marca.fila), in: Capsule())
        .overlay(Capsule().stroke(elegida && !principal ? Marca.lima : .clear, lineWidth: 1.5))
        .contentShape(Capsule())
        .buttonStyle(.plain)
        .contextMenu { acciones(c, ids: ids) }
        // Dejarla presionada y arrastrarla sobre otra la pone en su lugar (la tira va de la de adelante a la de atrás).
        .draggable(String(c.id))
        .dropDestination(for: String.self) { items, _ in
            guard let id = items.first.flatMap({ Int($0) }), id != c.id else { return false }
            var orden = proyecto.mapeo.capas.reversed().map(\.id)
            guard let destino = orden.firstIndex(of: c.id), let desde = orden.firstIndex(of: id) else { return false }
            orden.remove(at: desde)
            orden.insert(id, at: destino)
            proyecto.cambiar { $0.ordenar(orden.reversed()) }
            return true
        }
        .popover(isPresented: Binding(get: { menuDe == c.id }, set: { if !$0 { menuDe = nil } })) {
            List { acciones(c, ids: ids) }
                .listStyle(.insetGrouped)
                .frame(minWidth: 280, minHeight: 470)
                .presentationCompactAdaptation(.popover)
        }
        .accessibilityAddTraits(elegida ? .isSelected : [])
        .accessibilityHint("Double-tap and hold, or tap twice, for more")
    }

    /// Pone o quita el candado. Si es parte de la selección, les toca a todas las elegidas.
    private func alternarCandado(_ c: CapaDeMapeo, ids: Set<Int>) {
        let todas = ids.contains(c.id) ? ids : [c.id]
        proyecto.cambiar { m in for i in m.capas.indices where todas.contains(m.capas[i].id) { m.capas[i].bloqueada = !c.bloqueada } }
    }

    /// Lo del menú de una superficie. Si es parte de la selección, le toca a todas las elegidas.
    @ViewBuilder
    private func acciones(_ c: CapaDeMapeo, ids: Set<Int>) -> some View {
        let todas = ids.contains(c.id) ? ids : [c.id]
        let varias = todas.count > 1
        let hecho = { menuDe = nil }
        Section(varias ? "\(todas.count) surfaces" : c.nombre) {
            Button("Raise", systemImage: "arrow.up") { proyecto.cambiar { $0.mover(todas, 1) }; hecho() }
            Button("Lower", systemImage: "arrow.down") { proyecto.cambiar { $0.mover(todas, -1) }; hecho() }
            Button("Bring to Front", systemImage: "square.3.layers.3d.top.filled") { proyecto.cambiar { $0.llevar(todas, arriba: true) }; hecho() }
            Button("Send to Back", systemImage: "square.3.layers.3d.bottom.filled") { proyecto.cambiar { $0.llevar(todas, arriba: false) }; hecho() }
        }
        Section {
            Button(c.oculta ? "Show" : "Hide", systemImage: c.oculta ? "eye" : "eye.slash") {
                let ocultar = !c.oculta
                proyecto.cambiar { m in for i in m.capas.indices where todas.contains(m.capas[i].id) { m.capas[i].oculta = ocultar } }
                hecho()
            }
            Button(c.bloqueada ? "Unlock" : "Lock", systemImage: c.bloqueada ? "lock.open" : "lock") {
                alternarCandado(c, ids: ids)
                hecho()
            }
            Button("Duplicate", systemImage: "plus.square.on.square") {
                var nuevas: [Int] = []
                proyecto.cambiar { m in
                    for id in m.capas.map(\.id) where todas.contains(id) { if let n = m.duplicar(id) { nuevas.append(n) } }
                }
                if let ultima = nuevas.last {
                    proyecto.seleccion = Toque(ultima)
                    if proyecto.seleccionMultiple { proyecto.elegidas = Set(nuevas.dropLast()) }
                }
                hecho()
            }
            if !varias {
                Button("Rename…", systemImage: "character.cursor.ibeam") {
                    nombre = c.nombre
                    renombrando = c.id
                    hecho()
                }
            }
        }
        Section {
            if proyecto.seleccionMultiple {
                Button(ids.contains(c.id) ? "Remove from Selection" : "Add to Selection",
                       systemImage: ids.contains(c.id) ? "minus.circle" : "plus.circle") {
                    proyecto.alternarEnSeleccion(c.id)
                    hecho()
                }
            } else {
                Button("Select Several", systemImage: "checkmark.circle") {
                    proyecto.seleccionMultiple = true
                    if proyecto.seleccion?.id != c.id { proyecto.alternarEnSeleccion(c.id) }
                    hecho()
                }
            }
            Button("Select All", systemImage: "checkmark.circle.fill") {
                proyecto.seleccionMultiple = true
                proyecto.seleccion = Toque(c.id)
                proyecto.elegidas = Set(proyecto.mapeo.capas.map(\.id)).subtracting([c.id])
                hecho()
            }
        }
        Section {
            Button(varias ? "Delete \(todas.count) Surfaces" : "Delete", systemImage: "trash", role: .destructive) {
                proyecto.cambiar { m in for id in todas { m.borrar(id) } }
                hecho()
            }
        }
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
    @State private var menuDe: Int?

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
                // La escena de antes o la que sigue de la que está al aire, directo al aire.
                HStack(spacing: 6) {
                    BotonMIDI(.escenaAnterior) {
                        Label("Previous Scene", systemImage: "chevron.left").labelStyle(.iconOnly)
                            .frame(maxWidth: .infinity, minHeight: 30)
                    }
                    BotonMIDI(.escenaSiguiente) {
                        Label("Next Scene", systemImage: "chevron.right").labelStyle(.iconOnly)
                            .frame(maxWidth: .infinity, minHeight: 30)
                    }
                }
                .buttonStyle(.bordered)
                .tint(.white)
                .frame(width: 132)
                .disabled(escenas.lista.count < 2 && !proyecto.aprendiendoMIDI)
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
                .overlay {
                    if !proyecto.vistaPrevia {
                        ZStack {
                            Color.black
                            Label("Preview Off", systemImage: "eye.slash").font(.caption).foregroundStyle(Marca.tenue)
                        }
                    }
                }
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
        .background(proyecto.porAprender == .escena(e.id) ? Marca.aprendiendo : Color.clear, in: .rect(cornerRadius: 10))
        .contentShape(Rectangle())
        // Con "Aprender MIDI", tocarla la elige para mandarla al aire con un pad.
        .onTapGesture { proyecto.eligiendoControl ? proyecto.elegir(.escena(e.id)) : proyecto.editar(e.id) }
        .simultaneousGesture(TapGesture(count: 2).onEnded { menuDe = e.id })
        .contextMenu { acciones(e) }
        .popover(isPresented: Binding(get: { menuDe == e.id }, set: { if !$0 { menuDe = nil } })) {
            List { acciones(e) }
                .listStyle(.insetGrouped)
                .frame(minWidth: 280, minHeight: 470)
                .presentationCompactAdaptation(.popover)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(e.nombre)\(alAire ? ", live" : "")\(editada ? ", editing" : "")")
        .accessibilityAddTraits(.isButton)
    }

    /// Lo del menú de una escena: al dejarla presionada o al tocarla dos veces.
    @ViewBuilder
    private func acciones(_ e: Escena) -> some View {
        let escenas = proyecto.escenas
        let editada = e.id == escenas.editada
        let alAire = e.id == escenas.alAire
        let i = escenas.indice(e.id) ?? 0
            Button("Go Live", systemImage: "play.fill") { proyecto.ponerAlAire(e.id); menuDe = nil }
                .disabled(alAire)
            Button("Edit", systemImage: "pencil") { proyecto.editar(e.id); menuDe = nil }
                .disabled(editada)
            Button("Duplicate", systemImage: "plus.square.on.square") { proyecto.clonarEscena(e.id); menuDe = nil }
            Button("Rename…", systemImage: "character.cursor.ibeam") {
                nombre = e.nombre
                renombrando = e
                menuDe = nil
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
            Button("Move Left", systemImage: "arrow.left") { proyecto.moverEscena(e.id, -1); menuDe = nil }
                .disabled(i == 0)
            Button("Move Right", systemImage: "arrow.right") { proyecto.moverEscena(e.id, 1); menuDe = nil }
                .disabled(i == escenas.lista.count - 1)
            Button("Delete", systemImage: "trash", role: .destructive) { porBorrar = e; menuDe = nil }
                .disabled(escenas.lista.count == 1)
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
        case .pintura: .orange
        case .generador: .cyan
        case .blanco: .white
        case .alineacion, .nada: .gray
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
