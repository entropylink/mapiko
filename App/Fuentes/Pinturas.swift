// Live Paint en el iPad: el lienzo donde se pinta con el dedo o el Pencil, y lo que lleva cada pintura al
// proyector mientras se pinta. Cómo se ve cada trazo en cada instante sale de MapikoCore (Pintura.swift);
// aquí se pinta con Core Graphics en segundo plano y se sube a la GPU como una imagen más, así que la
// superficie que la lleva acepta efectos, color y música como cualquier video.
import Accelerate
import CoreGraphics
import CoreText
import MapikoCore
import Metal
import Observation
import QuartzCore
import SwiftUI
import UIKit

// MARK: Pintar con Core Graphics

/// Un cuadro pintado: la imagen para el lienzo del iPad y, para la GPU, los mismos pixeles sin premultiplicar
/// (el shader de las superficies multiplica por la alfa él solo).
nonisolated struct CuadroPintado: @unchecked Sendable {
    let imagen: CGImage
    let bytes: Data?
    let fila: Int
    let ancho: Int
    let alto: Int
    let base: BaseDePintura?
}

/// Qué cuadro de qué versión de una pintura.
nonisolated struct ClaveDeCuadro: Equatable, Sendable {
    let version: Int
    let cuadro: Int
}

/// Los trazos quietos del principio, ya pintados: no se vuelven a pintar en cada cuadro.
nonisolated struct BaseDePintura: @unchecked Sendable {
    let trazos: [Trazo]
    let fondo: [Double]?
    let ancho: Int
    let alto: Int
    let imagen: CGImage
}

nonisolated enum PintorCG {
    /// A lo más 1920 × 1080, con el aspecto de la pintura.
    static func tamano(aspecto: Double, ancho maximo: Double = 1920, alto altoMaximo: Double = 1080) -> (Int, Int) {
        let a = max(aspecto, 0.05)
        var h = altoMaximo
        var w = h * a
        if w > maximo {
            w = maximo
            h = w / a
        }
        return (max(Int(w.rounded()), 8), max(Int(h.rounded()), 8))
    }

    private static func contexto(_ w: Int, _ h: Int) -> CGContext? {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    }

    /// De aquí en adelante se pinta en unidades del lienzo (alto = 1) con y hacia abajo.
    private static func mirar(_ ctx: CGContext, alto h: Int) {
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: CGFloat(h), y: -CGFloat(h))
    }

    private static func color(_ c: [Double]) -> CGColor {
        let v = (c + [1, 1, 1, 1]).prefix(4).map { CGFloat(min(max($0, 0), 1)) }
        return CGColor(srgbRed: v[0], green: v[1], blue: v[2], alpha: v[3])
    }

    private static func punto(_ p: Punto) -> CGPoint { CGPoint(x: p.x, y: p.y) }

    static func pintar(_ trazos: [TrazoPintado], en ctx: CGContext) {
        for t in trazos {
            ctx.saveGState()
            if t.borra { ctx.setBlendMode(.clear) }
            let capa = !t.borra && t.opacidad < 0.999
            if capa {
                ctx.setAlpha(CGFloat(max(t.opacidad, 0)))
                ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            }
            for p in t.primitivas { pintar(p, en: ctx) }
            if capa { ctx.endTransparencyLayer() }
            ctx.restoreGState()
        }
    }

    private static func pintar(_ p: Primitiva, en ctx: CGContext) {
        switch p {
        case .linea(let q, let g, let c):
            guard let a = q.first else { return }
            ctx.setStrokeColor(color(c))
            ctx.setLineWidth(CGFloat(g))
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.beginPath()
            ctx.move(to: punto(a))
            if q.count == 1 { ctx.addLine(to: punto(a)) }
            for x in q.dropFirst() { ctx.addLine(to: punto(x)) }
            ctx.strokePath()
        case .poligono(let q, let c):
            guard q.count > 2 else { return }
            ctx.setFillColor(color(c))
            ctx.beginPath()
            ctx.addLines(between: q.map(punto))
            ctx.closePath()
            ctx.fillPath()
        case .circulos(let q, let r, let c):
            guard !q.isEmpty else { return }
            ctx.setFillColor(color(c))
            ctx.beginPath()
            for (x, radio) in zip(q, r) {
                ctx.addEllipse(in: CGRect(x: x.x - radio, y: x.y - radio, width: 2 * radio, height: 2 * radio))
            }
            ctx.fillPath()
        }
    }

    /// La pintura en `tiempo`. Reusa `vieja` si los trazos quietos del principio no cambiaron; el último trazo
    /// nunca va en la base (puede ser el que se está pintando).
    static func cuadro(_ p: Pintura, tiempo: Double, senales: [Senal: Double], ancho w: Int, alto h: Int,
                       base vieja: BaseDePintura?, paraGPU: Bool) -> CuadroPintado? {
        guard let ctx = contexto(w, h) else { return nil }
        let quietos = p.trazos.prefix { $0.estatico }.count
        let k = min(quietos, max(p.trazos.count - 1, 0))
        var base = vieja
        if let b = base, !(b.ancho == w && b.alto == h && b.fondo == p.fondo && b.trazos.count == k && b.trazos[...] == p.trazos.prefix(k)) {
            base = nil
        }
        if base == nil, k > 0, let c = contexto(w, h) {
            if let f = p.fondo {
                c.setFillColor(color(f))
                c.fill(CGRect(x: 0, y: 0, width: w, height: h))
            }
            mirar(c, alto: h)
            pintar(p.trazos.prefix(k).map { primitivas(de: $0, en: 0) }, en: c)
            if let img = c.makeImage() {
                base = BaseDePintura(trazos: Array(p.trazos.prefix(k)), fondo: p.fondo, ancho: w, alto: h, imagen: img)
            }
        }
        if let b = base {
            ctx.draw(b.imagen, in: CGRect(x: 0, y: 0, width: w, height: h))
        } else if let f = p.fondo {
            ctx.setFillColor(color(f))
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        }
        mirar(ctx, alto: h)
        let resto = p.trazos.dropFirst(base == nil ? 0 : k)
        pintar(resto.map { primitivas(de: $0, en: tiempo, senales: senales) }, en: ctx)
        guard let imagen = ctx.makeImage() else { return nil }
        let fila = ctx.bytesPerRow
        var bytes: Data?
        // En memoria va B, G, R, A: la alfa al final, como en RGBA.
        if paraGPU, let datos = ctx.data {
            var d = Data(count: fila * h)
            d.withUnsafeMutableBytes { destino in
                var origen = vImage_Buffer(data: datos, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: fila)
                var salida = vImage_Buffer(data: destino.baseAddress, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: fila)
                _ = vImageUnpremultiplyData_RGBA8888(&origen, &salida, vImage_Flags(kvImageNoFlags))
            }
            bytes = d
        }
        return CuadroPintado(imagen: imagen, bytes: bytes, fila: fila, ancho: w, alto: h, base: base)
    }

    /// Una muestra del pincel en una onda, para la barra del lienzo.
    static func muestra(_ pincel: Pincel, opciones: OpcionesDePincel? = nil, tiempo: Double, color c: [Double], escala: CGFloat) -> CGImage? {
        var t = Trazo(pincel: pincel == .goma ? .pluma : pincel, puntos: (0...60).map { i in
            let x = Double(i) / 60
            return Punto(0.25 + x * 2.5, 0.5 + 0.22 * sin(x * 2 * .pi))
        }, presiones: (0...60).map { i in 0.4 + 0.6 * sin(Double(i) / 60 * .pi) }, color: c, grosor: 0.1, semilla: 7)
        t.opciones = opciones
        if pincel == .goma { t.color = [0.5, 0.5, 0.5, 1] }
        let p = Pintura(aspecto: 3, trazos: [t])
        let (w, h) = (Int(150 * escala), Int(50 * escala))
        return cuadro(p, tiempo: tiempo, senales: [:], ancho: w, alto: h, base: nil, paraGPU: false)?.imagen
    }
}

