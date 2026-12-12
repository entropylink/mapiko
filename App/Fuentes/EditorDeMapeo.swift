// El editor: el cuadro del proyector a escala con el contenido dibujado (la vista previa), la foto de fondo
// y, encima, los contornos y los puntos que se arrastran. Al arrastrar un punto, la lupa enseña lo que tapa el dedo. Las reglas de qué toca el dedo, la soldadura y el imán están
// en MapikoCore (Mapeo.swift) y se prueban en Windows; aquí solo se traducen toques a pixeles del proyector.
import MapikoCore
import PhotosUI
import SwiftUI
import UIKit

private nonisolated let lima = Marca.lima

struct EditorDeMapeo: View {
    @Bindable private var proyecto = Proyecto.compartido
    @State private var tocando = false
    @State private var activo: Activo?
    @State private var deADiez = false

    /// Un arrastre en curso: la regla de MapikoCore, el mapeo de antes (para deshacer) y dónde empezó.
    private struct Activo {
        let arrastre: Arrastre
        let antes: Mapeo
        let inicio: Punto
        var movido = false
    }

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                let l = proyecto.mapeo.lienzo
                let escala = min(Double(geo.size.width) / l.x, Double(geo.size.height) / l.y)
                lienzo(escala: escala)
                    .frame(width: CGFloat(l.x * escala), height: CGFloat(l.y * escala))
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
            .overlay {
                if proyecto.mapeo.capas.isEmpty {
                    ContentUnavailableView("La pared está vacía", systemImage: "square.dashed",
                                           description: Text("Agrega un cuadro, un triángulo o un círculo en la pestaña Superficies."))
                        .allowsHitTesting(false)
                }
            }
            if !proyecto.show.modoShow {
                controles
            }
        }
    }

    private func lienzo(escala: Double) -> some View {
        let mapeo = proyecto.mapeo
        let seleccion = proyecto.seleccion
        return ZStack {
            PreviaMetal()
            if !proyecto.vistaPrevia {
                Color.black
            } else if Vigilante.compartido.vistaPreviaEnPausa {
                Text("Vista previa en pausa por calor. El proyector sigue.")
                    .padding(8)
                    .background(.black.opacity(0.7), in: .rect(cornerRadius: 6))
                    .foregroundStyle(.orange)
                    .allowsHitTesting(false)
            }
            if let fondo = proyecto.fondo {
                Image(uiImage: fondo)
                    .resizable()
                    .opacity(proyecto.fondoOpacidad)
                    .allowsHitTesting(false)
            }
            if !proyecto.show.modoShow {
                Canvas { ctx, _ in
                    Self.dibujarGuias(&ctx, mapeo: mapeo, seleccion: seleccion, escala: escala)
                }
                .allowsHitTesting(false)
            }
        }
        .overlay(Rectangle().stroke(Color(white: 0.35), lineWidth: 1))
        .overlay(alignment: .topLeading) {
            if let p = puntoArrastrado() {
                // Arriba del dedo; si no cabe, abajo.
                let (x, y) = (p.x * escala, p.y * escala)
                let lado = Double(Lupa.lado)
                Lupa(punto: p, escala: escala)
                    .position(x: x, y: y - lado / 2 - 70 < 0 ? y + lado / 2 + 70 : y - lado / 2 - 70)
                    .allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { g in mover(g, escala: escala) }
                .onEnded { _ in soltar() }
        )
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { tecla in
            let n = tecla.modifiers.contains(.shift) ? 10.0 : 1.0
            switch tecla.key {
            case .leftArrow: empujar(-n, 0)
            case .rightArrow: empujar(n, 0)
            case .upArrow: empujar(0, -n)
            default: empujar(0, n)
            }
            return .handled
        }
    }

    /// Dónde está el punto que se arrastra, para la lupa. `nil` si no se arrastra un punto.
    private func puntoArrastrado() -> Punto? {
        guard let a = activo, a.movido, let punto = a.arrastre.toque.punto,
              let s = proyecto.mapeo.capa(a.arrastre.toque.id)?.superficie else { return nil }
        switch punto {
        case .esquina(let k):
            return s.pts.indices.contains(k) ? s.pts[k] : nil
        case .malla(let i, let j):
            guard let m = s.malla, i < m.nx, j < m.ny else { return nil }
            return s.posMalla(i, j)
        }
    }

    // MARK: Toques

    private func mover(_ g: DragGesture.Value, escala: Double) {
        let p = Punto(Double(g.location.x) / escala, Double(g.location.y) / escala)
        if !tocando {
            tocando = true
            let inicio = Punto(Double(g.startLocation.x) / escala, Double(g.startLocation.y) / escala)
            // 28 puntos de radio para un dedo, convertidos a pixeles del proyector.
            let toque = proyecto.mapeo.tocar(inicio, radio: 28 / escala, elegida: proyecto.seleccion?.id)
            proyecto.seleccion = toque
            if let toque, let a = Arrastre(proyecto.mapeo, toque) {
                activo = Activo(arrastre: a, antes: proyecto.mapeo, inicio: inicio)
            }
            return
        }
        guard var a = activo else { return }
        let d = p - a.inicio
        if !a.movido {
            // Un toque que apenas se mueve es para elegir, no para arrastrar.
            guard ((d * d).sum()).squareRoot() * escala >= 3 else { return }
            a.movido = true
            activo = a
        }
        let arrastre = a.arrastre
        proyecto.mover { m in arrastre.aplicar(d, en: &m, iman: 14 / escala) }
    }

    private func soltar() {
        if let a = activo, a.movido { proyecto.soltar(antes: a.antes) }
        activo = nil
        tocando = false
    }

    /// Flechas: mueven el punto elegido, o la superficie entera si no hay punto, con sus esquinas soldadas.
    private func empujar(_ dx: Double, _ dy: Double) {
        guard let sel = proyecto.seleccion, let a = Arrastre(proyecto.mapeo, sel) else { return }
        let paso = deADiez ? 10.0 : 1.0
        proyecto.cambiar(clave: "empuje \(sel)") { m in a.aplicar(Punto(dx * paso, dy * paso), en: &m) }
    }

    // MARK: Controles

    /// La barra de abajo: qué está elegido, las flechas para afinar (se dejan apretadas para seguir moviendo)
    /// y lo que cambia cómo se ve el lienzo. Deshacer y rehacer van arriba, en la barra de la app.
    private var controles: some View {
        // Si cabe, todo en un renglón; si no (iPad en vertical), lo elegido arriba y los interruptores solo con ícono.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                lectura.frame(minWidth: 200, maxWidth: .infinity, alignment: .leading)
                flechas
                separador
                interruptores(conNombre: true)
            }
            VStack(alignment: .leading, spacing: 6) {
                lectura
                HStack(spacing: 8) {
                    flechas
                    Spacer(minLength: 4)
                    interruptores(conNombre: false)
                }
            }
        }
        .buttonStyle(.bordered)
        .padding(8)
        .background(Marca.alto, in: .rect(cornerRadius: 16))
    }

    private var lectura: some View {
        Text(descripcion)
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(proyecto.seleccion == nil ? Marca.tenue : .white)
            .lineLimit(1)
            .truncationMode(.middle)
            .padding(.leading, 6)
    }

    private var flechas: some View {
        HStack(spacing: 4) {
            HStack(spacing: 4) {
                flecha("arrow.left", "Izquierda", -1, 0)
                flecha("arrow.up", "Arriba", 0, -1)
                flecha("arrow.down", "Abajo", 0, 1)
                flecha("arrow.right", "Derecha", 1, 0)
            }
            .disabled(proyecto.seleccion == nil)
            .opacity(proyecto.seleccion == nil ? 0.4 : 1)
            Toggle(isOn: $deADiez) {
                Text("×10").font(.subheadline.weight(.semibold)).frame(minWidth: 30, minHeight: 30)
            }
            .toggleStyle(.button)
            .fixedSize()
            .help("Cada flecha mueve 10 pixeles en vez de 1")
        }
    }

    private var separador: some View {
        Divider().frame(height: 28)
    }

    @ViewBuilder
    private func interruptores(conNombre: Bool) -> some View {
        HStack(spacing: 6) {
            interruptor("Soldar", "link", $proyecto.soldar, ayuda: "Dos esquinas en el mismo lugar se mueven juntas")
            interruptor("Previa", "eye", $proyecto.vistaPrevia, ayuda: "Ver el contenido en el iPad. Apágala para ahorrar batería en un show")
            FotoDeFondo()
        }
        .labelStyle(ConNombre(visible: conNombre))
        .fixedSize()
    }

    private func interruptor(_ nombre: String, _ icono: String, _ valor: Binding<Bool>, ayuda: String) -> some View {
        Toggle(isOn: valor) {
            Label(nombre, systemImage: icono).font(.subheadline).frame(minHeight: 30)
        }
        .toggleStyle(.button)
        .help(ayuda)
    }

    private var descripcion: String {
        guard let sel = proyecto.seleccion, let c = proyecto.mapeo.capa(sel.id) else { return "Toca una superficie para elegirla" }
        switch sel.punto {
        case .esquina(let k):
            guard c.superficie.pts.indices.contains(k) else { return c.nombre }
            let p = c.superficie.pts[k]
            let que = switch c.superficie.forma {
            case .linea: "extremo"
            case .mascara: "punto"
            default: "esquina"
            }
            return "\(c.nombre) · \(que) \(k + 1) · \(Int(p.x.rounded())), \(Int(p.y.rounded())) px"
        case .malla(let i, let j):
            return "\(c.nombre) · malla \(i + 1),\(j + 1)"
        case nil:
            return c.bloqueada ? "\(c.nombre) · con candado" : "\(c.nombre) · entera"
        }
    }

    private func flecha(_ icono: String, _ nombre: String, _ dx: Double, _ dy: Double) -> some View {
        BotonQueRepite {
            empujar(dx, dy)
        } etiqueta: {
            Image(systemName: icono)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
        }
        .accessibilityLabel(nombre)
        .help("\(nombre). Déjala apretada para seguir moviendo")
    }

    // MARK: Guías

    /// Contornos de todas las superficies visibles; la elegida en lima con sus esquinas y su malla.
    /// En la lupa van sin puntos, para no tapar el lugar exacto. En una máscara, los picos son cuadrados.
    // nonisolated: Canvas puede llamar a su dibujo fuera del hilo principal.
    fileprivate nonisolated static func dibujarGuias(_ ctx: inout GraphicsContext, mapeo: Mapeo, seleccion: Toque?,
                                                     escala: Double, conPuntos: Bool = true) {
        func v(_ p: Punto) -> CGPoint { CGPoint(x: p.x * escala, y: p.y * escala) }
        for c in mapeo.capas where !c.oculta {
            let elegida = c.id == seleccion?.id
            var contorno = Path()
            contorno.addLines(c.superficie.contorno().map(v))
            contorno.closeSubpath()
            let estilo = StrokeStyle(lineWidth: elegida ? 2 : 1, dash: c.bloqueada ? [6, 4] : [])
            ctx.stroke(contorno, with: .color(elegida ? lima : Color.white.opacity(0.55)), style: estilo)
            guard elegida, conPuntos else { continue }
            if let m = c.superficie.malla {
                for j in 0..<m.ny {
                    for i in 0..<m.nx {
                        let q = v(c.superficie.posMalla(i, j))
                        let marcado = seleccion?.punto == .malla(i, j)
                        let r: CGFloat = marcado ? 7 : 5
                        ctx.fill(Path(CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)),
                                 with: .color(marcado ? lima : Color.white.opacity(0.8)))
                    }
                }
            }
            let picos = c.superficie.forma == .mascara ? c.superficie.picosCompletos : []
            for (k, p) in c.superficie.pts.enumerated() {
                let q = v(p)
                let marcado = seleccion?.punto == .esquina(k)
                let r: CGFloat = marcado ? 12 : 9
                let caja = CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)
                let figura = picos.indices.contains(k) && picos[k] ? Path(caja) : Path(ellipseIn: caja)
                ctx.fill(figura, with: .color(marcado ? lima : Color.white))
                ctx.stroke(figura, with: .color(.black), lineWidth: 1)
            }
        }
    }
}

