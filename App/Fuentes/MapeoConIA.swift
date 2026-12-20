// AI Map: la cámara encuentra las piezas (marcos, ventanas, caras de cajas, objetos) y Mapiko les pone superficies
// ya acomodadas. Con el proyector, primero escanea: proyecta franjas en código Gray y la cámara las ve, así sabe qué
// punto del proyector cae en cada punto de la foto (la matemática está en MapikoCore/Escaneo.swift). Sin proyector,
// supone que la cámara está en el lente. Vision corre en el iPad: no sale nada a internet. Con Every Piece, en vez de
// Vision, la foto se parte por sus orillas (MapikoCore/Piezas.swift): cada libro, ladrillo o azulejo es un cuadro, y
// todos quedan elegidos y unidos (One Picture) para ponerles un solo shader que pase por todos.
import CoreImage
import Metal
import MapikoCore
import Observation
import SwiftUI
import Vision

@Observable
final class MapeoConIA {
    static let compartido = MapeoConIA()

    private(set) var trabajando = false
    private(set) var mensaje = ""
    private(set) var avance = 0.0
    /// Lo que ve la cámara, chico, para apuntarla.
    private(set) var vista: UIImage?
    /// Every Piece: cada libro, ladrillo o azulejo por separado, en lugar de marcos y objetos.
    var cadaPieza = false

    @ObservationIgnored private let contexto = CIContext()
    @ObservationIgnored private let gpu = MTLCreateSystemDefaultDevice()
    private static let bits = 8

    private init() {}

    /// Refresca la vista de la cámara (y la mantiene encendida mientras la hoja está abierta).
    func mirar() {
        guard let gpu, let f = Camara.compartida.foto(gpu: gpu)?.bufer else { return }
        let i = CIImage(cvPixelBuffer: f)
        let chica = i.transformed(by: CGAffineTransform(scaleX: 480 / i.extent.width, y: 480 / i.extent.width))
        if let cg = contexto.createCGImage(chica, from: chica.extent) { vista = UIImage(cgImage: cg) }
    }

