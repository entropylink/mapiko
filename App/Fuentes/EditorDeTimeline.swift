// La timeline abierta, debajo del editor: la regla con los marcadores, la pista de cues, las pistas de audio y
// una pista por cada cosa que se anima. Se graba con "Grabar" moviendo los controles de siempre. Un keyframe, una clave de cue o
// un marcador se mueve arrastrándolo y se cambia tocándolo; doble toque en una pista pone un keyframe ahí.
import MapikoCore
import SwiftUI

/// Lo elegido en la timeline, para el renglón de abajo.
private enum Elegido: Equatable {
    case keyframe(pista: Int, i: Int)
    case cue(Int)
    case marcador(Int)
    case audio(Int)
}

private let alto: CGFloat = 34
private let regla: CGFloat = 26

struct EditorDeTimeline: View {
    @Bindable private var proyecto = Proyecto.compartido
    /// Puntos por segundo.
    @State private var escala: CGFloat = 24
    @State private var elegido: Elegido?
    /// Al arrastrar: el tiempo de lo arrastrado cuando empezó.
    @State private var inicioDelArrastre: Double?

    var body: some View {
        if let tl = proyecto.timeline {
            VStack(spacing: 0) {
                barra(tl)
                Divider()
                ScrollView(.vertical) {
                    HStack(alignment: .top, spacing: 0) {
                        nombres(tl).frame(width: 170)
                        Divider()
                        ScrollView(.horizontal) {
                            carriles(tl)
                                .frame(width: max(CGFloat(tl.duracion) * escala + 40, 200), alignment: .leading)
                        }
                    }
                }
                if let e = elegido {
                    Divider()
                    // Lo de un audio no cabe a lo ancho: se recorre de lado.
                    ScrollView(.horizontal, showsIndicators: false) {
                        inspector(tl, e)
                            .padding(.horizontal)
                            .padding(.vertical, 6)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .background(Color(white: 0.11))
            .onChange(of: proyecto.show.abierta) { elegido = nil }
        }
    }

    // MARK: Barra

    private func barra(_ tl: Timeline) -> some View {
        HStack(spacing: 16) {
            Button { proyecto.abrirTimeline(nil) } label: { Image(systemName: "xmark.circle.fill") }
                .accessibilityLabel("Cerrar la timeline")
            Text(tl.nombre).font(.headline).lineLimit(1)
            // Con "Aprender MIDI", tocarlos los elige para asignarles un control.
            Button { proyecto.tocar(.alPrincipio) } label: { Image(systemName: "backward.end.fill") }
                .accessibilityLabel("Al principio")
                .background(eligiendo(.alPrincipio))
            Button { proyecto.tocar(.reproducir) } label: {
                Image(systemName: proyecto.reproduciendo ? "pause.fill" : "play.fill")
            }
            .accessibilityLabel(proyecto.reproduciendo ? "Pausa" : "Reproducir")
            .background(eligiendo(.reproducir))
            Button { proyecto.tocar(.grabar) } label: {
                Label("Grabar", systemImage: proyecto.grabando ? "record.circle.fill" : "record.circle")
            }
            .foregroundStyle(proyecto.grabando ? Color.red : Estilo.lima)
            .background(eligiendo(.grabar))
            TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                Text("\(Proyecto.tiempo(proyecto.posicion())) / \(Proyecto.tiempo(tl.duracion))")
                    .monospacedDigit()
            }
            Spacer()
            Button("Marcador", systemImage: "flag") {
                let t = proyecto.posicion()
                var id = 0
                proyecto.cambiarTimeline { id = $0.agregarMarcador(en: t) }
                elegido = .marcador(id)
            }
            Menu {
                ForEach(proyecto.show.cues) { c in
                    Button(c.nombre) {
                        let t = proyecto.posicion()
                        proyecto.cambiarTimeline { $0.ponerCue(c.id, en: t) }
                    }
                }
            } label: {
                Label("Poner cue", systemImage: "square.stack")
            }
            .disabled(proyecto.show.cues.isEmpty)
            Menu {
                ForEach(proyecto.audios, id: \.self) { a in
                    Button(a) { proyecto.ponerAudio(a) }
                }
            } label: {
                Label("Poner audio", systemImage: "waveform")
            }
            .disabled(proyecto.audios.isEmpty)
            Menu {
                ForEach([15.0, 30, 60, 120, 300, 600, 1800, 3600], id: \.self) { s in
                    Button(Proyecto.tiempo(s)) { proyecto.cambiarTimeline { $0.duracion = s } }
                }
            } label: {
                Label("Dura \(Proyecto.tiempo(tl.duracion))", systemImage: "timer")
            }
            Button { escala = max(escala / 1.5, 1) } label: { Image(systemName: "minus.magnifyingglass") }
                .accessibilityLabel("Alejar")
            Button { escala = min(escala * 1.5, 400) } label: { Image(systemName: "plus.magnifyingglass") }
                .accessibilityLabel("Acercar")
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    /// Naranja mientras ese control espera su control MIDI.
    private func eligiendo(_ a: AccionMIDI) -> Color {
        proyecto.aprendiendoMIDI && proyecto.porAprender == a ? Estilo.aprendiendo : Color.clear
    }

    // MARK: Nombres de las pistas

    private func nombres(_ tl: Timeline) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Marcadores").font(.caption).foregroundStyle(.secondary).frame(height: regla)
            Text("Cues").font(.caption).frame(height: alto)
            ForEach(tl.audios) { a in
                Menu {
                    Button(a.silenciada ? "Activar" : "Silenciar", systemImage: a.silenciada ? "speaker.wave.2" : "speaker.slash") {
                        cambiarAudio(a.id) { $0.silenciada.toggle() }
                    }
                    Button("Quitar el audio", systemImage: "trash", role: .destructive) {
                        elegido = nil
                        proyecto.cambiarTimeline { $0.audios.removeAll { $0.id == a.id } }
                    }
                } label: {
                    Label(a.archivo, systemImage: "waveform")
                        .font(.caption)
                        .lineLimit(1)
                        .foregroundStyle(a.silenciada ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: alto)
            }
            ForEach(tl.pistas) { p in
                Menu {
                    Button(p.silenciada ? "Activar" : "Silenciar", systemImage: p.silenciada ? "speaker.wave.2" : "speaker.slash") {
                        proyecto.cambiarTimeline { tl in
                            if let i = tl.indice(pista: p.id) { tl.pistas[i].silenciada.toggle() }
                        }
                    }
                    Button("Borrar la pista", systemImage: "trash", role: .destructive) {
                        elegido = nil
                        proyecto.cambiarTimeline { $0.pistas.removeAll { $0.id == p.id } }
                    }
                } label: {
                    Text(nombre(p))
                        .font(.caption)
                        .lineLimit(2)
                        .foregroundStyle(p.silenciada ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: alto)
            }
            if tl.pistas.isEmpty {
                Text("Activa Grabar y mueve una opacidad o un control de un shader.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(height: alto * 2)
            }
        }
        .padding(.horizontal, 8)
    }

    private func nombre(_ p: Pista) -> String {
        let capa = proyecto.mapeo.capa(p.destino.capa)
        let superficie = capa?.nombre ?? "Superficie borrada"
        switch p.destino {
        case .opacidad:
            return "\(superficie) · opacidad"
        case .parametro(_, let n, let k):
            return "\(superficie) · \(n)\(componente(capa?.parametros[n]?.count, k))"
        case .efecto(_, let n, let k):
            return "\(superficie) · efecto \(n)\(componente(capa?.parametrosDelEfecto[n]?.count, k))"
        }
    }

    /// " x", " G"… según cuántos números tiene la entrada.
    private func componente(_ n: Int?, _ k: Int) -> String {
        switch n ?? 1 {
        case 1: ""
        case 2 where k < 2: [" x", " y"][k]
        case 3, 4 where k < 4: [" R", " G", " B", " A"][k]
        default: " \(k + 1)"
        }
    }

    // MARK: Carriles

    private func carriles(_ tl: Timeline) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            reglaDeTiempo(tl)
            carrilDeCues(tl)
            ForEach(tl.audios) { a in carrilDeAudio(a) }
            ForEach(tl.pistas) { p in carril(tl, p) }
            if tl.pistas.isEmpty { Color.clear.frame(height: alto * 2) }
        }
        .overlay(alignment: .topLeading) {
            TimelineView(.animation(paused: !proyecto.reproduciendo)) { _ in
                Rectangle()
                    .fill(Color.red)
                    .frame(width: 2)
                    .frame(maxHeight: .infinity)
                    .offset(x: CGFloat(proyecto.posicion()) * escala - 1)
            }
            .allowsHitTesting(false)
        }
    }

    private func reglaDeTiempo(_ tl: Timeline) -> some View {
        Canvas { ctx, size in
            // Una marca cada tantos segundos que queden a 60 puntos o más.
            let paso: Double = [0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600].first { $0 * Double(escala) >= 60 } ?? 600
            var s = 0.0
            while s <= tl.duracion {
                let x = CGFloat(s) * escala
                ctx.stroke(Path { $0.move(to: CGPoint(x: x, y: size.height - 8)); $0.addLine(to: CGPoint(x: x, y: size.height)) },
                           with: .color(.gray))
                ctx.draw(Text(Proyecto.tiempo(s)).font(.caption2).foregroundColor(.gray), at: CGPoint(x: x + 3, y: 12), anchor: .leading)
                s += paso
            }
        }
        .frame(height: regla)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { proyecto.buscar(Double($0.location.x / escala), guardar: false) }
                .onEnded { proyecto.buscar(Double($0.location.x / escala)) }
        )
        .overlay(alignment: .topLeading) {
            ForEach(tl.marcadores) { m in
                bandera(m)
                    .offset(x: CGFloat(m.t) * escala - 1)
                    .onTapGesture { elegido = .marcador(m.id) }
                    .gesture(arrastre(desde: m.t, empezar: { elegido = .marcador(m.id) }) { moverMarcador(m.id, $0) })
            }
        }
    }

    private func bandera(_ m: Marcador) -> some View {
        let prefijo = switch m.accion {
        case .seguir: ""
        case .pausa: "P/ "
        case .bucle: "L/ "
        case .irA: "G/ "
        }
        return HStack(spacing: 2) {
            Image(systemName: "flag.fill")
            Text(prefijo + m.nombre)
        }
        .font(.caption2)
        .padding(.horizontal, 4)
        .frame(height: regla - 4)
        .foregroundStyle(elegido == .marcador(m.id) ? Estilo.fondo : Color.white)
        .background(elegido == .marcador(m.id) ? Estilo.lima : Color(white: 0.3), in: RoundedRectangle(cornerRadius: 3))
        .fixedSize()
    }

    private func carrilDeCues(_ tl: Timeline) -> some View {
        ZStack(alignment: .topLeading) {
            Color(white: 0.15)
            ForEach(Array(tl.cues.enumerated()), id: \.offset) { i, c in
                bloqueDeCue(tl, i, c)
            }
        }
        .frame(height: alto)
    }

    private func bloqueDeCue(_ tl: Timeline, _ i: Int, _ c: ClaveDeCue) -> some View {
        let fin = i + 1 < tl.cues.count ? tl.cues[i + 1].t : tl.duracion
        let nombre = proyecto.show.cues.first(where: { $0.id == c.cue })?.nombre ?? "?"
        let ancho = max(CGFloat(fin - c.t) * escala - 2, 12)
        let fondo: Color = elegido == .cue(i) ? .accentColor : .teal.opacity(0.5)
        return Text(nombre)
            .font(.caption)
            .lineLimit(1)
            .padding(.horizontal, 4)
            .frame(width: ancho, height: alto - 6, alignment: .leading)
            .background(fondo, in: RoundedRectangle(cornerRadius: 4))
            .offset(x: CGFloat(c.t) * escala, y: 3)
            .onTapGesture { elegido = .cue(i) }
            .gesture(arrastre(desde: c.t, empezar: { elegido = .cue(i) }) { moverCue($0) })
    }

    private func moverAudio(_ id: Int, _ t: Double) {
        cambiarAudio(id, guardar: false) { $0.inicio = t }
    }

    private func moverCue(_ t: Double) {
        guard case .cue(let j) = elegido else { return }
        var nuevo = j
        proyecto.cambiarTimeline(guardar: false) { tl in nuevo = tl.cambiarCue(j) { $0.t = t } }
        elegido = .cue(nuevo)
    }

    private func moverMarcador(_ id: Int, _ t: Double) {
        proyecto.cambiarTimeline(guardar: false) { tl in
            if let i = tl.marcadores.firstIndex(where: { $0.id == id }) { tl.marcadores[i].t = t }
        }
    }

    private func moverKeyframe(_ pista: Int, _ t: Double) {
        guard case .keyframe(let pid, let j) = elegido, pid == pista else { return }
        var nuevo = j
        proyecto.cambiarTimeline(guardar: false) { tl in
            if let n = tl.indice(pista: pid) { nuevo = tl.pistas[n].cambiar(j) { $0.t = t } }
        }
        elegido = .keyframe(pista: pid, i: nuevo)
    }

    private func diamante(_ p: Pista, _ i: Int, _ k: MapikoCore.Keyframe, _ lo: Double, _ hi: Double) -> some View {
        let color: Color = elegido == .keyframe(pista: p.id, i: i) ? .white : .orange
        let x = CGFloat(k.t) * escala - 14
        let y = yDe(k.valor, lo, hi) - 14
        return Rectangle()
            .fill(color)
            .frame(width: 10, height: 10)
            .rotationEffect(.degrees(45))
            .frame(width: 28, height: 28)
            .contentShape(Rectangle())
            .offset(x: x, y: y)
            .onTapGesture { elegido = .keyframe(pista: p.id, i: i) }
            .gesture(arrastre(desde: k.t, empezar: { elegido = .keyframe(pista: p.id, i: i) }) { moverKeyframe(p.id, $0) })
    }

    /// El audio es un bloque con su forma de onda; se arrastra para cambiar cuándo empieza.
    private func carrilDeAudio(_ a: PistaDeAudio) -> some View {
        let onda = ReproductorDeAudio.compartido.onda(a.archivo)
        let ancho = max(CGFloat(a.duracion) * escala, 12)
        let fondo: Color = elegido == .audio(a.id) ? .accentColor.opacity(0.5) : .mint.opacity(a.silenciada ? 0.08 : 0.2)
        return ZStack(alignment: .topLeading) {
            Color(white: 0.15)
            Canvas { ctx, size in
                guard let onda, !onda.isEmpty else { return }
                let medio = size.height / 2
                var x: CGFloat = 0
                // Una raya por cada 2 puntos, con el pico más alto de lo que cae ahí.
                while x < size.width {
                    let i0 = Int(Double(x / escala) * 100), i1 = max(Int(Double((x + 2) / escala) * 100), i0 + 1)
                    guard i0 < onda.count else { break }
                    let pico = CGFloat(onda[i0..<min(i1, onda.count)].max() ?? 0) * medio
                    ctx.fill(Path(CGRect(x: x, y: medio - pico, width: 1.5, height: max(pico * 2, 1))), with: .color(.mint.opacity(0.8)))
                    x += 2
                }
            }
            .frame(width: ancho, height: alto - 6)
            .background(fondo, in: RoundedRectangle(cornerRadius: 4))
            .offset(x: CGFloat(a.inicio) * escala, y: 3)
            .onTapGesture { elegido = .audio(a.id) }
            .gesture(arrastre(desde: a.inicio, empezar: { elegido = .audio(a.id) }) { moverAudio(a.id, $0) })
        }
        .frame(height: alto)
    }

    private func carril(_ tl: Timeline, _ p: Pista) -> some View {
        let (lo, hi) = rango(p)
        return ZStack(alignment: .topLeading) {
            Color(white: p.silenciada ? 0.12 : 0.17)
            Canvas { ctx, size in
                var camino = Path()
                var x: CGFloat = 0
                while x <= size.width {
                    let y = yDe(p.valor(en: Double(x / escala)) ?? lo, lo, hi)
                    if x == 0 { camino.move(to: CGPoint(x: x, y: y)) } else { camino.addLine(to: CGPoint(x: x, y: y)) }
                    x += 3
                }
                ctx.stroke(camino, with: .color(.orange.opacity(p.silenciada ? 0.3 : 0.9)), lineWidth: 1.5)
            }
            ForEach(Array(p.keyframes.enumerated()), id: \.offset) { i, k in
                diamante(p, i, k, lo, hi)
            }
        }
        .frame(height: alto)
        .contentShape(Rectangle())
        // Doble toque: un keyframe nuevo en ese segundo, con el valor que lleva la curva ahí.
        .onTapGesture(count: 2) { punto in
            let t = min(max(Double(punto.x / escala), 0), tl.duracion)
            let v = p.valor(en: t) ?? 0
            var i = 0
            proyecto.cambiarTimeline { tl in
                if let n = tl.indice(pista: p.id) { i = tl.pistas[n].poner(MapikoCore.Keyframe(t: t, valor: v)) }
            }
            elegido = .keyframe(pista: p.id, i: i)
        }
    }

    /// De abajo (lo menos) a arriba (lo más). La opacidad va de 0 a 1; lo demás, de su keyframe menor a su mayor.
    private func rango(_ p: Pista) -> (Double, Double) {
        if case .opacidad = p.destino { return (0, 1) }
        let vs = p.keyframes.map(\.valor)
        let (lo, hi) = (vs.min() ?? 0, vs.max() ?? 1)
        return hi - lo < 1e-6 ? (lo - 0.5, hi + 0.5) : (lo, hi)
    }

    private func yDe(_ v: Double, _ lo: Double, _ hi: Double) -> CGFloat {
        4 + CGFloat(1 - (v - lo) / (hi - lo)) * (alto - 8)
    }

    /// Arrastrar de lado mueve en el tiempo, sin salirse de la timeline. Se guarda al soltar.
    private func arrastre(desde t0: Double, empezar: @escaping () -> Void, _ mover: @escaping (Double) -> Void) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { g in
                if inicioDelArrastre == nil {
                    inicioDelArrastre = t0
                    empezar()
                }
                let t = (inicioDelArrastre ?? t0) + Double(g.translation.width / escala)
                mover(min(max(t, 0), proyecto.timeline?.duracion ?? t))
            }
            .onEnded { _ in
                inicioDelArrastre = nil
                proyecto.cambiarShow { _ in }
            }
    }

    // MARK: Lo elegido

    @ViewBuilder
    private func inspector(_ tl: Timeline, _ e: Elegido) -> some View {
        switch e {
        case .keyframe(let pid, let i):
            if let n = tl.indice(pista: pid), tl.pistas[n].keyframes.indices.contains(i) {
                inspectorDeKeyframe(tl.pistas[n], i)
            }
        case .cue(let i):
            if tl.cues.indices.contains(i) {
                let c = tl.cues[i]
                HStack(spacing: 12) {
                    Picker("Cue", selection: Binding(get: { c.cue }, set: { v in proyecto.cambiarTimeline { $0.cambiarCue(i) { $0.cue = v } } })) {
                        ForEach(proyecto.show.cues) { Text($0.nombre).tag($0.id) }
                    }
                    .pickerStyle(.menu)
                    Text("entra en \(Proyecto.tiempo(c.t))").monospacedDigit()
                    Text("El fundido es el del cue.").foregroundStyle(.secondary)
                    Spacer()
                    Button("Aguja aquí") { proyecto.buscar(c.t) }
                    Button("Quitar", systemImage: "trash", role: .destructive) {
                        elegido = nil
                        proyecto.cambiarTimeline { $0.quitarCue(i) }
                    }
                }
            }
        case .audio(let id):
            if let a = tl.audios.first(where: { $0.id == id }) {
                HStack(spacing: 12) {
                    Label(a.archivo, systemImage: "waveform").font(.caption).lineLimit(1)
                    Text("empieza en \(Proyecto.tiempo(a.inicio))").monospacedDigit()
                    deslizador("Volumen", a.volumen, 0...1) { v in cambiarAudio(id) { $0.volumen = v } }
                    ForEach(0..<4, id: \.self) { i in
                        deslizador(["Graves", "Medios bajos", "Medios altos", "Agudos"][i], a.eq[i], -12...12) { v in
                            cambiarAudio(id) { $0.eq[i] = v }
                        }
                    }
                    Spacer()
                    Button("Aguja aquí") { proyecto.buscar(a.inicio) }
                    Button("Quitar", systemImage: "trash", role: .destructive) {
                        elegido = nil
                        proyecto.cambiarTimeline { $0.audios.removeAll { $0.id == id } }
                    }
                }
            }
        case .marcador(let id):
            if let m = tl.marcadores.first(where: { $0.id == id }) {
                HStack(spacing: 12) {
                    TextField("Nombre", text: Binding(get: { m.nombre }, set: { v in cambiarMarcador(id) { $0.nombre = String(v.prefix(30)) } }))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 160)
                    Picker("Al llegar", selection: Binding(get: { m.accion }, set: { v in cambiarMarcador(id) { $0.accion = v } })) {
                        Text("Sigue").tag(AccionDeMarcador.seguir)
                        Text("Pausa hasta el GO").tag(AccionDeMarcador.pausa)
                        Text("Bucle al marcador anterior").tag(AccionDeMarcador.bucle)
                        ForEach(tl.marcadores.filter { $0.id != id }) { o in
                            Text("Ir a \(o.nombre)").tag(AccionDeMarcador.irA(o.id))
                        }
                    }
                    .pickerStyle(.menu)
                    Text(Proyecto.tiempo(m.t)).monospacedDigit()
                    Spacer()
                    Button("Ir") { proyecto.tocar(.marcador(timeline: tl.id, id: m.id)) }
                        .background(eligiendo(.marcador(timeline: tl.id, id: m.id)))
                    Button("Ir y reproducir") {
                        proyecto.buscar(m.t)
                        proyecto.reproducir()
                    }
                    Button("Borrar", systemImage: "trash", role: .destructive) {
                        elegido = nil
                        proyecto.cambiarTimeline { $0.borrarMarcador(id) }
                    }
                }
            }
        }
    }

