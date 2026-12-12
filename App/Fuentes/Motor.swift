// El motor de dibujo: todas las superficies visibles con su contenido, en Metal, en orden de abajo hacia arriba.
// Dibuja igual en el proyector y en la vista previa del iPad. Las mallas salen de MapikoCore (probadas en
// Windows); aquí solo se suben a la GPU y se dibujan.
import AVFoundation
import CoreGraphics
import CoreVideo
import MapikoCore
import Metal
import MetalKit
import QuartzCore
import os

private let registro = Logger(subsystem: "mx.entropy.mapiko", category: "motor")

/// Mismo orden y tamaño que `Estilo` en Render.metal.
private struct Estilo {
    var forma: Int32
    var difuminado: Float
    var opacidad: Float = 1
    var tiempo: Float = 0
    var recorte = SIMD4<Float>(0, 0, 1, 1)
    var generador: Int32 = 0
}

final class Motor {
    /// `nil` solo si no hay GPU de Metal, lo que no pasa en un iPad real.
    static let compartido: Motor? = Motor()
    static let formato = MTLPixelFormat.bgra8Unorm

    let gpu: MTLDevice
    let medios: Medios
    /// Los shaders ISF y de MadMapper: se dibujan cada uno en su textura antes que las superficies.
    let isf: MotorISF
    private let cola: MTLCommandQueue
    /// Una tubería por cada shader y cada mezcla: la mezcla es el blending de la GPU, fijo en la tubería.
    private let tuberias: [String: MTLRenderPipelineState]
    private let muestreo: MTLSamplerState
    /// Los generadores cuentan el tiempo desde que arrancó la app.
    private let inicio = CACurrentMediaTime()
    private var mallas: [Int: (superficie: Superficie, vertices: MTLBuffer, indices: MTLBuffer, cuenta: Int)] = [:]
    /// La forma de cada máscara dibujada en una textura, y el cuadro de todo el lienzo donde se pone.
    private var tapas: [Int: (superficie: Superficie, difuminado: Double, lienzo: Punto, textura: MTLTexture)] = [:]
    private var todoElLienzo: (lienzo: Punto, vertices: MTLBuffer, indices: MTLBuffer)?

    private init?() {
        guard let gpu = MTLCreateSystemDefaultDevice(),
              let cola = gpu.makeCommandQueue(),
              let biblioteca = gpu.makeDefaultLibrary()
        else {
            registro.error("sin GPU de Metal o sin shaders compilados")
            return nil
        }
        func tuberia(_ fragmento: String, _ mezcla: Mezcla) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = biblioteca.makeFunction(name: "vertice")
            d.fragmentFunction = biblioteca.makeFunction(name: fragmento)
            let color = d.colorAttachments[0]!
            color.pixelFormat = Motor.formato
            // Los shaders dan el color multiplicado por su alfa (c·a, a); abajo ya hay d. Con eso:
            // normal c·a + d(1-a), suma c·a + d, pantalla c·a + d(1-c·a), multiplicar d·c·a + d(1-a).
            color.isBlendingEnabled = true
            color.rgbBlendOperation = .add
            color.alphaBlendOperation = .add
            color.sourceAlphaBlendFactor = .one
            color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            switch mezcla {
            case .normal:
                color.sourceRGBBlendFactor = .one
                color.destinationRGBBlendFactor = .oneMinusSourceAlpha
            case .suma:
                color.sourceRGBBlendFactor = .one
                color.destinationRGBBlendFactor = .one
            case .pantalla:
                color.sourceRGBBlendFactor = .one
                color.destinationRGBBlendFactor = .oneMinusSourceColor
            case .multiplicar:
                color.sourceRGBBlendFactor = .destinationColor
                color.destinationRGBBlendFactor = .oneMinusSourceAlpha
            }
            do {
                return try gpu.makeRenderPipelineState(descriptor: d)
            } catch {
                registro.error("shader \(fragmento, privacy: .public) \(mezcla.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
                return nil
            }
        }
        let dm = MTLSamplerDescriptor()
        dm.minFilter = .linear
        dm.magFilter = .linear
        dm.sAddressMode = .clampToEdge
        dm.tAddressMode = .clampToEdge
        var tuberias: [String: MTLRenderPipelineState] = [:]
        for f in ["conTextura", "blanco", "alineacion", "generador", "tapa"] {
            for mezcla in Mezcla.allCases where f != "tapa" || mezcla == .normal {
                guard let t = tuberia(f, mezcla) else { return nil }
                tuberias[Motor.clave(f, mezcla)] = t
            }
        }
        guard let m = gpu.makeSamplerState(descriptor: dm), let isf = MotorISF(gpu: gpu) else { return nil }
        self.isf = isf
        self.gpu = gpu
        self.cola = cola
        self.tuberias = tuberias
        muestreo = m
        medios = Medios(gpu: gpu)
    }

