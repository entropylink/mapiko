// Cuando un shader se dibuja más chico para que alcance la GPU, MetalFX (el escalador de Apple que usan los
// juegos) lo agranda al tamaño de la superficie reconstruyendo orillas y detalle, en vez de estirar pixeles.
// Si el iPad no tiene MetalFX, la textura chica se usa tal cual y el muestreo lineal la suaviza. El simulador
// (las capturas de la interfaz) no tiene MetalFX: ahí nunca agranda.
import Metal
import QuartzCore
#if canImport(MetalFX)
import MetalFX

final class Reescalador {
    private let gpu: any MTLDevice
    let disponible: Bool
    /// Por superficie: su escalador (de un tamaño de entrada a uno de salida), la textura grande y cuándo se usó.
    /// `entrada` es la última textura que agrandó: si llega la misma (el shader reusó su cuadro, o la pide otra
    /// pantalla), ya está agrandada.
    private var hechos: [String: (escalador: any MTLFXSpatialScaler, salida: any MTLTexture, uso: CFTimeInterval, entrada: ObjectIdentifier?)] = [:]
    private var ultimaLimpieza: CFTimeInterval = 0

    init(gpu: any MTLDevice) {
        self.gpu = gpu
        disponible = MTLFXSpatialScalerDescriptor.supportsDevice(gpu)
    }

    /// La textura `t` agrandada a `w` × `h`. `nil` si no hace falta (ya es de ese tamaño) o no se puede.
    func agrandar(_ t: any MTLTexture, a w: Int, _ h: Int, llave: String, hora: CFTimeInterval,
                  comandos: () -> (any MTLCommandBuffer)?) -> (any MTLTexture)? {
        guard disponible, w > t.width || h > t.height else { return nil }
        let k = "\(llave) \(t.width)x\(t.height) \(w)x\(h) \(t.pixelFormat.rawValue)"
        let hecho: (escalador: any MTLFXSpatialScaler, salida: any MTLTexture, uso: CFTimeInterval, entrada: ObjectIdentifier?)
        if let viejo = hechos[k] {
            hecho = viejo
        } else {
            let d = MTLFXSpatialScalerDescriptor()
            d.inputWidth = t.width
            d.inputHeight = t.height
            d.outputWidth = w
            d.outputHeight = h
            d.colorTextureFormat = t.pixelFormat
            d.outputTextureFormat = t.pixelFormat
            // Los shaders dan colores ya con gamma (como se ven), no luz lineal.
            d.colorProcessingMode = .perceptual
            guard let e = d.makeSpatialScaler(device: gpu) else { return nil }
            let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: t.pixelFormat, width: w, height: h, mipmapped: false)
            td.usage = e.outputTextureUsage.union(.shaderRead)
            td.storageMode = .private
            guard let salida = gpu.makeTexture(descriptor: td) else { return nil }
            hecho = (e, salida, hora, nil)
        }
        let entrada = ObjectIdentifier(t)
        if hecho.entrada == entrada {
            hechos[k] = hecho
            hechos[k]?.uso = hora
            return hecho.salida
        }
        guard let comandos = comandos() else { return nil }
        hechos[k] = (hecho.escalador, hecho.salida, hora, entrada)
        hecho.escalador.colorTexture = t
        hecho.escalador.outputTexture = hecho.salida
        hecho.escalador.inputContentWidth = t.width
        hecho.escalador.inputContentHeight = t.height
        hecho.escalador.encode(commandBuffer: comandos)
        // Lo de superficies que ya no se dibujan (o cambiaron de tamaño) se suelta a los dos segundos.
        if hora - ultimaLimpieza > 1 {
            ultimaLimpieza = hora
            hechos = hechos.filter { $0.value.uso > hora - 2 }
        }
        return hecho.salida
    }
}
#else
final class Reescalador {
    let disponible = false
    init(gpu: any MTLDevice) {}
    func agrandar(_ t: any MTLTexture, a w: Int, _ h: Int, llave: String, hora: CFTimeInterval,
                  comandos: () -> (any MTLCommandBuffer)?) -> (any MTLTexture)? { nil }
}
#endif