    private func inspectorDeKeyframe(_ p: Pista, _ i: Int) -> some View {
        let k = p.keyframes[i]
        return HStack(spacing: 12) {
            Text(nombre(p)).font(.caption).lineLimit(1)
            Text(Proyecto.tiempo(k.t)).monospacedDigit()
            TextField("Valor", value: Binding(get: { k.valor }, set: { v in cambiarKeyframe(p.id, i) { $0.valor = v } }),
                      format: .number.precision(.fractionLength(0...3)))
                .textFieldStyle(.roundedBorder)
                .keyboardType(.decimalPad)
                .frame(width: 80)
            Picker("Hacia el siguiente", selection: Binding(get: { k.interpolacion }, set: { v in cambiarKeyframe(p.id, i) { $0.interpolacion = v } })) {
                Text("Corte").tag(Interpolacion.ninguna)
                Text("Lineal").tag(Interpolacion.lineal)
                Text("Bezier").tag(Interpolacion.bezier)
                Text("Curva").tag(Interpolacion.curva)
            }
            .pickerStyle(.segmented)
            .frame(width: 280)
            if k.interpolacion == .bezier, i + 1 < p.keyframes.count {
                let b = p.keyframes[i + 1]
                let dt = b.t - k.t
                let dv = b.valor - k.valor
                // Asa recta: apunta al otro keyframe, así ese lado no frena.
                Menu("Forma") {
                    Button("Suave al salir y al llegar") { asas(p.id, i, nil, nil) }
                    Button("Suave solo al salir") { asas(p.id, i, nil, Asa(dt: -dt / 3, dv: -dv / 3)) }
                    Button("Suave solo al llegar") { asas(p.id, i, Asa(dt: dt / 3, dv: dv / 3), nil) }
                }
            }
            Spacer()
            Button("Aguja aquí") { proyecto.buscar(k.t) }
            Button("Borrar", systemImage: "trash", role: .destructive) {
                elegido = nil
                proyecto.cambiarTimeline { tl in
                    if let n = tl.indice(pista: p.id) { tl.pistas[n].borrar(i) }
                }
            }
        }
    }