    /// Con `conProyector`, escanea con franjas (lo preciso); si no, solo la foto, con la cámara en el lente.
    func mapear(conProyector: Bool) async {
        guard !trabajando, let gpu else { return }
        let p = Proyecto.compartido
        if conProyector, p.congelado {
            mensaje = "The projector is frozen. Unfreeze it and try again."
            return
        }
        trabajando = true
        avance = 0
        let salidaAntes = p.salida
        defer {
            Motor.patron = nil
            p.salida = salidaAntes
            trabajando = false
        }
        mensaje = "Turning on the camera…"
        guard await cuadro(despuesDe: -1, gpu) != nil else {
            mensaje = Camara.compartida.falla ?? "No camera. Connect a USB camera or allow the iPad camera."
            return
        }
        if conProyector {
            p.salida = .mapeo
            Motor.patron = .blanco
            mensaje = "Lighting everything with the projector…"
            try? await Task.sleep(for: .seconds(1.5))
        }
        guard let f = await cuadro(despuesDe: Camara.compartida.foto(gpu: gpu)?.numero ?? -1, gpu),
              let cg = contexto.createCGImage(CIImage(cvPixelBuffer: f.bufer), from: CGRect(
                x: 0, y: 0, width: CVPixelBufferGetWidth(f.bufer), height: CVPixelBufferGetHeight(f.bufer))) else {
            mensaje = "The camera stopped. Try again."
            return
        }
        let (w, h) = (cg.width, cg.height)
        // Every Piece usa los colores de la foto tal cual, sin pasar por Vision.
        let colores = cadaPieza ? Self.bgra(f.bufer) : []
        if cadaPieza, colores.count != w * h * 4 {
            mensaje = "The camera's image format isn't supported for Every Piece. Try again."
            return
        }
        var correspondencia: Correspondencia?
        if conProyector {
            Camara.compartida.fijarExposicion(true)
            defer { Camara.compartida.fijarExposicion(false) }
            var d = Decodificador(ancho: w, alto: h, bitsX: Self.bits, bitsY: Self.bits)
            let total = Double(2 * 2 * Self.bits)
            for eje in 0..<2 {
                for k in 0..<Self.bits {
                    var par: [[UInt8]] = []
                    for invertido in 0..<2 {
                        mensaje = "Scanning with light (\(Int(avance * 100))%). Don't move the camera or the projector."
                        Motor.patron = PatronDeLuz(eje: Int32(eje), bit: Int32(k), bits: Int32(Self.bits), invertido: Int32(invertido))
                        // Lo que tarda el proyector en enseñarlo y la cámara en verlo.
                        try? await Task.sleep(for: .milliseconds(280))
                        let n = Camara.compartida.foto(gpu: gpu)?.numero ?? -1
                        guard let a = await cuadro(despuesDe: n, gpu), let b = await cuadro(despuesDe: a.numero, gpu) else {
                            mensaje = "The camera stopped in the middle. Try again."
                            return
                        }
                        let (ga, gb) = (Self.gris(a.bufer), Self.gris(b.bufer))
                        guard ga.count == w * h, gb.count == w * h else {
                            mensaje = "The camera changed in the middle. Try again."
                            return
                        }
                        // Dos cuadros promediados: menos ruido.
                        par.append(zip(ga, gb).map { (a: UInt8, b: UInt8) -> UInt8 in UInt8((UInt16(a) + UInt16(b)) / 2) })
                        avance = Double(par.count + (eje * Self.bits + k) * 2) / total
                    }
                    d.sumar(eje: eje, bit: k, normal: par[0], invertido: par[1])
                }
            }
            Motor.patron = nil
            p.salida = salidaAntes
            let c = d.correspondencia(lienzo: p.mapeo.lienzo)
            guard c.cubierta > 0.03 else {
                mensaje = "The camera didn't see the projector's light. Point it at what the projector lights, with the room darker, and try again."
                return
            }
            correspondencia = c
        }
        mensaje = "Finding the pieces…"
        avance = 1
        let foto = Foto(imagen: cg)
        let lienzo = p.mapeo.lienzo
        let espejo = Camara.compartida.espejo
        let escaneo = correspondencia
        let porPiezas = cadaPieza
        let encontrados = await Task.detached {
            porPiezas
                ? MapeoConIA.encontrarPiezas(colores, ancho: w, alto: h, correspondencia: escaneo, lienzo: lienzo, espejo: espejo)
                : MapeoConIA.encontrar(en: foto, correspondencia: escaneo, lienzo: lienzo, espejo: espejo)
        }.value
        guard !encontrados.isEmpty else {
            mensaje = "Didn't find pieces to map. Light them better or get the camera closer, and try again."
            return
        }
        var ids: [Int] = []
        p.cambiar { m in ids = m.agregarEncontrados(encontrados, unidas: porPiezas) }
        if porPiezas, let primera = ids.first {
            // Todas elegidas: el shader o el video que se toque va a todas a la vez, como una sola imagen.
            p.seleccionMultiple = true
            p.seleccion = Toque(primera)
            p.elegidas = Set(ids.dropFirst())
            let grupo = p.mapeo.capa(primera)?.grupo ?? "AI Map"
            mensaje = "Added \(ids.count) piece\(ids.count == 1 ? "" : "s") in the \(grupo) group, all selected and set to One Picture: pick a shader or a video and it plays as one picture across all of them. Drag any corner that's off; Undo removes them all."
            Bitacora.compartido.anotar("AI Map, Every Piece: \(ids.count) pieces\(correspondencia == nil ? " (photo only)" : "").")
            return
        }
        if let primera = ids.first { p.seleccion = Toque(primera) }
        let cuadros = encontrados.filter(\.esCuadro).count
        let figuras = ids.count - cuadros
        var partes: [String] = []
        if cuadros > 0 { partes.append("\(cuadros) quad\(cuadros == 1 ? "" : "s")") }
        if figuras > 0 { partes.append("\(figuras) shape\(figuras == 1 ? "" : "s") cut to their outline") }
        mensaje = "Added \(partes.joined(separator: " and ")) in the AI Map group, with the alignment grid on. Drag any corner that's off; Undo removes them all."
        Bitacora.compartido.anotar("AI Map: \(partes.joined(separator: ", "))\(correspondencia == nil ? " (photo only)" : "").")
    }

    /// Espera un cuadro de la cámara con número mayor que `n` (a lo más 4 segundos).
    private func cuadro(despuesDe n: Int, _ gpu: any MTLDevice) async -> (bufer: CVPixelBuffer, numero: Int)? {
        let tope = CACurrentMediaTime() + 4
        while CACurrentMediaTime() < tope {
            if let f = Camara.compartida.foto(gpu: gpu), f.numero > n { return f }
            try? await Task.sleep(for: .milliseconds(8))
        }
        return nil
    }