// MARK: Las pinturas del show

/// Cada pintura es un JSON en medios/pinturas. Lo que se está pintando vive aquí en memoria, y de aquí lo toma
/// el motor en cada cuadro: por eso el proyector lo ve mientras se pinta.
@Observable
final class Pinturas {
    static let compartido = Pinturas()
    static var carpeta: URL { Proyecto.carpetaDeMedios.appending(path: "pinturas", directoryHint: .isDirectory) }

    private(set) var nombres: [String] = []
    @ObservationIgnored private var cargadas: [String: Pintura] = [:]
    /// Las que no se pudieron leer: si no, una superficie con una pintura borrada iba al disco en cada cuadro.
    @ObservationIgnored private var faltan: Set<String> = []
    @ObservationIgnored private var versiones: [String: Int] = [:]
    @ObservationIgnored private var renders: [String: Render] = [:]
    /// Lo que se escribe a disco va en fila, para que una versión vieja no tape a una nueva.
    @ObservationIgnored private var guardando: Task<Void, Never>?

    private final class Render {
        var hecha: ClaveDeCuadro?
        var trabajando = false
        var imagen: CGImage?
        var base: BaseDePintura?
        var porSubir: CuadroPintado?
        var texturas: [any MTLTexture] = []
        var siguiente = 0
        var textura: (any MTLTexture)?
    }

    private init() { leer() }

    func url(_ n: String) -> URL { Self.carpeta.appending(path: n + ".json") }

    func leer() {
        let l = (try? FileManager.default.contentsOfDirectory(atPath: Self.carpeta.path(percentEncoded: false))) ?? []
        nombres = l.filter { $0.hasSuffix(".json") && !$0.hasPrefix(".") }.map { String($0.dropLast(5)) }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// Con otro show abierto: las de antes ya no son.
    func recargar() {
        cargadas = [:]
        faltan = []
        renders = [:]
        for n in versiones.keys { versiones[n, default: 0] += 1 }
        leer()
    }

    func pintura(_ n: String) -> Pintura? {
        if let p = cargadas[n] { return p }
        guard !faltan.contains(n) else { return nil }
        guard let d = try? Data(contentsOf: url(n)), let p = try? JSONDecoder().decode(Pintura.self, from: d) else {
            faltan.insert(n)
            return nil
        }
        cargadas[n] = p
        return p
    }

    /// Alguno de sus trazos se mueve con la música.
    func oye(_ n: String) -> Bool {
        pintura(n)?.trazos.contains { $0.senal != nil } ?? false
    }

    /// Cambia la pintura en vivo (el proyector la ve en el siguiente cuadro); con `guardar`, también en su archivo.
    func poner(_ p: Pintura, en n: String, guardar: Bool) {
        cargadas[n] = p
        faltan.remove(n)
        versiones[n, default: 0] += 1
        if guardar { enFila { [url = url(n)] in
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            if let d = try? JSONEncoder().encode(p) { try? d.write(to: url, options: .atomic) }
        } }
    }

    /// Espera a que lo pintado esté en su archivo, antes de cambiar la carpeta del show.
    func terminarDeGuardar() async { await guardando?.value }

    private func enFila(_ trabajo: @escaping @Sendable () -> Void) {
        let anterior = guardando
        guardando = Task.detached(priority: .utility) {
            await anterior?.value
            trabajo()
        }
    }

    /// Una pintura vacía con la forma del lienzo del proyector. Da su nombre.
    func nueva(aspecto: Double) -> String {
        var i = 1
        while nombres.contains("Paint \(i)") || cargadas["Paint \(i)"] != nil { i += 1 }
        let n = "Paint \(i)"
        poner(Pintura(aspecto: aspecto), en: n, guardar: true)
        nombres = (nombres + [n]).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        Bitacora.compartido.anotar("New painting: \(n)")
        return n
    }

    /// Le cambia el nombre a una pintura y en todo lo que la usa. Devuelve por qué no se pudo.
    func renombrar(_ viejo: String, a nuevo: String) -> String? {
        guard let limpio = Proyecto.nombreLimpio(nuevo) else { return "That name can't be used." }
        guard limpio != viejo else { return nil }
        let mismo = limpio.lowercased() == viejo.lowercased()
        if !mismo, nombres.contains(where: { $0.lowercased() == limpio.lowercased() }) {
            return "There's already a painting called \(limpio)."
        }
        let (de, a) = (url(viejo), url(limpio))
        cargadas[limpio] = cargadas[viejo]
        cargadas[viejo] = nil
        faltan.remove(limpio)
        renders[viejo] = nil
        versiones[limpio, default: 0] += 1
        nombres = (nombres.filter { $0 != viejo } + [limpio]).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        Miniaturas.compartido.olvidar(de)
        // En la fila de escritura: lo que falte de guardar con el nombre viejo se escribe antes de mover el archivo.
        enFila { _ = Proyecto.mover(de, a: a) }
        Proyecto.compartido.cambiarReferencias(de: viejo, a: limpio, favorito: ("pintura:" + viejo, "pintura:" + limpio))
        return nil
    }

    func borrar(_ n: String) {
        let u = url(n)
        cargadas[n] = nil
        faltan.insert(n)
        renders[n] = nil
        versiones[n, default: 0] += 1
        nombres.removeAll { $0 == n }
        Miniaturas.compartido.olvidar(u)
        enFila { try? FileManager.default.removeItem(at: u) }
        Bitacora.compartido.anotar("Deleted painting: \(n)")
    }

    /// Pide el cuadro de ahora si no está ya (se pinta en segundo plano) y da el último que quedó listo.
    private func render(_ n: String, hora: CFTimeInterval, senales: [Senal: Double]) -> Render? {
        guard let p = pintura(n) else { return nil }
        let r: Render
        if let x = renders[n] { r = x } else {
            r = Render()
            renders[n] = r
        }
        // Pintar es trabajo del procesador. En Modo Frío o con calor, lo que se mueve va a 15 y en 720p.
        let ligera = Vigilante.compartido.ritmo.shaders <= 30 && p.cuadrosPorSegundo > 0
        let fps = ligera ? min(p.cuadrosPorSegundo, 15) : p.cuadrosPorSegundo
        let cuadro = fps > 0 ? Int((hora * fps).rounded(.down)) : 0
        let clave = ClaveDeCuadro(version: versiones[n, default: 0], cuadro: cuadro)
        guard r.hecha != clave, !r.trabajando else { return r }
        r.trabajando = true
        let (w, h) = ligera ? PintorCG.tamano(aspecto: p.aspecto, ancho: 1280, alto: 720) : PintorCG.tamano(aspecto: p.aspecto)
        let tiempo = fps > 0 ? Double(cuadro) / fps : 0
        let base = r.base
        Task.detached(priority: .userInitiated) { [weak self] in
            let c = PintorCG.cuadro(p, tiempo: tiempo, senales: senales, ancho: w, alto: h, base: base, paraGPU: true)
            await self?.recibir(c, clave: clave, de: n)
        }
        return r
    }

    private func recibir(_ c: CuadroPintado?, clave: ClaveDeCuadro, de n: String) {
        guard let r = renders[n] else { return }
        r.trabajando = false
        r.hecha = clave
        guard let c else { return }
        r.imagen = c.imagen
        r.base = c.base
        r.porSubir = c
    }

    /// Para el motor: la textura del último cuadro listo.
    func textura(_ n: String, gpu: any MTLDevice, hora: CFTimeInterval, senales: [Senal: Double]) -> (any MTLTexture)? {
        guard let r = render(n, hora: hora, senales: senales) else { return nil }
        if let c = r.porSubir, let bytes = c.bytes {
            r.porSubir = nil
            if r.texturas.first.map({ $0.width != c.ancho || $0.height != c.alto }) ?? true {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: c.ancho, height: c.alto, mipmapped: false)
                d.usage = .shaderRead
                d.storageMode = .shared
                // Tres que se turnan: la GPU puede seguir leyendo la de hace un cuadro.
                r.texturas = (0..<3).compactMap { _ in gpu.makeTexture(descriptor: d) }
            }
            if !r.texturas.isEmpty {
                let t = r.texturas[r.siguiente % r.texturas.count]
                r.siguiente += 1
                bytes.withUnsafeBytes { b in
                    if let base = b.baseAddress {
                        t.replace(region: MTLRegionMake2D(0, 0, c.ancho, c.alto), mipmapLevel: 0, withBytes: base, bytesPerRow: c.fila)
                    }
                }
                r.textura = t
            }
        }
        return r.textura
    }