    private func cambiarKeyframe(_ pista: Int, _ i: Int, _ cambio: @escaping (inout MapikoCore.Keyframe) -> Void) {
        proyecto.cambiarTimeline { tl in
            if let n = tl.indice(pista: pista) { tl.pistas[n].cambiar(i, cambio) }
        }
    }

    private func asas(_ pista: Int, _ i: Int, _ salida: Asa?, _ entrada: Asa?) {
        proyecto.cambiarTimeline { tl in
            guard let n = tl.indice(pista: pista) else { return }
            tl.pistas[n].cambiar(i) { $0.salida = salida }
            tl.pistas[n].cambiar(i + 1) { $0.entrada = entrada }
        }
    }

    /// Un deslizador chico con su nombre arriba. El ecualizador va en decibeles.
    private func deslizador(_ nombre: String, _ valor: Double, _ rango: ClosedRange<Double>,
                            _ cambiar: @escaping (Double) -> Void) -> some View {
        VStack(spacing: 0) {
            Text(rango.lowerBound < 0 ? "\(nombre) \(Int(valor.rounded())) dB" : "\(nombre) \(Int((valor * 100).rounded())) %")
                .font(.caption2)
                .monospacedDigit()
            Slider(value: Binding(get: { valor }, set: cambiar), in: rango)
        }
        .frame(width: 100)
    }

