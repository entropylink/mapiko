// El editor: el cuadro del proyector a escala con el contenido dibujado (la vista previa), la foto de fondo
// y, encima, los contornos y los puntos que se arrastran. Al arrastrar un punto, la lupa enseña lo que tapa el dedo. Las reglas de qué toca el dedo, la soldadura y el imán están
// en MapikoCore (Mapeo.swift) y se prueban en Windows; aquí solo se traducen toques a pixeles del proyector.
import MapikoCore
import PhotosUI
import SwiftUI
import UIKit

private nonisolated let lima = Marca.lima
private nonisolated let cian = Marca.cian

struct EditorDeMapeo: View {
    @Bindable private var proyecto = Proyecto.compartido
    @State private var tocando = false
    @State private var activo: Activo?
    @State private var deADiez = false
    /// Acercamiento (1 = el lienzo cabe completo) y cuánto se corrió su centro del centro de la vista, en puntos.
    @State private var zoom = 1.0
    @State private var corrimiento = CGSize.zero
    @State private var tamano = CGSize.zero
    @State private var pellizco: (zoom: Double, corrimiento: CGSize, donde: CGPoint)?
    @State private var paneo: CGSize?
    @State private var inicioDelToque: CGPoint?
    /// El toque que un pellizco interrumpió: lo que reste de él ya no mueve nada.
    @State private var toqueAnulado: CGPoint?
    /// Dos dedos sobre la superficie elegida: la giran, la escalan y la mueven (fuera de ella, mueven el lienzo).
    @State private var enFigura: EnFigura?
    /// La mira: dos líneas que cruzan el lienzo en el punto exacto. Sigue al dedo, al mouse o al punto elegido.
    @AppStorage("mira") private var mira = false
    @State private var dedo: Punto?
    @State private var puntero: Punto?

    /// Move Content: los dedos mueven, giran y acercan lo que muestra la superficie, no la superficie.
    @State private var moviendoContenido = false
    @State private var contenidoEnMano: ContenidoEnMano?
    @State private var eligiendoVinculo = false

    private static let zoomMaximo = 24.0

    /// Un dedo que mueve el contenido: de cuáles superficies, cómo estaba todo y dónde empezó.
    private struct ContenidoEnMano {
        let ids: [Int]
        let antes: Mapeo
        let inicio: Punto
        var movido = false
    }

    /// Un arrastre en curso: la regla de MapikoCore, el mapeo de antes (para deshacer) y dónde empezó.
    private struct Activo {
        let arrastre: Arrastre
        let antes: Mapeo
        let inicio: Punto
        var movido = false
        /// El toque cayó en un +: ya se agregó un punto, y se guarda para deshacer aunque no se mueva.
        var agregado = false
    }

    /// Un gesto de dos dedos sobre una superficie: cómo estaba al empezar y lo que lleva cada dedo.
    private struct EnFigura {
        /// Lleva al mapeo el giro (radianes), la escala y el corrimiento de los dedos.
        let aplicar: (inout Mapeo, Double, Double, Punto) -> Void
        let antes: Mapeo
        var giro = 0.0
        var escala = 1.0
        var corrido = CGPoint.zero
        /// Qué gestos siguen activos (pellizco, giro, paneo): al soltar el último se guarda para deshacer.
        var activos: Set<String> = []
    }

    /// Dónde cae el lienzo en la vista: cuántos puntos de pantalla mide un pixel del proyector y dónde está su esquina.
    private struct Encuadre {
        let escala: Double
        let origen: CGPoint

        func aLienzo(_ p: CGPoint) -> Punto {
            Punto((Double(p.x) - Double(origen.x)) / escala, (Double(p.y) - Double(origen.y)) / escala)
        }

        func aVista(_ p: Punto) -> CGPoint {
            CGPoint(x: Double(origen.x) + p.x * escala, y: Double(origen.y) + p.y * escala)
        }
    }

    private func escalaBase(_ tam: CGSize) -> Double {
        let l = proyecto.mapeo.lienzo
        return min(Double(tam.width) / l.x, Double(tam.height) / l.y)
    }

    private func encuadre(_ tam: CGSize) -> Encuadre {
        let l = proyecto.mapeo.lienzo
        let escala = escalaBase(tam) * zoom
        let x = Double(tam.width) / 2 + Double(corrimiento.width) - l.x * escala / 2
        let y = Double(tam.height) / 2 + Double(corrimiento.height) - l.y * escala / 2
        return Encuadre(escala: escala, origen: CGPoint(x: x, y: y))
    }