    /// Dibuja un cuadro del mapeo completo. `hora` es cuándo se va a ver (targetTimestamp del CADisplayLink),
    /// para pedirle a cada video justo ese cuadro. `zona` es la parte del lienzo que se ve (la lupa); sin ella, todo.
    func dibujar(en capa: CAMetalLayer, mapeo: Mapeo, revision: Int, hora: CFTimeInterval, zona: CGRect? = nil) {
        guard let dibujable = capa.nextDrawable(), let comandos = cola.makeCommandBuffer() else { return }
        var videosEnUso = Set<String>()
        let texturas = texturasDe(mapeo, revision: revision, hora: hora, comandos: comandos, videos: &videosEnUso)
        let pase = MTLRenderPassDescriptor()
        pase.colorAttachments[0].texture = dibujable.texture
        pase.colorAttachments[0].loadAction = .clear
        pase.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        pase.colorAttachments[0].storeAction = .store
        guard let cod = comandos.makeRenderCommandEncoder(descriptor: pase) else { return }

        let z = zona ?? CGRect(x: 0, y: 0, width: mapeo.lienzo.x, height: mapeo.lienzo.y)
        var vista = SIMD4<Float>(Float(z.minX), Float(z.minY), Float(z.width), Float(z.height))
        cod.setVertexBytes(&vista, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
        cod.setFragmentSamplerState(muestreo, index: 0)
        let tiempo = Float(hora - inicio)
        for c in mapeo.capas where !c.oculta {
            if c.superficie.forma == .mascara {
                guard let t = tapaDe(c, lienzo: mapeo.lienzo), let q = cuadroDe(mapeo.lienzo) else { continue }
                var estilo = Estilo(forma: c.invertida ? 4 : 3, difuminado: 0)
                cod.setRenderPipelineState(tuberia("tapa", .normal))
                cod.setVertexBuffer(q.vertices, offset: 0, index: 0)
                cod.setFragmentBytes(&estilo, length: MemoryLayout<Estilo>.stride, index: 0)
                cod.setFragmentTexture(t, index: 0)
                cod.drawIndexedPrimitives(type: .triangle, indexCount: 6, indexType: .uint16,
                                          indexBuffer: q.indices, indexBufferOffset: 0)
                continue
            }
            guard let m = mallaDe(c) else { continue }
            let forma: Int32 = switch c.superficie.forma {
            case .cuadro, .linea, .mascara: 0
            case .circulo: 1
            case .triangulo: 2
            }
            let r = c.recorte ?? .completo
            var estilo = Estilo(forma: forma, difuminado: Float(c.difuminado), opacidad: Float(c.opacidad), tiempo: tiempo,
                                recorte: SIMD4<Float>(Float(r.x), Float(r.y), Float(r.ancho), Float(r.alto)))
            cod.setVertexBuffer(m.vertices, offset: 0, index: 0)
            // Rejilla, o sin archivo, o todavía sin el primer cuadro del video: la rejilla, para no dejar
            // la pieza a oscuras.
            var fragmento = "alineacion"
            switch c.contenido {
            case .alineacion:
                break
            case .blanco:
                fragmento = "blanco"
            case .generador(let g):
                fragmento = "generador"
                estilo.generador = Int32(Generador.allCases.firstIndex(of: g) ?? 0)
            case .imagen, .video, .shader:
                if let t = texturas[c.id] {
                    fragmento = "conTextura"
                    cod.setFragmentTexture(t.textura, index: 0)
                    // Lo que dibujó un shader tiene la fila de abajo primero: se lee de abajo hacia arriba.
                    if t.deAbajo { estilo.recorte = SIMD4<Float>(Float(r.x), Float(1 - r.y), Float(r.ancho), Float(-r.alto)) }
                }
            }
            cod.setRenderPipelineState(tuberia(fragmento, c.mezcla))
            cod.setFragmentBytes(&estilo, length: MemoryLayout<Estilo>.stride, index: 0)
            cod.drawIndexedPrimitives(type: .triangle, indexCount: m.cuenta, indexType: .uint16,
                                      indexBuffer: m.indices, indexBufferOffset: 0)
        }
        cod.endEncoding()
        comandos.present(dibujable)
        comandos.commit()

        medios.pausarVideos(menos: videosEnUso)
        if mallas.count > mapeo.capas.count {
            let ids = Set(mapeo.capas.map(\.id))
            mallas = mallas.filter { ids.contains($0.key) }
        }
        if !tapas.isEmpty {
            let ids = Set(mapeo.capas.filter { $0.superficie.forma == .mascara }.map(\.id))
            tapas = tapas.filter { ids.contains($0.key) }
        }
    }

    /// La textura de cada superficie con imagen, video o shader, con su efecto encima si tiene. Los shaders y
    /// los efectos se dibujan aquí, antes de empezar a dibujar las superficies.
    private func texturasDe(_ mapeo: Mapeo, revision: Int, hora: CFTimeInterval, comandos: any MTLCommandBuffer,
                            videos: inout Set<String>) -> [Int: (textura: any MTLTexture, deAbajo: Bool)] {
        var r: [Int: (textura: any MTLTexture, deAbajo: Bool)] = [:]
        var estados = Set<String>()
        for c in mapeo.capas where !c.oculta && c.superficie.forma != .mascara {
            let tamano = Self.tamanoDeShader(c.superficie)
            var t: (textura: any MTLTexture, deAbajo: Bool)?
            switch c.contenido {
            case .imagen(let nombre):
                t = medios.textura(imagen: nombre, revision: revision).map { ($0, false) }
            case .video(let nombre):
                videos.insert(nombre)
                t = medios.textura(video: nombre, revision: revision, hora: hora).map { ($0, false) }
            case .shader(let ruta):
                let clave = MotorISF.clave(c.id, efecto: false, ruta: ruta)
                estados.insert(clave)
                t = isf.textura(ruta, clave: clave, parametros: c.parametros, enlaces: c.enlacesDeAudio, entrada: nil, tamano: tamano,
                                revision: revision, hora: hora, comandos: comandos).map { ($0, true) }
            case .alineacion, .blanco, .generador:
                break
            }
            if let ruta = c.efecto, let base = t {
                let clave = MotorISF.clave(c.id, efecto: true, ruta: ruta)
                estados.insert(clave)
                // Mientras el efecto compila se ve el contenido sin él.
                if let f = isf.textura(ruta, clave: clave, parametros: c.parametrosDelEfecto, enlaces: c.enlacesDeAudioDelEfecto,
                                       entrada: (base.textura, !base.deAbajo), tamano: tamano,
                                       revision: revision, hora: hora, comandos: comandos) {
                    t = (f, true)
                }
            }
            r[c.id] = t
        }
        isf.conservar(estados)
        return r
    }

    /// Un shader se dibuja del tamaño de la superficie en el lienzo (a lo más 1920 por lado), redondeado a
    /// múltiplos de 32 para no rehacer sus texturas con cada empujón de una esquina. Con calor, más chico.
    private static func tamanoDeShader(_ s: Superficie) -> (Int, Int) {
        let xs = s.pts.map(\.x), ys = s.pts.map(\.y)
        let w = (xs.max() ?? 0) - (xs.min() ?? 0), h = (ys.max() ?? 0) - (ys.min() ?? 0)
        let f = min(1, 1920 / max(w, h, 1)) * Vigilante.compartido.escalaDeShaders
        func lado(_ x: Double) -> Int { min(max(Int((x * f / 32).rounded(.up)) * 32, 32), 1920) }
        return (lado(w), lado(h))
    }

    /// Con poca memoria: suelta las imágenes y los videos que ninguna superficie usa, y lo que sobra de los shaders.
    func liberar(dejando mapeo: Mapeo) {
        var nombres = Set<String>()
        for c in mapeo.capas {
            switch c.contenido {
            case .imagen(let n), .video(let n): nombres.insert(n)
            default: break
            }
        }
        medios.liberar(dejando: nombres)
        isf.liberar()
    }

    private static func clave(_ fragmento: String, _ mezcla: Mezcla) -> String {
        "\(fragmento) \(mezcla.rawValue)"
    }

    /// Todas se crean al arrancar (si una falla no hay motor), así que aquí siempre existe.
    private func tuberia(_ fragmento: String, _ mezcla: Mezcla) -> MTLRenderPipelineState {
        tuberias[Self.clave(fragmento, mezcla)]!
    }

    /// Dos triángulos que cubren todo el lienzo, para poner encima la textura de una máscara.
    private func cuadroDe(_ lienzo: Punto) -> (vertices: MTLBuffer, indices: MTLBuffer)? {
        if let q = todoElLienzo, q.lienzo == lienzo { return (q.vertices, q.indices) }
        let pts = [Punto(0, 0), Punto(lienzo.x, 0), lienzo, Punto(0, lienzo.y)]
        let (v, i) = mallaDeDibujo(Superficie(forma: .cuadro, pts: pts), divisiones: 1)
        guard let bv = gpu.makeBuffer(bytes: v, length: v.count * MemoryLayout<VerticeDeDibujo>.stride, options: []),
              let bi = gpu.makeBuffer(bytes: i, length: i.count * MemoryLayout<UInt16>.stride, options: [])
        else { return nil }
        todoElLienzo = (lienzo, bv, bi)
        return (bv, bi)
    }

    /// La forma de la máscara en una textura del tamaño del lienzo (a lo más 1920 de ancho, para que dibujarla
    /// al arrastrar no tarde): blanco adentro, negro afuera, y la orilla difuminada. Se rehace solo si cambia.
    private func tapaDe(_ c: CapaDeMapeo, lienzo: Punto) -> MTLTexture? {
        if let t = tapas[c.id], t.superficie == c.superficie, t.difuminado == c.difuminado, t.lienzo == lienzo {
            return t.textura
        }
        let tramos = tramosBezier(c.superficie.pts, picos: c.superficie.picos, asas: c.superficie.asas)
        let f = min(1, 1920 / lienzo.x)
        let (w, h) = (max(Int(lienzo.x * f), 1), max(Int(lienzo.y * f), 1))
        guard let primero = tramos.first,
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { return nil }
        func cg(_ p: Punto) -> CGPoint { CGPoint(x: p.x, y: p.y) }
        let camino = CGMutablePath()
        camino.move(to: cg(primero.a))
        for t in tramos { camino.addCurve(to: cg(t.b), control1: cg(t.c1), control2: cg(t.c2)) }
        camino.closeSubpath()
        // La memoria empieza por la fila de arriba: se voltea para dibujar con y hacia abajo, como el lienzo.
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: f, y: -f)
        ctx.setFillColor(gray: 1, alpha: 1)
        let borroso = c.difuminado * lienzo.y * f
        if borroso >= 0.5 {
            // Para difuminar, la forma se rellena fuera del lienzo y solo cae su sombra borrosa, centrada en la orilla.
            let lejos = lienzo.x * 2
            ctx.setShadow(offset: CGSize(width: -lejos * f, height: 0), blur: borroso, color: CGColor(gray: 1, alpha: 1))
            ctx.translateBy(x: lejos, y: 0)
        }
        ctx.addPath(camino)
        ctx.fillPath()
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: w, height: h, mipmapped: false)
        d.usage = .shaderRead
        guard let datos = ctx.data, let textura = gpu.makeTexture(descriptor: d) else { return nil }
        textura.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: datos, bytesPerRow: ctx.bytesPerRow)
        tapas[c.id] = (c.superficie, c.difuminado, lienzo, textura)
        return textura
    }

    /// La malla se sube a la GPU solo cuando cambia la superficie. Un búfer nuevo en cada cambio,
    /// para no escribir encima del que la GPU puede estar leyendo.
    private func mallaDe(_ c: CapaDeMapeo) -> (vertices: MTLBuffer, indices: MTLBuffer, cuenta: Int)? {
        let s = c.superficie
        if let m = mallas[c.id], m.superficie == s { return (m.vertices, m.indices, m.cuenta) }
        // Con perspectiva válida, sin malla de ajuste y sin lados curvos, una celda es exacta (ver Dibujo.swift).
        let exacta = s.malla == nil && !s.tieneCurvas && s.pts.count == 4 && Homografia(s.pts) != nil
        let (v, i) = mallaDeDibujo(s, divisiones: exacta ? 1 : 32)
        guard !i.isEmpty,
              let bv = gpu.makeBuffer(bytes: v, length: v.count * MemoryLayout<VerticeDeDibujo>.stride, options: []),
              let bi = gpu.makeBuffer(bytes: i, length: i.count * MemoryLayout<UInt16>.stride, options: [])
        else {
            mallas[c.id] = nil
            return nil
        }
        mallas[c.id] = (s, bv, bi, i.count)
        return (bv, bi, i.count)
    }
}