/// Lo que tapa el dedo, cuatro veces más grande, con una cruz en el punto exacto: el contenido, la foto de fondo
/// y los contornos, centrados en el punto que se arrastra.
private struct Lupa: View {
    static let lado: CGFloat = 150
    static let aumento = 4.0
    let punto: Punto
    let escala: Double

    var body: some View {
        let proyecto = Proyecto.compartido
        let e = escala * Self.aumento
        let ancho = Double(Self.lado) / e
        let l = proyecto.mapeo.lienzo
        let mapeo = proyecto.mapeo
        let seleccion = proyecto.seleccion
        let (dx, dy) = (Double(Self.lado) / 2 - punto.x * e, Double(Self.lado) / 2 - punto.y * e)
        ZStack {
            Color.black
            if proyecto.vistaPrevia {
                PreviaMetal(zona: CGRect(x: punto.x - ancho / 2, y: punto.y - ancho / 2, width: ancho, height: ancho))
            }
            if let fondo = proyecto.fondo {
                Image(uiImage: fondo)
                    .resizable()
                    .opacity(proyecto.fondoOpacidad)
                    .frame(width: l.x * e, height: l.y * e)
                    .position(x: l.x * e / 2 + dx, y: l.y * e / 2 + dy)
            }
            Canvas { ctx, tam in
                var guias = ctx
                guias.translateBy(x: dx, y: dy)
                EditorDeMapeo.dibujarGuias(&guias, mapeo: mapeo, seleccion: seleccion, escala: e, conPuntos: false)
                let m = tam.width / 2
                var cruz = Path()
                cruz.move(to: CGPoint(x: m, y: m - 18))
                cruz.addLine(to: CGPoint(x: m, y: m + 18))
                cruz.move(to: CGPoint(x: m - 18, y: m))
                cruz.addLine(to: CGPoint(x: m + 18, y: m))
                ctx.stroke(cruz, with: .color(Color(red: 1, green: 0.176, blue: 0.435)), lineWidth: 1)
            }
        }
        .frame(width: Self.lado, height: Self.lado)
        .clipShape(Circle())
        .overlay(Circle().stroke(Color.white, lineWidth: 2))
        .shadow(radius: 6)
    }
}