    /// El cuadro de la cámara tal cual, cuatro bytes por punto (azul, verde, rojo, alfa), sin relleno entre filas.
    private nonisolated static func bgra(_ b: CVPixelBuffer) -> [UInt8] {
        CVPixelBufferLockBaseAddress(b, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(b, .readOnly) }
        guard CVPixelBufferGetPixelFormatType(b) == kCVPixelFormatType_32BGRA,
              let base = CVPixelBufferGetBaseAddress(b)?.assumingMemoryBound(to: UInt8.self) else { return [] }
        let (w, h, fila) = (CVPixelBufferGetWidth(b), CVPixelBufferGetHeight(b), CVPixelBufferGetBytesPerRow(b))
        var r = [UInt8](repeating: 0, count: w * h * 4)
        r.withUnsafeMutableBufferPointer { o in
            for y in 0..<h {
                (o.baseAddress! + y * w * 4).update(from: base + y * fila, count: w * 4)
            }
        }
        return r
    }

    /// El cuadro de la cámara en gris, un byte por punto.
    private nonisolated static func gris(_ b: CVPixelBuffer) -> [UInt8] {
        CVPixelBufferLockBaseAddress(b, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(b, .readOnly) }
        guard CVPixelBufferGetPixelFormatType(b) == kCVPixelFormatType_32BGRA,
              let base = CVPixelBufferGetBaseAddress(b)?.assumingMemoryBound(to: UInt8.self) else { return [] }
        let (w, h, fila) = (CVPixelBufferGetWidth(b), CVPixelBufferGetHeight(b), CVPixelBufferGetBytesPerRow(b))
        var r = [UInt8](repeating: 0, count: w * h)
        r.withUnsafeMutableBufferPointer { o in
            for y in 0..<h {
                let f = base + y * fila
                for x in 0..<w {
                    let q = f + x * 4
                    let azul: UInt32 = UInt32(q[0]) * 29
                    let verde: UInt32 = UInt32(q[1]) * 150
                    let rojo: UInt32 = UInt32(q[2]) * 77
                    o[y * w + x] = UInt8((azul + verde + rojo) >> 8)
                }
            }
        }
        return r
    }
}

/// La foto para Vision, que cruza a otro hilo (un CGImage no cambia).
nonisolated struct Foto: @unchecked Sendable {
    let imagen: CGImage
}

/// Una pieza en la foto, en pixeles de la cámara (y hacia abajo), y cómo saber qué puntos caen en ella.
nonisolated private struct Pieza {
    var puntos: [Punto]
    var esCuadro: Bool
    var caja: CGRect
    var adentro: (Int, Int) -> Bool
}