    /// El lienzo no se escapa: si es más chico que la vista queda centrado; si es más grande, siempre la llena.
    private func acotar(_ c: CGSize, zoom z: Double) -> CGSize {
        let l = proyecto.mapeo.lienzo
        let escala = escalaBase(tamano) * z
        let mx = max(0, (l.x * escala - Double(tamano.width)) / 2)
        let my = max(0, (l.y * escala - Double(tamano.height)) / 2)
        return CGSize(width: min(max(Double(c.width), -mx), mx), height: min(max(Double(c.height), -my), my))
    }

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                lienzo(encuadre(geo.size), tam: geo.size)
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { t in
                tamano = t
                corrimiento = acotar(corrimiento, zoom: zoom)
            }
            .clipped()
            .overlay {
                if proyecto.mapeo.capas.isEmpty {
                    ContentUnavailableView("The Wall Is Empty", systemImage: "square.dashed",
                                           description: Text("Add a quad, a triangle or a circle in the Surfaces tab."))
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .topTrailing) {
                if !proyecto.show.modoShow, !proyecto.mapeo.capas.isEmpty {
                    controlesDeZoom.padding(8)
                }
            }
            .overlay(alignment: .topLeading) {
                if !proyecto.show.modoShow, let sel = proyecto.seleccion, let a = sel.punto?.ancla,
                   let c = proyecto.mapeo.capa(sel.id), c.superficie.posicion(a.punto) != nil {
                    accionesDePunto(c, a).padding(8)
                }
            }
            if !proyecto.show.modoShow {
                controles
            }
        }
        // En modo show no hay cómo alejarse: se ve el lienzo completo.
        .onChange(of: proyecto.show.modoShow) {
            (zoom, corrimiento) = (1, .zero)
            moviendoContenido = false
        }
        .sheet(isPresented: $eligiendoVinculo) { HojaDeVinculo(capa: proyecto.elegida.flatMap { $0.superficie.forma == .mascara ? nil : $0 }) }
    }

    private func lienzo(_ e: Encuadre, tam: CGSize) -> some View {
        let mapeo = proyecto.mapeo
        let seleccion = proyecto.seleccion
        let l = mapeo.lienzo
        let todo = CGRect(x: e.origen.x, y: e.origen.y, width: l.x * e.escala, height: l.y * e.escala)
        // Solo la parte que se ve pasa por Metal: a 20× el lienzo entero sería una textura imposible.
        let cruce = todo.intersection(CGRect(origin: .zero, size: tam))
        let visible = cruce.isNull || cruce.isEmpty ? CGRect(x: 0, y: 0, width: 1, height: 1) : cruce
        let zona = CGRect(x: (visible.minX - e.origen.x) / e.escala, y: (visible.minY - e.origen.y) / e.escala,
                          width: visible.width / e.escala, height: visible.height / e.escala)
        let editar = !proyecto.show.modoShow
        let enMira = mira && editar ? posicionDeMira : nil
        let moverContenido = moviendoContenido
        return ZStack {
            ZStack {
                PreviaMetal(zona: zona)
                if !proyecto.vistaPrevia {
                    Color.black
                    Label("Preview Off", systemImage: "eye.slash")
                        .font(.subheadline)
                        .foregroundStyle(Marca.tenue)
                        .padding(8)
                } else if Vigilante.compartido.vistaPreviaEnPausa {
                    Text("Preview paused due to heat. The projector keeps running.")
                        .padding(8)
                        .background(.black.opacity(0.7), in: .rect(cornerRadius: 6))
                        .foregroundStyle(.orange)
                }
            }
            .frame(width: visible.width, height: visible.height)
            .position(x: visible.midX, y: visible.midY)
            if let fondo = proyecto.fondo {
                Image(uiImage: fondo)
                    .resizable()
                    .opacity(proyecto.fondoOpacidad)
                    .frame(width: todo.width, height: todo.height)
                    .position(x: todo.midX, y: todo.midY)
            }
            Canvas { ctx, _ in
                ctx.stroke(Path(todo), with: .color(Color(white: 0.35)), lineWidth: 1)
                guard editar else { return }
                var guias = ctx
                guias.translateBy(x: e.origen.x, y: e.origen.y)
                Self.dibujarGuias(&guias, mapeo: mapeo, seleccion: seleccion, escala: e.escala, conPuntos: !moverContenido)
                if let m = enMira {
                    Self.dibujarMira(&ctx, en: e.aVista(m), punto: m, tam: tam)
                }
            }
            if let p = puntoArrastrado() {
                // Arriba del dedo; si no cabe, abajo.
                let q = e.aVista(p)
                let lado = Double(Lupa.lado)
                let y = Double(q.y)
                Lupa(punto: p, escala: e.escala)
                    .position(x: q.x, y: y - lado / 2 - 70 < 0 ? y + lado / 2 + 70 : y - lado / 2 - 70)
            }
        }
        .frame(width: tam.width, height: tam.height)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { g in mover(g, e) }
                .onEnded { _ in soltar() }
        )
        .gesture(Pellizco { estado, escala, donde in
            if !enLaFigura("pellizco", estado, donde, e) { pellizcar(estado, escala, donde) } else { ajustarFigura("pellizco", estado) { $0.escala = Double(escala) } }
        })
        .gesture(GiroConDosDedos { estado, giro, donde in
            if enLaFigura("giro", estado, donde, e) { ajustarFigura("giro", estado) { $0.giro = Double(giro) } }
        })
        .gesture(PaneoConDosDedos { estado, t, donde, dedos in
            if !enLaFigura("paneo", estado, dedos >= 2 ? donde : nil, e) { panear(estado, t) } else { ajustarFigura("paneo", estado) { $0.corrido = t } }
        })
        // La mira también va al proyector, para ver en la pared el punto exacto que se mueve.
        .onChange(of: enMira, initial: true) { _, p in proyecto.miraEnProyector = p }
        .onDisappear { proyecto.miraEnProyector = nil }
        .onContinuousHover { fase in
            switch fase {
            case .active(let p): puntero = mira ? e.aLienzo(p) : nil
            case .ended: puntero = nil
            }
        }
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
        guard let a = activo, a.movido else { return nil }
        return posicion(de: a.arrastre.toque)
    }

    /// Dónde está el punto de un toque (esquina, punto agregado, asa o malla). `nil` si es la superficie entera.
    private func posicion(de toque: Toque?) -> Punto? {
        guard let toque, let punto = toque.punto, let s = proyecto.mapeo.capa(toque.id)?.superficie else { return nil }
        return s.posicion(punto)
    }

    /// Lo que señala la mira: el punto que se arrastra, si no el dedo, si no el mouse, si no el punto elegido.
    private var posicionDeMira: Punto? {
        puntoArrastrado() ?? dedo ?? puntero ?? posicion(de: proyecto.seleccion)
    }

    // MARK: Toques

    private func mover(_ g: DragGesture.Value, _ e: Encuadre) {
        if g.startLocation == toqueAnulado { return }
        // Un toque que el sistema cortó sin avisar (una alerta, el centro de control): este ya es otro.
        if tocando, g.startLocation != inicioDelToque { soltar() }
        let p = e.aLienzo(g.location)
        if !tocando {
            tocando = true
            toqueAnulado = nil
            inicioDelToque = g.startLocation
            let inicio = e.aLienzo(g.startLocation)
            if moviendoContenido {
                tomarContenido(en: inicio)
                return
            }
            // 28 puntos de radio para un dedo, convertidos a pixeles del proyector.
            var toque = proyecto.mapeo.tocar(inicio, radio: 28 / e.escala, elegida: proyecto.seleccion?.id,
                                             punto: proyecto.seleccion?.punto)
            let antes = proyecto.mapeo
            var agregado = false
            if let t = toque, case .agregar(let l, let k) = t.punto {
                // Un +: el punto nuevo aparece ahí y el mismo dedo ya lo arrastra.
                if proyecto.mapeo.capa(t.id)?.bloqueada == true { return }
                var nuevo: PuntoDeControl?
                proyecto.mover { m in nuevo = m.agregar(t.id, lado: l, tramo: k) }
                toque = Toque(t.id, nuevo)
                agregado = nuevo != nil
            }
            // Si cae en una de las superficies elegidas, las demás elegidas se mueven con ella.
            let elegidas = proyecto.idsElegidos
            let junto = toque.map { elegidas.contains($0.id) } ?? false ? elegidas : []
            // Las manijas giran o escalan la superficie, pero lo elegido sigue siendo la superficie entera.
            proyecto.seleccion = toque.map { $0.punto?.esManija == true ? Toque($0.id) : $0 }
            if let toque, let a = Arrastre(proyecto.mapeo, toque, desde: inicio, junto: junto) {
                activo = Activo(arrastre: a, antes: antes, inicio: inicio, agregado: agregado)
            } else if toque == nil, zoom > 1 {
                // Con zoom, arrastrar donde no hay nada recorre el lienzo.
                paneo = corrimiento
            }
            return
        }
        if let c = paneo {
            corrimiento = acotar(CGSize(width: c.width + g.translation.width, height: c.height + g.translation.height), zoom: zoom)
            return
        }
        if var h = contenidoEnMano {
            let d = p - h.inicio
            guard h.movido || ((d * d).sum()).squareRoot() * e.escala >= 3 else { return }
            h.movido = true
            contenidoEnMano = h
            let pared = proyecto.pared
            proyecto.mover { m in m.moverContenido(h.ids, antes: h.antes, de: h.inicio, a: p, pared: pared) }
            return
        }
        if mira { dedo = p }
        guard var a = activo else { return }
        let d = p - a.inicio
        if !a.movido {
            // Un toque que apenas se mueve es para elegir, no para arrastrar.
            guard ((d * d).sum()).squareRoot() * e.escala >= 3 else { return }
            a.movido = true
            activo = a
        }
        let arrastre = a.arrastre
        proyecto.mover { m in arrastre.aplicar(d, en: &m, iman: 14 / e.escala) }
    }

    /// Move Content: el dedo toma lo que muestra la elegida o, si cae en otra, lo de esa. Fuera, recorre el lienzo.
    private func tomarContenido(en p: Punto) {
        let mapeo = proyecto.mapeo
        let debajo = mapeo.capas.reversed().filter { !$0.oculta && $0.contenido.seAcomoda && $0.superficie.contiene(p, holgura: 0) }
        guard let c = debajo.first(where: { $0.id == proyecto.seleccion?.id }) ?? debajo.first else {
            if zoom > 1 { paneo = corrimiento }
            return
        }
        if !proyecto.idsElegidos.contains(c.id) || proyecto.seleccion?.punto != nil { proyecto.seleccion = Toque(c.id) }
        contenidoEnMano = ContenidoEnMano(ids: proyecto.idsElegidos, antes: mapeo, inicio: p)
    }

    private func soltar() {
        if let a = activo, a.movido || a.agregado { proyecto.soltar(antes: a.antes) }
        if let h = contenidoEnMano, h.movido { proyecto.soltar(antes: h.antes) }
        contenidoEnMano = nil
        activo = nil
        tocando = false
        paneo = nil
        dedo = nil
        inicioDelToque = nil
    }

    /// Cuando entra un segundo dedo, el primero deja lo que movía (vuelve a como estaba) y manda el pellizco.
    private func anularToque() {
        if let a = activo, a.movido || a.agregado { proyecto.mover { $0 = a.antes } }
        if let h = contenidoEnMano, h.movido { proyecto.mover { $0 = h.antes } }
        contenidoEnMano = nil
        if tocando { toqueAnulado = inicioDelToque }
        activo = nil
        tocando = false
        paneo = nil
        dedo = nil
    }

    /// Si un gesto de dos dedos va a la superficie elegida: lo decide al empezar, según si los dedos caen en ella.
    private func enLaFigura(_ gesto: String, _ estado: UIGestureRecognizer.State, _ donde: CGPoint?, _ e: Encuadre) -> Bool {
        if estado == .began {
            guard let donde, let id = proyecto.seleccion?.id, let c = proyecto.mapeo.capa(id), !c.oculta,
                  moviendoContenido ? c.contenido.seAcomoda : !c.bloqueada,
                  c.superficie.contiene(e.aLienzo(donde), holgura: 28 / e.escala) else { return false }
            if enFigura == nil {
                anularToque()
                let (antes, ids, pared) = (proyecto.mapeo, proyecto.idsElegidos, proyecto.pared)
                if moviendoContenido {
                    let o = c.superficie.centro
                    enFigura = EnFigura(aplicar: { m, giro, escala, d in
                        m.moverContenido(ids, antes: antes, de: o, a: o + d, giro: giro, escala: escala, pared: pared)
                    }, antes: antes)
                } else {
                    guard let a = Arrastre(antes, Toque(id), junto: ids) else { return false }
                    enFigura = EnFigura(aplicar: { m, giro, escala, d in
                        a.transformar(giro: giro, escala: escala, desplazamiento: d, en: &m)
                    }, antes: antes)
                }
            }
            enFigura?.activos.insert(gesto)
            return true
        }
        return enFigura?.activos.contains(gesto) ?? false
    }

    /// Aplica a la superficie lo que llevan los dos dedos (giro, escala y corrimiento juntos) y, al soltar el
    /// último gesto, lo deja en el historial.
    private func ajustarFigura(_ gesto: String, _ estado: UIGestureRecognizer.State, _ cambio: (inout EnFigura) -> Void) {
        guard var f = enFigura else { return }
        switch estado {
        case .began, .changed:
            cambio(&f)
            enFigura = f
            let escala = encuadre(tamano).escala
            let d = Punto(Double(f.corrido.x) / escala, Double(f.corrido.y) / escala)
            proyecto.mover { m in f.aplicar(&m, f.giro, f.escala, d) }
        default:
            f.activos.remove(gesto)
            if f.activos.isEmpty {
                if proyecto.mapeo != f.antes { proyecto.soltar(antes: f.antes) }
                enFigura = nil
            } else {
                enFigura = f
            }
        }
    }

    /// Pellizco: acerca o aleja, y el punto del lienzo que estaba bajo los dedos se queda bajo los dedos.
    private func pellizcar(_ estado: UIGestureRecognizer.State, _ s: CGFloat, _ donde: CGPoint) {
        switch estado {
        case .began:
            anularToque()
            pellizco = (zoom, corrimiento, donde)
        case .changed:
            guard let i = pellizco else { return }
            let z = min(max(i.zoom * Double(s), 1), Self.zoomMaximo)
            let (cx, cy) = (Double(tamano.width) / 2, Double(tamano.height) / 2)
            let qx = (Double(i.donde.x) - cx - Double(i.corrimiento.width)) / i.zoom
            let qy = (Double(i.donde.y) - cy - Double(i.corrimiento.height)) / i.zoom
            corrimiento = acotar(CGSize(width: Double(donde.x) - cx - qx * z, height: Double(donde.y) - cy - qy * z), zoom: z)
            zoom = z
        default:
            pellizco = nil
        }
    }

    /// Dos dedos, la rueda del mouse o el trackpad: recorren el lienzo.
    private func panear(_ estado: UIGestureRecognizer.State, _ t: CGPoint) {
        switch estado {
        case .began:
            anularToque()
            paneo = corrimiento
        case .changed:
            guard let c = paneo else { return }
            corrimiento = acotar(CGSize(width: c.width + t.x, height: c.height + t.y), zoom: zoom)
        default:
            paneo = nil
        }
    }

    /// Los botones de zoom: con un punto elegido lo traen al centro; si no, acercan al centro de la vista.
    private func acercar(_ f: Double) {
        let z = min(max(zoom * f, 1), Self.zoomMaximo)
        var c = CGSize(width: Double(corrimiento.width) * z / zoom, height: Double(corrimiento.height) * z / zoom)
        if let p = posicion(de: proyecto.seleccion) {
            let l = proyecto.mapeo.lienzo
            let base = escalaBase(tamano)
            c = CGSize(width: -(p.x - l.x / 2) * base * z, height: -(p.y - l.y / 2) * base * z)
        }
        corrimiento = acotar(c, zoom: z)
        zoom = z
    }

    /// Flechas: mueven el punto elegido, o la superficie entera si no hay punto, con sus esquinas soldadas.
    private func empujar(_ dx: Double, _ dy: Double) {
        guard let sel = proyecto.seleccion, let a = Arrastre(proyecto.mapeo, sel, junto: proyecto.idsElegidos) else { return }
        let paso = deADiez ? 10.0 : 1.0
        proyecto.cambiar(clave: "empuje \(sel)") { m in a.aplicar(Punto(dx * paso, dy * paso), en: &m) }
    }

    // MARK: Controles

    /// La barra de abajo: qué está elegido, las flechas para afinar (se dejan apretadas para seguir moviendo), lo que
    /// se le hace al contenido y a las elegidas, y lo que cambia cómo se ve el lienzo. Deshacer y rehacer van arriba,
    /// en la barra de la app.
    private var controles: some View {
        // Si cabe, todo en un renglón; si no, los botones abajo con su nombre; y si tampoco (iPad en vertical), solo
        // con su ícono.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                lectura.frame(minWidth: 200, maxWidth: .infinity, alignment: .leading)
                flechas
                separador
                interruptores(conNombre: true)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    lectura.frame(minWidth: 160, maxWidth: .infinity, alignment: .leading)
                    flechas
                }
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
                flecha("arrow.left", "Left", -1, 0)
                flecha("arrow.up", "Up", 0, -1)
                flecha("arrow.down", "Down", 0, 1)
                flecha("arrow.right", "Right", 1, 0)
            }
            .disabled(proyecto.seleccion == nil)
            .opacity(proyecto.seleccion == nil ? 0.4 : 1)
            Toggle(isOn: $deADiez) {
                Text("×10").font(.subheadline.weight(.semibold)).frame(minWidth: 30, minHeight: 30)
            }
            .toggleStyle(.button)
            .fixedSize()
            .help("Each arrow moves 10 pixels instead of 1")
        }
    }

    /// Arriba a la izquierda del lienzo, con un punto elegido: hacerlo curva (le salen asas) o pico, y quitarlo
    /// si es un punto agregado o de una máscara. Los puntos se agregan con los + entre punto y punto.
    private func accionesDePunto(_ c: CapaDeMapeo, _ a: Ancla) -> some View {
        let curva = proyecto.mapeo.esCurva(c.id, a)
        let quitable = proyecto.mapeo.sePuedeQuitar(c.id, a.punto)
        return HStack(spacing: 0) {
            Button {
                proyecto.cambiar { m in m.alternarCurva(c.id, a) }
                proyecto.seleccion = Toque(c.id, a.punto)
            } label: {
                Label(curva ? "Make Corner" : "Make Curve",
                      systemImage: curva ? "square" : "point.topleft.down.to.point.bottomright.curvepath")
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
            }
            .help(curva ? "Remove its handles: segments leave the point straight" : "Add handles to bend the segments that leave it")
            if quitable {
                Divider().frame(height: 22).overlay(Color.white.opacity(0.2))
                Button(role: .destructive) {
                    proyecto.cambiar { m in m.quitar(c.id, a.punto) }
                    proyecto.seleccion = Toque(c.id)
                } label: {
                    Label("Remove", systemImage: "minus.circle")
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                }
                .foregroundStyle(.red)
            }
        }
        .buttonStyle(.borderless)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white)
        .background(Marca.alto.opacity(0.92), in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
        .disabled(c.bloqueada)
    }

    /// Arriba a la derecha del lienzo: alejar, cuánto zoom hay (tocarlo vuelve a ver todo) y acercar.
    /// También se pellizca con dos dedos o en el trackpad, y se recorre con dos dedos o la rueda del mouse.
    private var controlesDeZoom: some View {
        HStack(spacing: 0) {
            Button { acercar(1 / 1.5) } label: {
                Image(systemName: "minus.magnifyingglass").frame(width: 40, height: 36)
            }
            .disabled(zoom <= 1)
            .accessibilityLabel("Zoom Out")
            Button {
                zoom = 1
                corrimiento = .zero
            } label: {
                Text("\(Int((zoom * 100).rounded())) %")
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .frame(minWidth: 56, minHeight: 36)
            }
            .help("Show the whole canvas")
            Button { acercar(1.5) } label: {
                Image(systemName: "plus.magnifyingglass").frame(width: 40, height: 36)
            }
            .disabled(zoom >= Self.zoomMaximo)
            .accessibilityLabel("Zoom In")
            .help("Zoom in. With a point selected, centers it")
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.white)
        .background(Marca.alto.opacity(0.92), in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
    }

    private var separador: some View {
        Divider().frame(height: 28)
    }

    @ViewBuilder
    private func interruptores(conNombre: Bool) -> some View {
        HStack(spacing: 6) {
            interruptor("Don't Distort", "squareshape.split.3x3", Binding(get: { proyecto.elegida?.plana ?? false }, set: { si in
                proyecto.cambiar { $0.aplanar(proyecto.idsElegidos, si) }
            }), ayuda: "Squares stay square: the picture lies flat on the wall and the surface is only a window, so its corners don't have to be exact")
            .disabled(proyecto.elegida.map { $0.superficie.forma == .mascara } ?? true)
            interruptor("Move Content", "hand.draw", $moviendoContenido,
                        ayuda: "Drag, pinch and turn the picture inside its surface. The surface stays where it is, even if it's locked")
            separador
            interruptor("Weld", "dot.squareshape.split.2x2", $proyecto.soldar, ayuda: "Two corners in the same place move together")
            interruptor("Link", "link", Binding(get: { proyecto.elegidasVinculadas }, set: { si in
                if !si {
                    proyecto.cambiar { $0.desvincular(Set(proyecto.idsElegidos)) }
                } else if proyecto.idsElegidos.count > 1 {
                    proyecto.vincularElegidas()
                } else {
                    eligiendoVinculo = true
                }
            }), ayuda: "Link the selected surfaces: they show the same thing, in sync. With none or one selected, it asks which ones")
            separador
            interruptor("Crosshair", "scope", $mira, ayuda: "Two lines across the canvas through the exact point you're moving, with its coordinates")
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
        if moviendoContenido { return "Drag to move the picture · pinch to zoom · turn with two fingers" }
        guard let sel = proyecto.seleccion, let c = proyecto.mapeo.capa(sel.id) else { return "Tap a surface to select it" }
        switch sel.punto {
        case .esquina(let k):
            guard c.superficie.pts.indices.contains(k) else { return c.nombre }
            let p = c.superficie.pts[k]
            let que = switch c.superficie.forma {
            case .linea: "end"
            case .mascara: "point"
            default: "corner"
            }
            return "\(c.nombre) · \(que) \(k + 1) · \(Int(p.x.rounded())), \(Int(p.y.rounded())) px"
        case .malla(let i, let j):
            return "\(c.nombre) · mesh \(i + 1),\(j + 1)"
        case .nodo(let l, let k):
            guard let p = c.superficie.posicion(.nodo(l, k)) else { return c.nombre }
            return "\(c.nombre) · added point · \(Int(p.x.rounded())), \(Int(p.y.rounded())) px"
        case .asa:
            return "\(c.nombre) · curve handle"
        case .agregar:
            return c.nombre
        case .girar:
            return "\(c.nombre) · rotate"
        case .escalar:
            return "\(c.nombre) · scale"
        case nil:
            return c.bloqueada ? "\(c.nombre) · locked" : "\(c.nombre) · whole"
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
        .help("\(nombre). Touch and hold to keep moving")
    }

    // MARK: Guías

    /// Contornos de todas las superficies visibles; la elegida en lima con sus esquinas, sus puntos agregados, un +
    /// a la mitad de cada tramo para agregar otro, las asas del punto elegido y su malla. En la lupa van sin
    /// puntos, para no tapar el lugar exacto. En una máscara, los picos son cuadrados.
    // nonisolated: Canvas puede llamar a su dibujo fuera del hilo principal.
    fileprivate nonisolated static func dibujarGuias(_ ctx: inout GraphicsContext, mapeo: Mapeo, seleccion: Toque?,
                                                     escala: Double, conPuntos: Bool = true) {
        func v(_ p: Punto) -> CGPoint { CGPoint(x: p.x * escala, y: p.y * escala) }
        func circulo(_ q: CGPoint, _ r: CGFloat) -> CGRect { CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r) }
        for c in mapeo.capas where !c.oculta {
            let elegida = c.id == seleccion?.id
            let s = c.superficie
            var contorno = Path()
            contorno.addLines(s.contorno().map(v))
            contorno.closeSubpath()
            let estilo = StrokeStyle(lineWidth: elegida ? 2 : 1, dash: c.bloqueada ? [6, 4] : [])
            ctx.stroke(contorno, with: .color(elegida ? lima : Color.white.opacity(0.55)), style: estilo)
            guard elegida, conPuntos else { continue }
            if !c.bloqueada {
                // Las manijas de girar (arriba) y de escalar (abajo a la derecha), donde Mapeo.tocar las encuentra.
                let m = s.manijas(separacion: 28 * separacionDeManijas / escala)
                let (g, k) = (v(m.girar), v(m.escalar))
                let contornoEnVista = s.contorno().map(v)
                let arriba = contornoEnVista.min { $0.y < $1.y } ?? g
                var tallo = Path()
                tallo.move(to: CGPoint(x: g.x, y: g.y + 13))
                tallo.addLine(to: CGPoint(x: g.x, y: max(arriba.y, g.y + 13)))
                ctx.stroke(tallo, with: .color(lima.opacity(0.7)), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                let marcadoG = seleccion?.punto == .girar
                ctx.fill(Path(ellipseIn: circulo(g, 13)), with: .color(marcadoG ? lima : .black.opacity(0.8)))
                ctx.stroke(Path(ellipseIn: circulo(g, 13)), with: .color(lima), lineWidth: 1.5)
                // Una flecha curva: tres cuartos de círculo con su punta.
                var giro = Path()
                giro.addArc(center: g, radius: 6.5, startAngle: .degrees(-60), endAngle: .degrees(200), clockwise: false)
                ctx.stroke(giro, with: .color(marcadoG ? .black : .white), lineWidth: 2)
                let punta = CGPoint(x: g.x + 6.5 * cos(-60 * .pi / 180), y: g.y + 6.5 * sin(-60 * .pi / 180))
                var flecha = Path()
                flecha.move(to: CGPoint(x: punta.x - 4.5, y: punta.y - 1))
                flecha.addLine(to: punta)
                flecha.addLine(to: CGPoint(x: punta.x + 0.5, y: punta.y + 4.5))
                ctx.stroke(flecha, with: .color(marcadoG ? .black : .white), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                let marcadoK = seleccion?.punto == .escalar
                let caja = Path(roundedRect: circulo(k, 12), cornerRadius: 4)
                ctx.fill(caja, with: .color(marcadoK ? lima : .black.opacity(0.8)))
                ctx.stroke(caja, with: .color(lima), lineWidth: 1.5)
                // Flecha diagonal de dos puntas: crece o se encoge sin deformarse.
                var diagonal = Path()
                let (a1, a2) = (CGPoint(x: k.x - 6, y: k.y - 6), CGPoint(x: k.x + 6, y: k.y + 6))
                diagonal.move(to: a1); diagonal.addLine(to: a2)
                diagonal.move(to: CGPoint(x: a1.x + 5, y: a1.y)); diagonal.addLine(to: a1); diagonal.addLine(to: CGPoint(x: a1.x, y: a1.y + 5))
                diagonal.move(to: CGPoint(x: a2.x - 5, y: a2.y)); diagonal.addLine(to: a2); diagonal.addLine(to: CGPoint(x: a2.x, y: a2.y - 5))
                ctx.stroke(diagonal, with: .color(marcadoK ? .black : .white), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            if s.forma == .circulo {
                // El cuadro del círculo: sus esquinas y sus puntos agregados viven en él.
                var marco = Path()
                for l in 0..<s.cuantosLados {
                    for t in s.tramos(lado: l) {
                        if marco.isEmpty { marco.move(to: v(t.a)) }
                        marco.addCurve(to: v(t.b), control1: v(t.c1), control2: v(t.c2))
                    }
                }
                marco.closeSubpath()
                ctx.stroke(marco, with: .color(lima.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            if let m = s.malla {
                for j in 0..<m.ny {
                    for i in 0..<m.nx {
                        let q = v(s.posMalla(i, j))
                        let marcado = seleccion?.punto == .malla(i, j)
                        let r: CGFloat = marcado ? 7 : 5
                        ctx.fill(Path(CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)),
                                 with: .color(marcado ? lima : Color.white.opacity(0.8)))
                    }
                }
            }
            if !c.bloqueada {
                // Los mismos + que se pueden tocar (ver Mapeo.tocar: tramos de al menos 2.5 radios de dedo).
                for marca in s.marcasParaAgregar(minimo: 70 / escala) {
                    let q = v(marca.p)
                    ctx.fill(Path(ellipseIn: circulo(q, 10)), with: .color(.black.opacity(0.75)))
                    ctx.stroke(Path(ellipseIn: circulo(q, 10)), with: .color(lima), lineWidth: 1.5)
                    var mas = Path()
                    mas.move(to: CGPoint(x: q.x - 5, y: q.y))
                    mas.addLine(to: CGPoint(x: q.x + 5, y: q.y))
                    mas.move(to: CGPoint(x: q.x, y: q.y - 5))
                    mas.addLine(to: CGPoint(x: q.x, y: q.y + 5))
                    ctx.stroke(mas, with: .color(.white), lineWidth: 2)
                }
            }
            if let a = seleccion?.punto?.ancla, let p = s.posicion(a.punto) {
                let asa = s.asaEfectiva(a)
                for salida in s.asasVisibles(a) {
                    let fin = v(salida ? p + asa : p - asa)
                    var linea = Path()
                    linea.move(to: v(p))
                    linea.addLine(to: fin)
                    ctx.stroke(linea, with: .color(cian), lineWidth: 1.5)
                    let marcado = seleccion?.punto == .asa(a, salida: salida)
                    let caja = circulo(fin, marcado ? 8 : 6)
                    ctx.fill(Path(ellipseIn: caja), with: .color(marcado ? .white : cian))
                    ctx.stroke(Path(ellipseIn: caja), with: .color(.black), lineWidth: 1)
                }
            }
            for l in 0..<s.cuantosLados {
                for (k, n) in s.nodos(lado: l).enumerated() {
                    let marcado = seleccion?.punto == .nodo(l, k)
                    let caja = circulo(v(n.p), marcado ? 10 : 7)
                    let figura = n.asa == nil ? Path(caja) : Path(ellipseIn: caja)
                    ctx.fill(figura, with: .color(marcado ? lima : Color.white))
                    ctx.stroke(figura, with: .color(.black), lineWidth: 1)
                }
            }
            for (k, p) in s.pts.enumerated() {
                let marcado = seleccion?.punto == .esquina(k)
                let caja = circulo(v(p), marcado ? 12 : 9)
                let asa = s.asaEfectiva(.esquina(k))
                let pico = s.forma == .mascara && (asa * asa).sum() < 1e-12
                let figura = pico ? Path(caja) : Path(ellipseIn: caja)
                ctx.fill(figura, with: .color(marcado ? lima : Color.white))
                ctx.stroke(figura, with: .color(.black), lineWidth: 1)
            }
        }
    }

    /// La mira: una línea vertical y una horizontal que cruzan toda la vista por el punto, con un hueco en el
    /// punto mismo para no taparlo, y sus coordenadas en pixeles del proyector.
    fileprivate nonisolated static func dibujarMira(_ ctx: inout GraphicsContext, en q: CGPoint, punto: Punto, tam: CGSize) {
        let hueco: CGFloat = 14
        var lineas = Path()
        lineas.move(to: CGPoint(x: q.x, y: 0))
        lineas.addLine(to: CGPoint(x: q.x, y: q.y - hueco))
        lineas.move(to: CGPoint(x: q.x, y: q.y + hueco))
        lineas.addLine(to: CGPoint(x: q.x, y: tam.height))
        lineas.move(to: CGPoint(x: 0, y: q.y))
        lineas.addLine(to: CGPoint(x: q.x - hueco, y: q.y))
        lineas.move(to: CGPoint(x: q.x + hueco, y: q.y))
        lineas.addLine(to: CGPoint(x: tam.width, y: q.y))
        ctx.stroke(lineas, with: .color(.black.opacity(0.6)), lineWidth: 3)
        ctx.stroke(lineas, with: .color(cian), lineWidth: 1)
        let texto = Text("\(Int(punto.x.rounded())), \(Int(punto.y.rounded()))")
            .font(.caption.monospacedDigit().weight(.semibold))
            .foregroundStyle(cian)
        let derecha = q.x < tam.width - 110
        let arriba = q.y > 30
        let anclaje: UnitPoint = switch (derecha, arriba) {
        case (true, true): .bottomLeading
        case (true, false): .topLeading
        case (false, true): .bottomTrailing
        case (false, false): .topTrailing
        }
        let donde = CGPoint(x: q.x + (derecha ? 6 : -6), y: q.y + (arriba ? -6 : 6))
        let caja = ctx.resolve(texto)
        let medida = caja.measure(in: tam)
        let fondo = CGRect(x: donde.x - anclaje.x * medida.width - 4, y: donde.y - anclaje.y * medida.height - 2,
                           width: medida.width + 8, height: medida.height + 4)
        ctx.fill(Path(roundedRect: fondo, cornerRadius: 4), with: .color(.black.opacity(0.7)))
        ctx.draw(caja, at: donde, anchor: anclaje)
    }
}

/// Pellizco con dos dedos o en el trackpad, de UIKit: SwiftUI no dice dónde están los dedos mientras se pellizca.
private struct Pellizco: UIGestureRecognizerRepresentable {
    let cambio: (UIGestureRecognizer.State, CGFloat, CGPoint) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPinchGestureRecognizer {
        let g = UIPinchGestureRecognizer()
        g.delegate = context.coordinator
        return g
    }

    func handleUIGestureRecognizerAction(_ g: UIPinchGestureRecognizer, context: Context) {
        cambio(g.state, g.scale, context.converter.localLocation)
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Simultaneo { Simultaneo() }
}

/// Recorrer con dos dedos, la rueda del mouse o el trackpad.
private struct PaneoConDosDedos: UIGestureRecognizerRepresentable {
    let cambio: (UIGestureRecognizer.State, CGPoint, CGPoint, Int) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let g = UIPanGestureRecognizer()
        g.minimumNumberOfTouches = 2
        g.allowedScrollTypesMask = .all
        g.delegate = context.coordinator
        return g
    }

    func handleUIGestureRecognizerAction(_ g: UIPanGestureRecognizer, context: Context) {
        cambio(g.state, g.translation(in: g.view), context.converter.localLocation, g.numberOfTouches)
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Simultaneo { Simultaneo() }
}

/// Girar con dos dedos (radianes, en el sentido de las manecillas).
private struct GiroConDosDedos: UIGestureRecognizerRepresentable {
    let cambio: (UIGestureRecognizer.State, CGFloat, CGPoint) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIRotationGestureRecognizer {
        let g = UIRotationGestureRecognizer()
        g.delegate = context.coordinator
        return g
    }

    func handleUIGestureRecognizerAction(_ g: UIRotationGestureRecognizer, context: Context) {
        cambio(g.state, g.rotation, context.converter.localLocation)
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Simultaneo { Simultaneo() }
}

/// El pellizco y el paneo conviven entre ellos y con el arrastre de un dedo (que se anula al entrar el segundo).
private final class Simultaneo: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otro: UIGestureRecognizer) -> Bool {
        true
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
            Label("Photo", systemImage: "photo").font(.subheadline).frame(minHeight: 30)
        }
        .toggleStyle(.button)
        .help("Photo of the wall to trace over")
        .popover(isPresented: $abierta) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Background Photo").font(.headline)
                Text("Take it standing next to the projector, pointing at the wall, and trace over it. It only shows on the iPad.")
                    .font(.subheadline)
                    .foregroundStyle(Marca.tenue)
                    .fixedSize(horizontal: false, vertical: true)
                PhotosPicker(selection: $foto, matching: .images) {
                    Label(proyecto.fondo == nil ? "Choose Photo…" : "Change Photo…", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Marca.fondo)
                if proyecto.fondo != nil {
                    VStack(alignment: .leading, spacing: 4) {
                        LabeledContent("Opacity", value: "\(Int((proyecto.fondoOpacidad * 100).rounded())) %")
                        Deslizador(value: $proyecto.fondoOpacidad, in: 0...1, onEditingChanged: { editando in
                            if !editando { proyecto.guardar() }
                        })
                    }
                    Button("Remove Photo", systemImage: "trash", role: .destructive) { proyecto.quitarFondo() }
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
                proyecto.falla = "Couldn't set the photo: \(error.localizedDescription)"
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