/// Imágenes y videos convertidos en texturas de Metal. Cada archivo se abre una vez aunque lo usen
/// varias superficies, y cada video lleva su propio reproductor en bucle.
final class Medios {
    private final class Video {
        let clave: String
        let reproductor: AVPlayer
        let salida: AVPlayerItemVideoOutput
        var alTerminar: (any NSObjectProtocol)?
        var cuadro: MTLTexture?
        /// Las texturas del video se guardan unos cuadros: la GPU puede seguir leyendo la anterior.
        var enUso: [CVMetalTexture] = []

        init(clave: String, reproductor: AVPlayer, salida: AVPlayerItemVideoOutput) {
            (self.clave, self.reproductor, self.salida) = (clave, reproductor, salida)
        }
    }

    private let gpu: MTLDevice
    private var cache: CVMetalTextureCache?
    private var imagenes: [String: MTLTexture?] = [:]
    private var videos: [String: Video] = [:]

    init(gpu: MTLDevice) {
        self.gpu = gpu
        CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, gpu, nil, &cache)
    }

    func textura(imagen nombre: String, revision: Int) -> MTLTexture? {
        let clave = "\(nombre)#\(revision)"
        if let t = imagenes[clave] { return t }
        let url = Proyecto.carpetaDeMedios.appending(path: nombre)
        let opciones: [MTKTextureLoader.Option: Any] = [.SRGB: false, .origin: MTKTextureLoader.Origin.topLeft]
        var t: MTLTexture?
        do {
            t = try MTKTextureLoader(device: gpu).newTexture(URL: url, options: opciones)
        } catch {
            registro.error("no se pudo abrir \(nombre, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
        // Con otra revisión, la versión anterior del mismo archivo ya no sirve.
        imagenes = imagenes.filter { !$0.key.hasPrefix("\(nombre)#") }
        imagenes[clave] = t
        return t
    }

    func textura(video nombre: String, revision: Int, hora: CFTimeInterval) -> MTLTexture? {
        let clave = "\(nombre)#\(revision)"
        if videos[nombre]?.clave != clave { abrirVideo(nombre, clave: clave) }
        guard let v = videos[nombre] else { return nil }
        if v.reproductor.rate == 0 { v.reproductor.play() }
        let t = v.salida.itemTime(forHostTime: hora)
        if v.salida.hasNewPixelBuffer(forItemTime: t),
           let pb = v.salida.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: nil),
           let cache {
            var cv: CVMetalTexture?
            CVMetalTextureCacheCreateTextureFromImage(kCFAllocatorDefault, cache, pb, nil, Motor.formato,
                                                      CVPixelBufferGetWidth(pb), CVPixelBufferGetHeight(pb), 0, &cv)
            if let cv, let tex = CVMetalTextureGetTexture(cv) {
                v.enUso.append(cv)
                if v.enUso.count > 3 { v.enUso.removeFirst() }
                v.cuadro = tex
            }
        }
        return v.cuadro
    }

    /// Con poca memoria: se sueltan las imágenes y los videos que no están en `nombres`.
    func liberar(dejando nombres: Set<String>) {
        imagenes = imagenes.filter { k, _ in nombres.contains { k.hasPrefix("\($0)#") } }
        for (n, v) in videos where !nombres.contains(n) {
            v.reproductor.pause()
            if let o = v.alTerminar { NotificationCenter.default.removeObserver(o) }
            videos[n] = nil
        }
        if let cache { CVMetalTextureCacheFlush(cache, 0) }
    }

    /// Los videos que ninguna superficie visible usa se pausan, para no gastar batería decodificándolos.
    func pausarVideos(menos usados: Set<String>) {
        for (nombre, v) in videos where !usados.contains(nombre) && v.reproductor.rate != 0 {
            v.reproductor.pause()
        }
    }

    private func abrirVideo(_ nombre: String, clave: String) {
        if let viejo = videos[nombre] {
            viejo.reproductor.pause()
            if let o = viejo.alTerminar { NotificationCenter.default.removeObserver(o) }
        }
        let item = AVPlayerItem(url: Proyecto.carpetaDeMedios.appending(path: nombre))
        let salida = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ])
        item.add(salida)
        let reproductor = AVPlayer(playerItem: item)
        // Sin sonido por ahora: el audio del show llega en la Fase 5.
        reproductor.isMuted = true
        reproductor.actionAtItemEnd = .none
        let v = Video(clave: clave, reproductor: reproductor, salida: salida)
        v.alTerminar = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.videos[nombre]?.reproductor.seek(to: .zero)
            }
        }
        videos[nombre] = v
        reproductor.play()
    }
}