    /// Para el lienzo del iPad.
    func imagen(_ n: String, hora: CFTimeInterval, senales: [Senal: Double]) -> CGImage? {
        render(n, hora: hora, senales: senales)?.imagen
    }
}

// MARK: Texto

nonisolated enum Letras {
    /// Los contornos de `texto` en unidades del lienzo, con la esquina de arriba a la izquierda en `origen`.
    static func contornos(_ texto: String, alto: Double, en origen: Punto) -> [[Punto]] {
        let fuente = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, 100, nil)
        let linea = CTLineCreateWithAttributedString(NSAttributedString(string: texto, attributes: [.font: fuente]))
        let k = alto / 100
        let renglon = origen.y + alto * 0.8
        var r: [[Punto]] = []
        for run in (CTLineGetGlyphRuns(linea) as? [CTRun]) ?? [] {
            let n = CTRunGetGlyphCount(run)
            guard n > 0 else { continue }
            var glifos = [CGGlyph](repeating: 0, count: n)
            var posiciones = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glifos)
            CTRunGetPositions(run, CFRange(location: 0, length: n), &posiciones)
            for i in 0..<n {
                var m = CGAffineTransform(translationX: posiciones[i].x, y: posiciones[i].y)
                guard let camino = CTFontCreatePathForGlyph(fuente, glifos[i], &m) else { continue }
                r += aplanar(camino).map { $0.map { Punto(origen.x + Double($0.x) * k, renglon - Double($0.y) * k) } }
            }
        }
        return r
    }

    private static func aplanar(_ c: CGPath) -> [[CGPoint]] {
        var r: [[CGPoint]] = []
        var actual: [CGPoint] = []
        c.applyWithBlock { e in
            let el = e.pointee
            let p = el.points
            switch el.type {
            case .moveToPoint:
                if actual.count > 1 { r.append(actual) }
                actual = [p[0]]
            case .addLineToPoint:
                actual.append(p[0])
            case .addQuadCurveToPoint:
                let a = actual.last ?? p[0]
                for k in 1...6 {
                    let t = CGFloat(k) / 6, u = 1 - t
                    actual.append(CGPoint(x: u * u * a.x + 2 * u * t * p[0].x + t * t * p[1].x,
                                          y: u * u * a.y + 2 * u * t * p[0].y + t * t * p[1].y))
                }
            case .addCurveToPoint:
                let a = actual.last ?? p[0]
                for k in 1...8 {
                    let t = CGFloat(k) / 8, u = 1 - t
                    let (b0, b1, b2, b3) = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
                    actual.append(CGPoint(x: b0 * a.x + b1 * p[0].x + b2 * p[1].x + b3 * p[2].x,
                                          y: b0 * a.y + b1 * p[0].y + b2 * p[1].y + b3 * p[2].y))
                }
            case .closeSubpath:
                if actual.count > 1 { r.append(actual) }
                actual = []
            @unknown default:
                break
            }
        }
        if actual.count > 1 { r.append(actual) }
        return r
    }
}

