// El motor de dibujo: todas las superficies visibles con su contenido, en Metal, en orden de abajo hacia arriba.
// Dibuja igual en el proyector y en la vista previa del iPad. Las mallas salen de MapikoCore (probadas en
// Windows); aquí solo se suben a la GPU y se dibujan.
import AVFoundation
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
}

final class Motor {
    /// `nil` solo si no hay GPU de Metal, lo que no pasa en un iPad real.
    static let compartido: Motor? = Motor()
    static let formato = MTLPixelFormat.bgra8Unorm

    let gpu: MTLDevice
    let medios: Medios
    private let cola: MTLCommandQueue
    private let conTextura: MTLRenderPipelineState
    private let blanco: MTLRenderPipelineState
    private let alineacion: MTLRenderPipelineState
    private let muestreo: MTLSamplerState
    private var mallas: [Int: (superficie: Superficie, vertices: MTLBuffer, indices: MTLBuffer, cuenta: Int)] = [:]

    private init?() {
        guard let gpu = MTLCreateSystemDefaultDevice(),
              let cola = gpu.makeCommandQueue(),
              let biblioteca = gpu.makeDefaultLibrary()
        else {
            registro.error("sin GPU de Metal o sin shaders compilados")
            return nil
        }
        func tuberia(_ fragmento: String) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = biblioteca.makeFunction(name: "vertice")
            d.fragmentFunction = biblioteca.makeFunction(name: fragmento)
            let color = d.colorAttachments[0]!
            color.pixelFormat = Motor.formato
            // El círculo y el difuminado se ven por transparencia sobre lo de abajo.
            color.isBlendingEnabled = true
            color.rgbBlendOperation = .add
            color.alphaBlendOperation = .add
            color.sourceRGBBlendFactor = .sourceAlpha
            color.sourceAlphaBlendFactor = .sourceAlpha
            color.destinationRGBBlendFactor = .oneMinusSourceAlpha
            color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            do {
                return try gpu.makeRenderPipelineState(descriptor: d)
            } catch {
                registro.error("shader \(fragmento, privacy: .public): \(error.localizedDescription, privacy: .public)")
                return nil
            }
        }
        let dm = MTLSamplerDescriptor()
        dm.minFilter = .linear
        dm.magFilter = .linear
        dm.sAddressMode = .clampToEdge
        dm.tAddressMode = .clampToEdge
        guard let t = tuberia("conTextura"), let b = tuberia("blanco"), let a = tuberia("alineacion"),
              let m = gpu.makeSamplerState(descriptor: dm)
        else { return nil }
        self.gpu = gpu
        self.cola = cola
        conTextura = t
        blanco = b
        alineacion = a
        muestreo = m
        medios = Medios(gpu: gpu)
    }

    /// Dibuja un cuadro del mapeo completo. `hora` es cuándo se va a ver (targetTimestamp del CADisplayLink),
    /// para pedirle a cada video justo ese cuadro.
    func dibujar(en capa: CAMetalLayer, mapeo: Mapeo, revision: Int, hora: CFTimeInterval) {
        guard let dibujable = capa.nextDrawable(), let comandos = cola.makeCommandBuffer() else { return }
        let pase = MTLRenderPassDescriptor()
        pase.colorAttachments[0].texture = dibujable.texture
        pase.colorAttachments[0].loadAction = .clear
        pase.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        pase.colorAttachments[0].storeAction = .store
        guard let cod = comandos.makeRenderCommandEncoder(descriptor: pase) else { return }

        var lienzo = SIMD2<Float>(Float(mapeo.lienzo.x), Float(mapeo.lienzo.y))
        cod.setVertexBytes(&lienzo, length: MemoryLayout<SIMD2<Float>>.stride, index: 1)
        cod.setFragmentSamplerState(muestreo, index: 0)
        var videosEnUso = Set<String>()
        for c in mapeo.capas where !c.oculta {
            guard let m = mallaDe(c) else { continue }
            let forma: Int32 = switch c.superficie.forma {
            case .cuadro: 0
            case .circulo: 1
            case .triangulo: 2
            }
            var estilo = Estilo(forma: forma, difuminado: Float(c.difuminado))
            cod.setVertexBuffer(m.vertices, offset: 0, index: 0)
            cod.setFragmentBytes(&estilo, length: MemoryLayout<Estilo>.stride, index: 0)
            var textura: MTLTexture?
            switch c.contenido {
            case .alineacion:
                break
            case .blanco:
                cod.setRenderPipelineState(blanco)
            case .imagen(let nombre):
                textura = medios.textura(imagen: nombre, revision: revision)
            case .video(let nombre):
                videosEnUso.insert(nombre)
                textura = medios.textura(video: nombre, revision: revision, hora: hora)
            }
            if let textura {
                cod.setRenderPipelineState(conTextura)
                cod.setFragmentTexture(textura, index: 0)
            } else if c.contenido != .blanco {
                // Rejilla, o sin archivo, o todavía sin el primer cuadro del video: la rejilla, para no dejar
                // la pieza a oscuras.
                cod.setRenderPipelineState(alineacion)
            }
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
    }

    /// La malla se sube a la GPU solo cuando cambia la superficie. Un búfer nuevo en cada cambio,
    /// para no escribir encima del que la GPU puede estar leyendo.
    private func mallaDe(_ c: CapaDeMapeo) -> (vertices: MTLBuffer, indices: MTLBuffer, cuenta: Int)? {
        let s = c.superficie
        if let m = mallas[c.id], m.superficie == s { return (m.vertices, m.indices, m.cuenta) }
        // Con perspectiva válida y sin malla de ajuste, una celda es exacta (ver Dibujo.swift).
        let exacta = s.malla == nil && s.pts.count == 4 && Homografia(s.pts) != nil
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