/// La vista previa en Metal (ver VistaPrevia en Salida.swift), dentro de SwiftUI. Con `zona`, solo esa parte del lienzo.
private struct PreviaMetal: UIViewRepresentable {
    var zona: CGRect?

    func makeUIView(context: Context) -> VistaPrevia {
        VistaPrevia(frame: .zero)
    }

    func updateUIView(_ vista: VistaPrevia, context: Context) {
        vista.zona = zona
    }
}

/// La foto de la pared para trazar encima: elegirla, su opacidad y quitarla. Nunca sale por el proyector.
private struct FotoDeFondo: View {
    @Bindable private var proyecto = Proyecto.compartido
    @State private var abierta = false
    @State private var foto: PhotosPickerItem?

    var body: some View {
        Toggle(isOn: $abierta) {
            Label("Foto", systemImage: "photo").font(.subheadline).frame(minHeight: 30)
        }
        .toggleStyle(.button)
        .help("Foto de la pared para trazar encima")
        .popover(isPresented: $abierta) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Foto de fondo").font(.headline)
                Text("Tómala parado junto al proyector, apuntando a la pared, y traza encima. Solo se ve en el iPad.")
                    .font(.subheadline)
                    .foregroundStyle(Marca.tenue)
                    .fixedSize(horizontal: false, vertical: true)
                PhotosPicker(selection: $foto, matching: .images) {
                    Label(proyecto.fondo == nil ? "Elegir foto…" : "Cambiar foto…", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Marca.fondo)
                if proyecto.fondo != nil {
                    VStack(alignment: .leading, spacing: 4) {
                        LabeledContent("Opacidad", value: "\(Int((proyecto.fondoOpacidad * 100).rounded())) %")
                        Slider(value: $proyecto.fondoOpacidad, in: 0...1, onEditingChanged: { editando in
                            if !editando { proyecto.guardar() }
                        })
                    }
                    Button("Quitar foto", systemImage: "trash", role: .destructive) { proyecto.quitarFondo() }
                }
            }
            .padding(20)
            .frame(width: 320)
        }
        .onChange(of: foto) { cargar() }
    }

    private func cargar() {
        guard let item = foto else { return }
        Task {
            do {
                if let datos = try await item.loadTransferable(type: Data.self) {
                    try proyecto.ponerFondo(datos)
                }
            } catch {
                proyecto.falla = "No se pudo poner la foto: \(error.localizedDescription)"
            }
            foto = nil
        }
    }
}

/// Ícono con nombre si cabe; solo el ícono si no. El nombre se queda para VoiceOver y el puntero.
private struct ConNombre: LabelStyle {
    let visible: Bool

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        if visible {
            HStack(spacing: 6) {
                configuration.icon
                configuration.title
            }
        } else {
            configuration.icon
        }
    }
}