extension Pintura {
    /// Para las capturas de la nube: una onda con cada pincel.
    static var ejemplo: Pintura {
        let colores = [[1, 1, 1], [1, 0.3, 0.3], [0.66, 0.83, 0], [0.2, 0.9, 1], [1, 0.6, 0.1]]
        return Pintura(trazos: Pincel.paraPintar.enumerated().map { i, p in
            let (x, y) = (0.1 + Double(i % 3) * 0.56, 0.12 + Double(i / 3) * 0.19)
            return Trazo(pincel: p, puntos: (0...50).map { k in
                Punto(x + Double(k) / 50 * 0.44, y + 0.045 * sin(Double(k) / 50 * 2 * .pi))
            }, color: colores[i % colores.count] + [1], grosor: 0.022, semilla: UInt32(i + 1))
        })
    }
}

// MARK: El editor

enum Herramienta: Hashable, CaseIterable {
    case pincel, goma, figura, texto

    var nombre: String {
        switch self {
        case .pincel: "Brush"
        case .goma: "Eraser"
        case .figura: "Shapes"
        case .texto: "Text"
        }
    }

    var icono: String {
        switch self {
        case .pincel: "paintbrush.pointed.fill"
        case .goma: "eraser.fill"
        case .figura: "square.on.circle"
        case .texto: "textformat"
        }
    }
}

extension Pincel {
    var nombre: String {
        switch self {
        case .pluma: "Pen"
        case .marcador: "Marker"
        case .aerosol: "Spray"
        case .neon: "Neon"
        case .rayitas: "Dashed"
        case .sangre: "Blood"
        case .doble: "Scribbles"
        case .particulas: "Particles"
        case .capsula: "Particle"
        case .capsulaMulticolor: "Multicolor"
        case .goo: "Goo"
        case .ruidoDeColor: "Color Noise"
        case .temblor: "Jitter"
        case .degradado: "Gradient"
        case .desvanecido: "Faded"
        case .goma: "Eraser"
        }
    }

    static let paraPintar: [Pincel] = [.pluma, .marcador, .aerosol, .neon, .rayitas, .capsula, .capsulaMulticolor, .particulas, .goo, .doble,
                                      .ruidoDeColor, .temblor, .degradado, .desvanecido, .sangre]
}

extension OpcionDePincel {
    var nombre: String {
        switch self {
        case .redondez: "Corner Radius"
        case .largo: "Length"
        case .hueco: "Gap"
        case .segundoColor: "Second Color"
        case .ondas: "Waviness"
        case .largoDeOnda: "Wave Length"
        case .caida: "Fall Off"
        case .escala: "Scale"
        }
    }

    /// Dónde vive en las opciones y entre qué valores va (el segundo color no es un deslizador).
    var ajuste: (campo: WritableKeyPath<OpcionesDePincel, Double>, rango: ClosedRange<Double>)? {
        switch self {
        case .redondez: (\.redondez, 0...1)
        case .largo: (\.largo, 0.5...30)
        case .hueco: (\.hueco, 0...15)
        case .ondas: (\.ondas, 0...2)
        case .largoDeOnda: (\.largoDeOnda, 0.2...4)
        case .caida: (\.caida, 0...1)
        case .escala: (\.escala, 0.1...2)
        case .segundoColor: nil
        }
    }
}

extension Movimiento {
    var nombre: String {
        switch self {
        case .quieto: "Still"
        case .hervir: "Boil"
        case .ondular: "Wiggle"
        case .avanzar: "March"
        case .latir: "Pulse"
        case .flotar: "Float"
        }
    }
}

extension Figura {
    var nombre: String {
        switch self {
        case .linea: "Line"
        case .rectangulo: "Rectangle"
        case .elipse: "Ellipse"
        case .triangulo: "Triangle"
        case .estrella: "Star"
        }
    }

    var icono: String {
        switch self {
        case .linea: "line.diagonal"
        case .rectangulo: "rectangle"
        case .elipse: "circle"
        case .triangulo: "triangle"
        case .estrella: "star"
        }
    }
}

@Observable
final class EditorDePintura {
    let nombre: String
    private(set) var pintura: Pintura
    var herramienta = Herramienta.pincel
    var pincel = Pincel.pluma {
        didSet {
            guard pincel != oldValue else { return }
            movimiento = pincel.movimientoNatural
            opciones = OpcionesDePincel(de: pincel)
        }
    }
    /// Las propias del pincel (largo, ondas, segundo color…).
    var opciones = OpcionesDePincel(de: .pluma)
    /// La goma quita el trazo entero que toca, en vez de pintar un hueco.
    var borraEnteros = false
    /// Cuánto se acerca el lienzo en el iPad (no cambia lo que se proyecta).
    var zoom = 1.0
    /// Ya se tocó el lienzo: el letrero de "pinta aquí" sobra.
    private(set) var empezada = false
    var figura = Figura.rectangulo
    var relleno = false
    var color = Color.white
    var grosor = 0.012
    var opacidad = 1.0
    var movimiento = Movimiento.quieto
    var velocidad = 1.0
    var intensidad = 1.0
    var senal: Senal?
    private(set) var atras: [Pintura] = []
    private(set) var adelante: [Pintura] = []
    @ObservationIgnored private var enCurso: Trazo?
    @ObservationIgnored private var inicio: Punto?
    /// Lo que va quedando mientras la goma quita trazos enteros.
    @ObservationIgnored private var borrando: Pintura?

    init(nombre: String) {
        self.nombre = nombre
        pintura = Pinturas.compartido.pintura(nombre) ?? Pintura()
    }