    private func cambiarAudio(_ id: Int, guardar: Bool = true, _ cambio: @escaping (inout PistaDeAudio) -> Void) {
        proyecto.cambiarTimeline(guardar: guardar) { tl in
            if let i = tl.audios.firstIndex(where: { $0.id == id }) { cambio(&tl.audios[i]) }
        }
    }

    private func cambiarMarcador(_ id: Int, _ cambio: (inout Marcador) -> Void) {
        proyecto.cambiarTimeline { tl in
            if let i = tl.marcadores.firstIndex(where: { $0.id == id }) { cambio(&tl.marcadores[i]) }
        }
    }
}

/// La lista de timelines en el panel: tocar una la abre debajo del editor; tocarla otra vez la cierra.
struct SeccionDeTimelines: View {
    private let proyecto = Proyecto.compartido
    @State private var renombrando: Int?
    @State private var nombre = ""

    var body: some View {
        let show = proyecto.show
        Section("Timelines") {
            ForEach(show.timelines) { tl in
                Button {
                    proyecto.abrirTimeline(show.abierta == tl.id ? nil : tl.id)
                } label: {
                    LabeledContent(tl.nombre, value: Proyecto.tiempo(tl.duracion))
                }
                .listRowBackground(show.abierta == tl.id ? Estilo.elegido : nil)
                .contextMenu {
                    Button("Renombrar…", systemImage: "pencil") {
                        nombre = tl.nombre
                        renombrando = tl.id
                    }
                    Button("Borrar", systemImage: "trash", role: .destructive) { proyecto.borrarTimeline(tl.id) }
                }
            }
            Button("Timeline nueva", systemImage: "plus") { proyecto.nuevaTimeline() }
            Text("Una timeline anima la opacidad y los controles de los shaders, pone cues a su hora y tiene marcadores que pausan, repiten o saltan. Con una timeline abierta, GO la reproduce. Lo que tiene pista lo manda la timeline: para cambiarlo, graba.")
                .foregroundStyle(.secondary)
        }
        .alert("Nombre de la timeline", isPresented: Binding(get: { renombrando != nil }, set: { if !$0 { renombrando = nil } })) {
            TextField("Nombre", text: $nombre)
            Button("Cancelar", role: .cancel) {}
            Button("Listo") {
                let n = nombre.trimmingCharacters(in: .whitespaces)
                if let id = renombrando, !n.isEmpty {
                    proyecto.cambiarShow { s in
                        if let i = s.indice(timeline: id) { s.timelines[i].nombre = String(n.prefix(40)) }
                    }
                }
            }
        }
    }
}
