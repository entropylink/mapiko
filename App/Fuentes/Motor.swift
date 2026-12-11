// El motor de dibujo: la superficie con su contenido, en Metal, a la frecuencia del proyector.
// La malla sale de MapikoCore (probada en Windows); aquí solo se sube a la GPU y se dibuja.
import AVFoundation
import CoreVideo
import MapikoCore
import Metal
import MetalKit
import QuartzCore
import os

private let registro = Logger(subsystem: "mx.entropy.mapiko", category: "motor")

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
    private var malla: (superficie: Superficie, vertices: MTLBuffer, indices: MTLBuffer, cuenta: Int)?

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
            d.colorAttachments[0].pixelFormat = Motor.formato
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

    /// Dibuja un cuadro. `hora` es cuándo se va a ver (targetTimestamp del CADisplayLink), para pedirle
    /// al video justo ese cuadro.
    func dibujar(en capa: CAMetalLayer, proyecto p: Proyecto, hora: CFTimeInterval) {
        guard let dibujable = capa.nextDrawable(), let comandos = cola.makeCommandBuffer() else { return }
        let pase = MTLRenderPassDescriptor()
        pase.colorAttachments[0].texture = dibujable.texture
        pase.colorAttachments[0].loadAction = .clear
        pase.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        pase.colorAttachments[0].storeAction = .store
        guard let cod = comandos.makeRenderCommandEncoder(descriptor: pase) else { return }

        if let m = mallaDe(p.superficie) {
            var lienzo = SIMD2<Float>(Float(p.lienzo.x), Float(p.lienzo.y))
            cod.setVertexBuffer(m.vertices, offset: 0, index: 0)
            cod.setVertexBytes(&lienzo, length: MemoryLayout<SIMD2<Float>>.stride, index: 1)
            switch (p.contenido, texturaDe(p, hora: hora)) {
            case (.blanco, _):
                cod.setRenderPipelineState(blanco)
            case (.imagen, let t?), (.video, let t?):
                cod.setRenderPipelineState(conTextura)
                cod.setFragmentTexture(t, index: 0)
                cod.setFragmentSamplerState(muestreo, index: 0)
            default:
                // Sin archivo, o todavía sin el primer cuadro del video: la rejilla, para no dejar la pieza a oscuras.
                cod.setRenderPipelineState(alineacion)
            }
            cod.drawIndexedPrimitives(type: .triangle, indexCount: m.cuenta, indexType: .uint16,
                                      indexBuffer: m.indices, indexBufferOffset: 0)
        }
        cod.endEncoding()
        comandos.present(dibujable)
        comandos.commit()
    }

    private func texturaDe(_ p: Proyecto, hora: CFTimeInterval) -> MTLTexture? {
        if p.contenido != .video { medios.pausarVideo() }
        switch p.contenido {
        case .imagen:
            guard let nombre = p.archivoImagen else { return nil }
            return medios.textura(imagen: nombre, revision: p.revision)
        case .video:
            guard let nombre = p.archivoVideo else { return nil }
            return medios.textura(video: nombre, revision: p.revision, hora: hora)
        case .alineacion, .blanco:
            return nil
        }
    }

    /// La malla se sube a la GPU solo cuando cambia la superficie. Un búfer nuevo en cada cambio,
    /// para no escribir encima del que la GPU puede estar leyendo.
    private func mallaDe(_ s: Superficie) -> (vertices: MTLBuffer, indices: MTLBuffer, cuenta: Int)? {
        if let malla, malla.superficie == s { return (malla.vertices, malla.indices, malla.cuenta) }
        // Con perspectiva válida y sin malla de ajuste, una celda es exacta (ver Dibujo.swift).
        let exacta = s.malla == nil && s.pts.count == 4 && Homografia(s.pts) != nil
        let (v, i) = mallaDeDibujo(s, divisiones: exacta ? 1 : 32)
        guard !i.isEmpty,
              let bv = gpu.makeBuffer(bytes: v, length: v.count * MemoryLayout<VerticeDeDibujo>.stride, options: []),
              let bi = gpu.makeBuffer(bytes: i, length: i.count * MemoryLayout<UInt16>.stride, options: [])
        else {
            malla = nil
            return nil
        }
        malla = (s, bv, bi, i.count)
        return (bv, bi, i.count)
    }
}

/// Imagen y video convertidos en texturas de Metal.
final class Medios {
    private let gpu: MTLDevice
    private var cache: CVMetalTextureCache?
    private var imagenCargada: (clave: String, textura: MTLTexture?)?
    private var videoAbierto: (clave: String, reproductor: AVPlayer, salida: AVPlayerItemVideoOutput)?
    private var alTerminar: (any NSObjectProtocol)?
    private var cuadroDeVideo: MTLTexture?
    /// Las texturas del video se guardan unos cuadros: la GPU puede seguir leyendo la anterior.
    private var enUso: [CVMetalTexture] = []

    init(gpu: MTLDevice) {
        self.gpu = gpu
        CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, gpu, nil, &cache)
    }

    func textura(imagen nombre: String, revision: Int) -> MTLTexture? {
        let clave = "\(nombre)#\(revision)"
        if imagenCargada?.clave != clave {
            let url = Proyecto.carpetaDeMedios.appending(path: nombre)
            let opciones: [MTKTextureLoader.Option: Any] = [.SRGB: false, .origin: MTKTextureLoader.Origin.topLeft]
            var t: MTLTexture?
            do {
                t = try MTKTextureLoader(device: gpu).newTexture(URL: url, options: opciones)
            } catch {
                registro.error("no se pudo abrir \(nombre, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
            imagenCargada = (clave, t)
        }
        return imagenCargada?.textura
    }

    func textura(video nombre: String, revision: Int, hora: CFTimeInterval) -> MTLTexture? {
        let clave = "\(nombre)#\(revision)"
        if videoAbierto?.clave != clave { abrirVideo(nombre, clave: clave) }
        guard let v = videoAbierto else { return nil }
        if v.reproductor.rate == 0 { v.reproductor.play() }
        let t = v.salida.itemTime(forHostTime: hora)
        if v.salida.hasNewPixelBuffer(forItemTime: t),
           let pb = v.salida.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: nil),
           let cache {
            var cv: CVMetalTexture?
            CVMetalTextureCacheCreateTextureFromImage(kCFAllocatorDefault, cache, pb, nil, Motor.formato,
                                                      CVPixelBufferGetWidth(pb), CVPixelBufferGetHeight(pb), 0, &cv)
            if let cv, let tex = CVMetalTextureGetTexture(cv) {
                enUso.append(cv)
                if enUso.count > 3 { enUso.removeFirst() }
                cuadroDeVideo = tex
            }
        }
        return cuadroDeVideo
    }

    func pausarVideo() {
        if let r = videoAbierto?.reproductor, r.rate != 0 { r.pause() }
    }

    private func abrirVideo(_ nombre: String, clave: String) {
        if let alTerminar { NotificationCenter.default.removeObserver(alTerminar) }
        videoAbierto?.reproductor.pause()
        cuadroDeVideo = nil
        enUso = []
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
        alTerminar = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.videoAbierto?.reproductor.seek(to: .zero)
            }
        }
        videoAbierto = (clave, reproductor, salida)
        reproductor.play()
    }
}