    private var rgba: [Double] {
        var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (1, 1, 1, 1)
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b].map { min(max(Double($0), 0), 1) } + [opacidad * Double(a)]
    }

    private func nuevo(_ puntos: [Punto], presiones: [Double]?) -> Trazo {
        let borra = herramienta == .goma
        var t = Trazo(pincel: borra ? .goma : pincel, puntos: puntos, presiones: presiones, color: rgba,
                      grosor: borra ? grosor * 2.5 : grosor, movimiento: borra ? .quieto : movimiento,
                      semilla: UInt32.random(in: 0...UInt32.max))
        t.velocidad = velocidad
        t.intensidad = intensidad
        t.senal = borra ? nil : senal
        t.opciones = borra || pincel.opciones.isEmpty ? nil : opciones
        return t
    }

    private func deFigura(_ a: Punto, _ b: Punto) -> Trazo {
        let c = figura.contorno(de: a, a: b)
        var t = nuevo(c.puntos, presiones: nil)
        t.cerrado = c.cerrado
        t.relleno = relleno && c.cerrado
        return t
    }

    /// Quita los trazos que toca la goma en `p`.
    private func quitar(en p: Punto) {
        while let i = borrando?.trazo(en: p, radio: max(grosor * 1.25, 0.01)) { borrando?.quitar(i) }
    }

    func empezar(_ p: Punto, presion: Double) {
        empezada = true
        if herramienta == .goma, borraEnteros {
            borrando = pintura
            quitar(en: p)
            publicar()
            return
        }
        switch herramienta {
        case .pincel, .goma:
            enCurso = nuevo([p], presiones: [presion])
        case .figura:
            inicio = p
            enCurso = deFigura(p, p)
        case .texto:
            return
        }
        publicar()
    }

    func seguir(_ ps: [(Punto, Double)]) {
        if let antes = borrando {
            for (p, _) in ps { quitar(en: p) }
            if borrando != antes { publicar() }
            return
        }
        guard var t = enCurso else { return }
        if herramienta == .figura, let a = inicio, let b = ps.last?.0 {
            enCurso = deFigura(a, b)
        } else {
            for (p, presion) in ps {
                // Sin puntos casi encimados: con el Pencil llegan 240 por segundo.
                guard let u = t.puntos.last, ((p - u) * (p - u)).sum() > 0.0006 * 0.0006 else { continue }
                t.puntos.append(p)
                t.presiones?.append(presion)
            }
            enCurso = t
        }
        publicar()
    }

    func terminar() {
        if let b = borrando {
            borrando = nil
            if b != pintura { confirmar(b) }
            return
        }
        guard let t = enCurso else { return }
        enCurso = nil
        inicio = nil
        var p = pintura
        p.trazos.append(t)
        confirmar(p)
    }

    func cancelar() {
        enCurso = nil
        inicio = nil
        borrando = nil
        publicar()
    }

    private func publicar() {
        var p = borrando ?? pintura
        if let t = enCurso { p.trazos.append(t) }
        Pinturas.compartido.poner(p, en: nombre, guardar: false)
    }

    private func confirmar(_ nueva: Pintura) {
        atras.append(pintura)
        if atras.count > 80 { atras.removeFirst() }
        adelante = []
        pintura = nueva
        Pinturas.compartido.poner(nueva, en: nombre, guardar: true)
    }

    func deshacer() {
        guard let p = atras.popLast() else { return }
        adelante.append(pintura)
        pintura = p
        Pinturas.compartido.poner(p, en: nombre, guardar: true)
    }

    func rehacer() {
        guard let p = adelante.popLast() else { return }
        atras.append(pintura)
        pintura = p
        Pinturas.compartido.poner(p, en: nombre, guardar: true)
    }

    /// El lienzo crece a la forma `aspecto`. Lo de antes del cambio ya no se puede deshacer: era otra hoja.
    func agrandar(a aspecto: Double) {
        pintura.cambiarAspecto(aspecto)
        atras = []
        adelante = []
        zoom = 1
        Pinturas.compartido.poner(pintura, en: nombre, guardar: true)
    }

    func borrarTodo() {
        var p = pintura
        p.trazos = []
        confirmar(p)
    }

    func ponerFondo(_ f: [Double]?) {
        var p = pintura
        p.fondo = f
        confirmar(p)
    }

    /// El movimiento, la velocidad, la fuerza y la música de ahora, a todo lo pintado.
    func moverTodo() {
        var p = pintura
        for i in p.trazos.indices where p.trazos[i].pincel != .goma {
            p.trazos[i].movimiento = movimiento
            p.trazos[i].velocidad = velocidad
            p.trazos[i].intensidad = intensidad
            p.trazos[i].senal = senal
        }
        confirmar(p)
    }

    func escribir(_ texto: String, en origen: Punto) {
        let limpio = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpio.isEmpty else { return }
        let alto = max(grosor * 9, 0.05)
        let trazos = Letras.contornos(limpio, alto: alto, en: origen).map { c -> Trazo in
            var t = nuevo(c, presiones: nil)
            t.cerrado = true
            return t
        }
        guard !trazos.isEmpty else { return }
        var p = pintura
        p.trazos += trazos
        confirmar(p)
    }
}

// MARK: El lienzo