extension MapeoConIA {
    /// Vision busca rectángulos (marcos, ventanas, caras de cajas) y objetos sueltos en la foto; cada uno se pasa al
    /// lienzo con el escaneo, o directo si no hubo.
    nonisolated static func encontrar(en foto: Foto, correspondencia: Correspondencia?, lienzo: Punto,
                                      espejo: Bool) -> [ElementoEncontrado] {
        let cg = foto.imagen
        let (w, h) = (cg.width, cg.height)
        let manejador = VNImageRequestHandler(cgImage: cg, options: [:])
        let rectangulos = VNDetectRectanglesRequest()
        rectangulos.maximumObservations = 24
        rectangulos.minimumSize = 0.04
        rectangulos.minimumConfidence = 0.55
        rectangulos.minimumAspectRatio = 0.1
        rectangulos.quadratureTolerance = 25
        let objetos = VNGenerateForegroundInstanceMaskRequest()
        do {
            try manejador.perform([rectangulos, objetos])
        } catch {
            return []
        }
        func enCamara(_ p: CGPoint) -> Punto { Punto(p.x * Double(w), (1 - p.y) * Double(h)) }
        func caja(_ pts: [Punto]) -> CGRect {
            let (x0, x1) = (pts.map(\.x).min() ?? 0, pts.map(\.x).max() ?? 0)
            let (y0, y1) = (pts.map(\.y).min() ?? 0, pts.map(\.y).max() ?? 0)
            return CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
        }
        func seEncima(_ a: CGRect, _ b: CGRect) -> Double {
            let i = a.intersection(b)
            guard !i.isNull else { return 0 }
            let ai = i.width * i.height
            return ai / (a.width * a.height + b.width * b.height - ai)
        }
        var piezas: [Pieza] = []
        for r in (rectangulos.results ?? []).sorted(by: { $0.confidence > $1.confidence }) {
            let q = [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft].map(enCamara)
            let c = caja(q)
            guard !piezas.contains(where: { seEncima($0.caja, c) > 0.75 }) else { continue }
            // Adentro, a dos puntos de la orilla: lo de la orilla puede ser ya la pared de atrás.
            let centro = q.reduce(Punto.zero, +) / 4
            let chico = q.map { p -> Punto in
                let d = centro - p
                let l = (d * d).sum().squareRoot()
                return l > 4 ? p + d / l * 2 : p
            }
            piezas.append(Pieza(puntos: q, esCuadro: true, caja: c, adentro: { i, j in
                MapeoConIA.dentroDe(chico, Punto(Double(i) + 0.5, Double(j) + 0.5))
            }))
        }
        if let o = objetos.results?.first {
            for instancia in o.allInstances {
                guard let m = try? o.generateScaledMaskForImage(forInstances: IndexSet(integer: instancia), from: manejador),
                      let bits = mascara(m, w, h) else { continue }
                let cuantos = bits.reduce(0) { $0 + ($1 ? 1 : 0) }
                // La pared entera o una mota: no son piezas.
                guard cuantos < w * h / 2, cuantos > w * h / 500 else { continue }
                let borde = orilla(de: bits, ancho: w, alto: h)
                guard borde.count >= 8 else { continue }
                let c = caja(borde)
                guard !piezas.contains(where: { seEncima($0.caja, c) > 0.6 }) else { continue }
                piezas.append(Pieza(puntos: borde, esCuadro: false, caja: c, adentro: { i, j in
                    // A dos puntos de la orilla, como en los cuadros.
                    func en(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < w && y < h && bits[y * w + x] }
                    return en(i, j) && en(i - 2, j) && en(i + 2, j) && en(i, j - 2) && en(i, j + 2)
                }))
            }
        }
        let area = lienzo.x * lienzo.y
        var r: [ElementoEncontrado] = []
        for pieza in piezas {
            let pts: [Punto?] = pieza.puntos.map { p in
                if let c = correspondencia { return c.proyector(en: p, radio: 6, dentro: pieza.adentro) }
                // Solo la foto: la cámara en el lente ve lo mismo que el proyector.
                let u = p.x / Double(w)
                return Punto((espejo ? 1 - u : u) * lienzo.x, p.y / Double(h) * lienzo.y)
            }
            let bien = pts.compactMap { $0 }
            if pieza.esCuadro {
                guard bien.count == 4 else { continue }
            } else {
                guard Double(bien.count) >= Double(pts.count) * 0.7 else { continue }
            }
            // Lo que cubre casi todo el lienzo es la proyección misma (o la pared), no una pieza.
            let c = caja(bien)
            guard c.width * c.height < area * 0.8 else { continue }
            r.append(ElementoEncontrado(puntos: bien, esCuadro: pieza.esCuadro))
        }
        return r
    }

    /// Every Piece: la foto partida por sus orillas, cada pieza al lienzo con el escaneo (o directo si no hubo).
    nonisolated static func encontrarPiezas(_ colores: [UInt8], ancho w: Int, alto h: Int, correspondencia: Correspondencia?,
                                            lienzo: Punto, espejo: Bool) -> [ElementoEncontrado] {
        let visible = correspondencia.map { c in c.x.map { !$0.isNaN } }
        let piezas = piezasPorOrillas(colores, canales: 4, ancho: w, alto: h, visible: visible)
        var r: [ElementoEncontrado] = []
        for (k, q) in piezas.cuadros.enumerated() {
            let pts: [Punto] = q.compactMap { p in
                // Solo con los puntos de la pieza: los de junto pueden ser ya el libro de al lado.
                if let c = correspondencia { return c.proyector(en: p, radio: 6, dentro: { i, j in piezas.dentro(k, i, j) }) }
                let u = p.x / Double(w)
                return Punto((espejo ? 1 - u : u) * lienzo.x, p.y / Double(h) * lienzo.y)
            }
            guard pts.count == 4 else { continue }
            r.append(ElementoEncontrado(puntos: pts, esCuadro: true, nombre: "AI Piece \(r.count + 1)"))
        }
        return r
    }

    /// Si `p` cae dentro del polígono convexo `q` (en cualquier sentido).
    private nonisolated static func dentroDe(_ q: [Punto], _ p: Punto) -> Bool {
        var signo = 0.0
        for k in q.indices {
            let (a, b) = (q[k], q[(k + 1) % q.count])
            let cruz = (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)
            if cruz == 0 { continue }
            if signo == 0 { signo = cruz } else if (signo > 0) != (cruz > 0) { return false }
        }
        return true
    }

    /// La máscara de un objeto de Vision (del tamaño de la foto) como `true` adentro.
    private nonisolated static func mascara(_ b: CVPixelBuffer, _ w: Int, _ h: Int) -> [Bool]? {
        guard CVPixelBufferGetWidth(b) == w, CVPixelBufferGetHeight(b) == h else { return nil }
        CVPixelBufferLockBaseAddress(b, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(b, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(b) else { return nil }
        let fila = CVPixelBufferGetBytesPerRow(b)
        var r = [Bool](repeating: false, count: w * h)
        switch CVPixelBufferGetPixelFormatType(b) {
        case kCVPixelFormatType_OneComponent32Float:
            for y in 0..<h {
                let f = (base + y * fila).assumingMemoryBound(to: Float32.self)
                for x in 0..<w { r[y * w + x] = f[x] > 0.5 }
            }
        case kCVPixelFormatType_OneComponent8:
            for y in 0..<h {
                let f = (base + y * fila).assumingMemoryBound(to: UInt8.self)
                for x in 0..<w { r[y * w + x] = f[x] > 127 }
            }
        default:
            return nil
        }
        return r
    }
}

/// La hoja de AI Map: la cámara en vivo para apuntarla y los dos modos.
struct HojaDeMapeoConIA: View {
    @Environment(\.dismiss) private var cerrar
    @Bindable private var ia = MapeoConIA.compartido

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Group {
                        if let v = ia.vista {
                            Image(uiImage: v).resizable().scaledToFit()
                        } else {
                            Text(Camara.compartida.falla ?? "Turning on the camera…")
                                .foregroundStyle(Marca.tenue)
                                .frame(maxWidth: .infinity, minHeight: 160)
                        }
                    }
                    .clipShape(.rect(cornerRadius: 8))
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                } header: {
                    Text(Camara.compartida.nombre.isEmpty ? "Camera" : Camara.compartida.nombre)
                } footer: {
                    Text("Point the camera at everything the projector lights. Next to the projector is best.")
                }
                Section {
                    Toggle(isOn: $ia.cadaPieza) {
                        Label("Every Piece", systemImage: "square.grid.3x3.square")
                    }
                    .disabled(ia.trabajando)
                } footer: {
                    Text("Each book of a bookshelf, each brick, each tile as its own surface, instead of frames and objects. They all come out selected and set to One Picture, so one shader runs across all of them.")
                }
                Section {
                    Button {
                        Task { await ia.mapear(conProyector: true) }
                    } label: {
                        Label("Scan with the Projector", systemImage: "light.beacon.max")
                            .font(.headline)
                    }
                    .disabled(ia.trabajando)
                } footer: {
                    Text("The most precise. The projector flashes stripes for about 12 seconds and the camera reads exactly where each piece is, even if the camera isn't at the lens. Darker room, nothing moving.")
                }
                Section {
                    Button {
                        Task { await ia.mapear(conProyector: false) }
                    } label: {
                        Label("From a Photo Only", systemImage: "camera.viewfinder")
                    }
                    .disabled(ia.trabajando)
                } footer: {
                    Text("Instant, but the camera has to be right at the projector's lens, looking the same way.")
                }
                if ia.trabajando || !ia.mensaje.isEmpty {
                    Section {
                        if ia.trabajando { ProgressView(value: ia.avance) }
                        Text(ia.mensaje)
                    }
                }
            }
            .listaDeMapiko()
            .navigationTitle("AI Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { cerrar() }.disabled(ia.trabajando)
                }
            }
        }
        .interactiveDismissDisabled(ia.trabajando)
        .task {
            while !Task.isCancelled {
                ia.mirar()
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }
}