/// Lo que se ve en el lienzo es el mismo cuadro que va al proyector, y aquí llegan los toques y el Pencil. La vista
/// ocupa todo el hueco y la hoja va al centro: se puede entrar y salir de la hoja sin cortar el trazo. Con dos dedos
/// se acerca y se mueve.
final class VistaDeLienzo: UIView, UIGestureRecognizerDelegate {
    var nombre = ""
    var alEmpezar: ((Punto, Double) -> Void)?
    var alSeguir: (([(Punto, Double)]) -> Void)?
    var alTerminar: (() -> Void)?
    var alCancelar: (() -> Void)?
    /// Con la herramienta de texto: un toque dice dónde va.
    var alTocar: ((Punto) -> Void)?
    var alHacerZoom: ((Double) -> Void)?
    var soloToque = false
    var aspecto = 16.0 / 9.0 { didSet { if aspecto != oldValue { setNeedsLayout() } } }
    private(set) var zoom = 1.0
    /// Cuánto se corrió el centro de la hoja.
    private var corrido = CGPoint.zero
    private var hoja = CGRect.zero
    private let capa = CALayer()
    private var enlace: CADisplayLink?
    private weak var tocando: UITouch?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        clipsToBounds = true
        capa.backgroundColor = UIColor.black.cgColor
        capa.borderColor = UIColor(white: 1, alpha: 0.4).cgColor
        capa.borderWidth = 1.5
        capa.contentsGravity = .resize
        capa.magnificationFilter = .linear
        layer.addSublayer(capa)
        let pellizco = UIPinchGestureRecognizer(target: self, action: #selector(pellizcar))
        let dosDedos = UIPanGestureRecognizer(target: self, action: #selector(correr))
        dosDedos.minimumNumberOfTouches = 2
        dosDedos.maximumNumberOfTouches = 2
        for g in [pellizco, dosDedos] {
            g.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
            g.delaysTouchesEnded = false
            g.delegate = self
            addGestureRecognizer(g)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        enlace?.invalidate()
        enlace = nil
        guard window != nil else { return }
        let e = CADisplayLink(target: self, selector: #selector(cuadro))
        e.add(to: .main, forMode: .common)
        enlace = e
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        acomodar()
    }

    /// La hoja, con un margen, lo más grande que cabe, y luego el zoom.
    private func acomodar() {
        let a = max(aspecto, 0.05)
        let ancho = max(min(bounds.width - 32, (bounds.height - 32) * a), 1) * zoom
        let t = CGSize(width: ancho, height: ancho / a)
        // Acercada no se puede sacar de la vista; al 100 % queda al centro.
        func tope(_ mide: CGFloat, _ cabe: CGFloat) -> CGFloat { zoom > 1 ? max((mide - cabe) / 2 + 40, 0) : 0 }
        let (mx, my) = (tope(t.width, bounds.width), tope(t.height, bounds.height))
        corrido = CGPoint(x: min(max(corrido.x, -mx), mx), y: min(max(corrido.y, -my), my))
        hoja = CGRect(x: bounds.midX + corrido.x - t.width / 2, y: bounds.midY + corrido.y - t.height / 2, width: t.width, height: t.height)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        capa.frame = hoja
        CATransaction.commit()
    }

    func ponerZoom(_ z: Double) {
        guard z != zoom else { return }
        zoom = z
        acomodar()
    }

    @objc private func pellizcar(_ g: UIPinchGestureRecognizer) {
        guard g.state == .changed, g.numberOfTouches > 1 else { return }
        let nuevo = min(max(zoom * Double(g.scale), 1), 8)
        g.scale = 1
        // Lo que está entre los dedos se queda entre los dedos.
        let k = CGFloat(nuevo / zoom)
        let q = g.location(in: self)
        corrido.x = (q.x - bounds.midX) * (1 - k) + corrido.x * k
        corrido.y = (q.y - bounds.midY) * (1 - k) + corrido.y * k
        zoom = nuevo
        acomodar()
        alHacerZoom?(nuevo)
    }

    @objc private func correr(_ g: UIPanGestureRecognizer) {
        guard g.state == .changed else { return }
        let d = g.translation(in: self)
        g.setTranslation(.zero, in: self)
        corrido.x += d.x
        corrido.y += d.y
        acomodar()
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otro: UIGestureRecognizer) -> Bool { true }

    /// La palma apoyada mientras se pinta con el Pencil no mueve la hoja.
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { tocando?.type != .pencil }

    @objc private func cuadro() {
        let pinturas = Pinturas.compartido
        let senales = pinturas.oye(nombre) ? (Motor.compartido?.isf.senalesDeAudio() ?? [:]) : [:]
        if let img = pinturas.imagen(nombre, hora: CACurrentMediaTime(), senales: senales) {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            capa.contents = img
            CATransaction.commit()
        }
    }

    private func puntos(_ t: UITouch, _ e: UIEvent?) -> [(Punto, Double)] {
        let h = max(Double(hoja.height), 1)
        return (e?.coalescedTouches(for: t) ?? [t]).map { c in
            let p = c.location(in: self)
            let presion = c.type == .pencil && c.maximumPossibleForce > 0
                ? min(Double(c.force / c.maximumPossibleForce) * 1.6, 1) : 1
            return (Punto(Double(p.x - hoja.minX) / h, Double(p.y - hoja.minY) / h), presion)
        }
    }

    private func soltar() {
        tocando = nil
        if !soloToque { alCancelar?() }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let t = tocando {
            // Un segundo dedo es para acercar: el trazo que empezó el primero no cuenta.
            if t.type == .direct, touches.contains(where: { $0.type == .direct }) { soltar() }
            return
        }
        // Dos dedos que llegan juntos tampoco pintan.
        guard let t = touches.first(where: { $0.type == .pencil }) ?? (touches.count == 1 ? touches.first : nil),
              event?.allTouches?.contains(where: { $0 !== t && $0.type == .direct && t.type == .direct && $0.phase != .ended && $0.phase != .cancelled }) != true,
              let primero = puntos(t, event).first else { return }
        tocando = t
        if !soloToque { alEmpezar?(primero.0, primero.1) }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !soloToque, let t = tocando, touches.contains(t) else { return }
        alSeguir?(puntos(t, event))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = tocando, touches.contains(t) else { return }
        let ps = puntos(t, event)
        tocando = nil
        if soloToque {
            if let p = ps.last { alTocar?(p.0) }
            return
        }
        alSeguir?(ps)
        alTerminar?()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = tocando, touches.contains(t) else { return }
        soltar()
    }
}

private struct Lienzo: UIViewRepresentable {
    let editor: EditorDePintura
    let alTocar: (Punto) -> Void

    func makeUIView(context: Context) -> VistaDeLienzo {
        let v = VistaDeLienzo(frame: .zero)
        v.nombre = editor.nombre
        v.alEmpezar = { [editor] in editor.empezar($0, presion: $1) }
        v.alSeguir = { [editor] in editor.seguir($0) }
        v.alTerminar = { [editor] in editor.terminar() }
        v.alCancelar = { [editor] in editor.cancelar() }
        v.alHacerZoom = { [editor] in editor.zoom = $0 }
        return v
    }

    func updateUIView(_ v: VistaDeLienzo, context: Context) {
        v.soloToque = editor.herramienta == .texto
        v.aspecto = editor.pintura.aspecto
        v.ponerZoom(editor.zoom)
        v.alTocar = alTocar
    }
}

// MARK: La pantalla

/// Pantalla completa: herramientas a la izquierda, el lienzo al centro (con la forma de la salida) y los
/// ajustes del pincel a la derecha. Lo que se pinta sale por el proyector al momento.
struct PantallaDePintura: View {
    let superficie: String
    let alCerrar: () -> Void
    @State private var editor: EditorDePintura
    @State private var textoEn: Punto?
    @State private var texto = ""
    @State private var limpiando = false

    init(nombre: String, superficie: String, alCerrar: @escaping () -> Void) {
        let e = EditorDePintura(nombre: nombre)
        // Para las capturas de la nube: el pincel que se enseña elegido.
        if let p = UserDefaults.standard.string(forKey: "pincel").flatMap(Pincel.init) { e.pincel = p }
        _editor = State(initialValue: e)
        self.superficie = superficie
        self.alCerrar = alCerrar
    }

    private static let colores: [Color] = [.white, Color(red: 1, green: 0.16, blue: 0.2), .orange, .yellow, Marca.lima,
                                           Marca.cian, Color(red: 0.2, green: 0.4, blue: 1), Color(red: 1, green: 0.2, blue: 0.8), .black]

    var body: some View {
        VStack(spacing: 0) {
            barra
            Divider()
            HStack(spacing: 0) {
                herramientas
                Divider()
                lienzo
                Divider()
                ScrollView { ajustes.padding(16) }
                    .frame(width: 320)
                    .background(Marca.fondo)
            }
        }
        .background(Marca.lienzo)
        .preferredColorScheme(.dark)
        .alert("Add Text", isPresented: Binding(get: { textoEn != nil }, set: { if !$0 { textoEn = nil } })) {
            TextField("Text", text: $texto)
            Button("Add") {
                if let p = textoEn { editor.escribir(texto, en: p) }
                textoEn = nil
            }
            Button("Cancel", role: .cancel) { textoEn = nil }
        } message: {
            Text("It's drawn with the brush you have selected, and moves like it.")
        }
        .confirmationDialog("Clear the whole painting?", isPresented: $limpiando, titleVisibility: .visible) {
            Button("Clear", role: .destructive) { editor.borrarTodo() }
        } message: {
            Text("You can undo it.")
        }
    }

    private var barra: some View {
        HStack(spacing: 14) {
            Button("Done", action: alCerrar)
                .font(.headline)
                .foregroundStyle(Marca.lima)
            VStack(alignment: .leading, spacing: 0) {
                Text(editor.nombre).font(.headline)
                HStack(spacing: 5) {
                    Circle().fill(Marca.lima).frame(width: 7, height: 7)
                    Text("Live on \(superficie)").font(.caption).foregroundStyle(Marca.tenue)
                }
            }
            Spacer()
            Button { editor.deshacer() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                .disabled(editor.atras.isEmpty)
                .keyboardShortcut("z", modifiers: .command)
            Button { editor.rehacer() } label: { Label("Redo", systemImage: "arrow.uturn.forward") }
                .disabled(editor.adelante.isEmpty)
                .keyboardShortcut("z", modifiers: [.command, .shift])
            if angosto {
                Button {
                    let viejo = editor.pintura.aspecto
                    editor.agrandar(a: aspectoDeSalida)
                    Proyecto.compartido.cambiar { $0.crecerLienzo(de: .pintura(editor.nombre), viejo: viejo, a: aspectoDeSalida) }
                } label: {
                    Label("Bigger Canvas", systemImage: "arrow.up.left.and.arrow.down.right")
                }
                .tint(Marca.lima)
                .help("Give this painting a canvas shaped like the projector. What you already painted stays where it is on the wall")
            }
            Menu {
                Button("Transparent") { editor.ponerFondo(nil) }
                Button("Black") { editor.ponerFondo([0, 0, 0, 1]) }
                Button("White") { editor.ponerFondo([1, 1, 1, 1]) }
                Button("Current Color") { editor.ponerFondo(colorActual) }
            } label: {
                Label("Background", systemImage: "square.fill.on.square")
            }
            Button(role: .destructive) { limpiando = true } label: { Label("Clear", systemImage: "trash") }
                .disabled(editor.pintura.trazos.isEmpty)
        }
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, 16)
        .frame(height: 56)
        .background(Marca.alto)
    }

    private var aspectoDeSalida: Double {
        let l = Proyecto.compartido.mapeo.lienzo
        return l.y > 0 ? l.x / l.y : 16.0 / 9.0
    }

    /// Pinturas de antes, con la forma de una superficie larga o flaca.
    private var angosto: Bool { abs(log(max(editor.pintura.aspecto, 0.01) / aspectoDeSalida)) > 0.2 }

    private var colorActual: [Double] {
        var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (1, 1, 1, 1)
        UIColor(editor.color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return [Double(r), Double(g), Double(b), 1]
    }

    private var herramientas: some View {
        VStack(spacing: 6) {
            ForEach(Herramienta.allCases, id: \.self) { h in
                Button { editor.herramienta = h } label: {
                    VStack(spacing: 4) {
                        Image(systemName: h.icono).font(.title3)
                        Text(h.nombre).font(.caption2)
                    }
                    .frame(width: 64, height: 58)
                    .background(editor.herramienta == h ? Marca.elegido : .clear, in: .rect(cornerRadius: 10))
                    .foregroundStyle(editor.herramienta == h ? Marca.lima : .white)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(editor.herramienta == h ? .isSelected : [])
            }
            Spacer()
        }
        .padding(8)
        .background(Marca.fondo)
    }

    private var lienzo: some View {
        Lienzo(editor: editor) { p in
            texto = ""
            textoEn = p
        }
        .overlay {
            if editor.pintura.trazos.isEmpty, !editor.empezada {
                VStack(spacing: 6) {
                    Text("Paint here with your finger or the Pencil").font(.title3.weight(.semibold))
                    Text("Pinch to zoom. Move and resize it later like any surface.").font(.callout)
                }
                .foregroundStyle(Marca.tenue)
                .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottom) {
            if editor.zoom > 1.01 {
                Button { editor.zoom = 1 } label: {
                    Label("\(Int((editor.zoom * 100).rounded())) %", systemImage: "arrow.down.right.and.arrow.up.left")
                        .monospacedDigit()
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(Marca.alto, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 14)
                .accessibilityLabel("Zoom back to the whole canvas")
            }
        }
        .background(Marca.lienzo)
    }

    @ViewBuilder
    private var ajustes: some View {
        VStack(alignment: .leading, spacing: 18) {
            switch editor.herramienta {
            case .goma:
                titulo("Eraser")
                Toggle("Erase Whole Strokes", isOn: $editor.borraEnteros).tint(Marca.lima)
                Text(editor.borraEnteros ? "Touch a stroke and all of it goes away." : "Erases anything below it, even what moves.")
                    .font(.callout).foregroundStyle(Marca.tenue)
                tamano
            case .figura:
                titulo("Shape")
                HStack(spacing: 6) {
                    ForEach(Figura.allCases, id: \.self) { f in
                        Button { editor.figura = f } label: {
                            Image(systemName: f.icono)
                                .font(.title3)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(editor.figura == f ? Marca.elegido : Marca.fila, in: .rect(cornerRadius: 8))
                                .foregroundStyle(editor.figura == f ? Marca.lima : .white)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(f.nombre)
                    }
                }
                Toggle("Fill", isOn: $editor.relleno).tint(Marca.lima)
                pinceles("Outline Brush")
                comun
            case .texto:
                Text("Tap the canvas where the text goes.").font(.callout).foregroundStyle(Marca.tenue)
                pinceles("Letter Brush")
                comun
            case .pincel:
                pinceles("Brush")
                comun
            }
        }
    }

    @ViewBuilder
    private var comun: some View {
        titulo("Color")
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
            ForEach(Array(Self.colores.enumerated()), id: \.offset) { _, c in
                Button { editor.color = c } label: {
                    Circle().fill(c)
                        .frame(width: 40, height: 40)
                        .overlay(Circle().strokeBorder(editor.color == c ? Marca.lima : Marca.fila, lineWidth: editor.color == c ? 3 : 1))
                }
                .buttonStyle(.plain)
            }
            ColorPicker("Any Color", selection: $editor.color, supportsOpacity: false)
                .labelsHidden()
                .frame(width: 40, height: 40)
        }
        tamano
        deslizador("Opacity", $editor.opacidad, 0.05...1, texto: "\(Int((editor.opacidad * 100).rounded())) %")
        opcionesDelPincel
        titulo("Motion")
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
            ForEach(Movimiento.allCases, id: \.self) { m in
                Button { editor.movimiento = m } label: {
                    Text(m.nombre)
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(editor.movimiento == m ? Marca.elegido : Marca.fila, in: .rect(cornerRadius: 8))
                        .foregroundStyle(editor.movimiento == m ? Marca.lima : .white)
                }
                .buttonStyle(.plain)
            }
        }
        deslizador("Speed", $editor.velocidad, 0...4,
                   texto: editor.velocidad < 0.001 ? "Still" : String(format: "%.1f×", editor.velocidad))
        deslizador("Amount", $editor.intensidad, 0...3, texto: String(format: "%.1f×", editor.intensidad))
        Menu {
            Button("Off") { editor.senal = nil }
            ForEach(Senal.allCases.filter { $0 != .ninguna }, id: \.self) { s in
                Button(s.titulo) {
                    editor.senal = s
                    if editor.movimiento == .quieto { editor.movimiento = .latir }
                }
            }
        } label: {
            HStack {
                Label("Music", systemImage: "waveform").foregroundStyle(.white)
                Spacer()
                Text(editor.senal?.titulo ?? "Off").foregroundStyle(editor.senal == nil ? Marca.tenue : Marca.lima)
                Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(Marca.tenue)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(Marca.fila, in: .rect(cornerRadius: 8))
        }
        Text("With Music on, the motion and the thickness follow that sound.")
            .font(.caption).foregroundStyle(Marca.tenue)
        Button {
            editor.moverTodo()
        } label: {
            Label("Apply Motion to Whole Painting", systemImage: "wand.and.stars")
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(Marca.lima)
        .disabled(editor.pintura.trazos.isEmpty)
        Text("New strokes use the brush, color and motion above. For effects, color shifts and audio on the whole painting, use the surface's Content tab, like with a video.")
            .font(.caption).foregroundStyle(Marca.tenue)
    }

    /// Lo propio de cada pincel, con los nombres de siempre: Length, Waviness, Second Color…
    @ViewBuilder
    private var opcionesDelPincel: some View {
        if !editor.pincel.opciones.isEmpty {
            HStack {
                titulo("\(editor.pincel.nombre) Options")
                Spacer()
                Button("Reset") { editor.opciones = OpcionesDePincel(de: editor.pincel) }
                    .disabled(editor.opciones == OpcionesDePincel(de: editor.pincel))
            }
            ForEach(editor.pincel.opciones, id: \.self) { o in
                if let a = o.ajuste {
                    let v = editor.opciones[keyPath: a.campo]
                    deslizador(o.nombre, Binding(get: { editor.opciones[keyPath: a.campo] }, set: { editor.opciones[keyPath: a.campo] = $0 }), a.rango,
                               texto: o == .largo || o == .hueco ? String(format: "%.1f×", v) : "\(Int((v * 100).rounded())) %")
                } else {
                    segundoColor
                }
            }
        }
    }

    private var segundoColor: some View {
        HStack {
            Text(OpcionDePincel.segundoColor.nombre)
            Spacer()
            if editor.opciones.color2 != nil {
                Button("None") { editor.opciones.color2 = nil }
            }
            ColorPicker("Second Color", selection: Binding(
                get: {
                    guard let c = editor.opciones.color2, c.count > 2 else { return .clear }
                    return Color(.sRGB, red: c[0], green: c[1], blue: c[2])
                },
                set: { nuevo in
                    var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (1, 1, 1, 1)
                    UIColor(nuevo).getRed(&r, green: &g, blue: &b, alpha: &a)
                    editor.opciones.color2 = [r, g, b].map { min(max(Double($0), 0), 1) }
                }), supportsOpacity: false)
                .labelsHidden()
                .frame(width: 44, height: 44)
        }
    }

    private var tamano: some View {
        deslizador("Size", $editor.grosor, 0.002...0.08, texto: "\(Int((editor.grosor * 1000).rounded()))")
    }

    private func titulo(_ t: String) -> some View {
        Text(t).font(.headline)
    }

    private func deslizador(_ nombre: String, _ valor: Binding<Double>, _ rango: ClosedRange<Double>, texto: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            LabeledContent(nombre) { Text(texto).monospacedDigit().foregroundStyle(Marca.tenue) }
            Deslizador(value: valor, in: rango)
        }
    }

    /// Las muestras quietas, pintadas una sola vez.
    private static var quietas: [Pincel: CGImage] = [:]

    private static func muestra(_ p: Pincel, opciones: OpcionesDePincel, tiempo: Double, seMueve: Bool) -> CGImage? {
        if !seMueve, let q = quietas[p] { return q }
        let img = PintorCG.muestra(p, opciones: seMueve ? opciones : nil, tiempo: seMueve ? tiempo : 1, color: [1, 1, 1, 1], escala: 2)
        if !seMueve { quietas[p] = img }
        return img
    }

    /// Los pinceles; el elegido se mueve como se va a ver.
    private func pinceles(_ titulo: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            self.titulo(titulo)
            TimelineView(.animation(minimumInterval: 1.0 / 15)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(Pincel.paraPintar, id: \.self) { p in
                        Button { editor.pincel = p } label: {
                            VStack(spacing: 2) {
                                if let img = Self.muestra(p, opciones: editor.opciones, tiempo: t, seMueve: editor.pincel == p) {
                                    Image(decorative: img, scale: 2).resizable().scaledToFit().frame(height: 40)
                                }
                                Text(p.nombre).font(.caption.weight(.medium))
                            }
                            .frame(maxWidth: .infinity, minHeight: 68)
                            .background(editor.pincel == p ? Marca.elegido : Marca.fila, in: .rect(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(editor.pincel == p ? Marca.lima : .clear, lineWidth: 2))
                            .foregroundStyle(editor.pincel == p ? Marca.lima : .white)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(p.nombre)
                    }
                }
            }
        }
    }
}
