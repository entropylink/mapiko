// La cámara de los shaders: una cámara USB (la Brio) si está conectada, si no la de atrás del iPad. Se enciende
// sola cuando un shader pide `camera` o `cameraMask`, y se apaga cuando ninguno la pide en unos segundos, para
// no calentar el iPad. Vision saca la silueta de las personas: blanco donde hay alguien, aunque les caiga la
// proyección encima. Para que un brazo o una pierna que se mueve rápido no se pierda, la pose (el esqueleto) que
// también ve Vision rellena brazos y piernas donde la silueta se quedó corta, y la de las manos (21 puntos por mano)
// pone cada dedo. Al final la silueta chica de Vision se pasa al tamaño de la cámara siguiendo las orillas de la
// imagen (Silueta.metal): los dedos y el contorno salen al centímetro.
import AVFoundation
import Metal
import Observation
import Vision
import os

nonisolated private let registroDeCamara = Logger(subsystem: "mx.entropy.mapiko", category: "camara")

/// Lo último que vio la cámara y su silueta, como texturas. Lo escribe la cola de la cámara y lo lee el dibujo.
nonisolated final class CapturaDeCamara: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let sesion = AVCaptureSession()
    let cola = DispatchQueue(label: "mx.entropy.mapiko.camara")
    private let gpu: any MTLDevice
    private var cache: CVMetalTextureCache?
    private let peticion = VNGeneratePersonSegmentationRequest()
    private let pose = VNDetectHumanBodyPoseRequest()
    private let manos: VNDetectHumanHandPoseRequest = {
        let r = VNDetectHumanHandPoseRequest()
        r.maximumHandCount = 4
        return r
    }()
    private let refinador: RefinadorDeSilueta?
    /// La silueta del cuadro anterior, ya con brazos y piernas: suaviza el parpadeo de un cuadro a otro.
    private var anterior: [UInt8] = []
    private let manejador = VNSequenceRequestHandler()
    private var salida: AVCaptureVideoDataOutput?
    /// Tres texturas que se turnan para la silueta: la GPU puede seguir leyendo las de los cuadros anteriores.
    private var siluetas: [any MTLTexture] = []
    private var turno = 0
    private var cuadro = 0

    private let cerrojo = NSLock()
    /// Guarda el búfer de la cámara mientras su textura se usa.
    private var color: CVMetalTexture?
    private var silueta: (any MTLTexture)?
    /// El último cuadro tal cual y su número, para las fotos del AI mapping.
    private var ultimo: (bufer: CVPixelBuffer, numero: Int)?
    /// Con calor o en Modo Frío, la silueta va cada tantos segundos en lugar de en cada cuadro, y con `ligera`
    /// usa la calidad rápida, busca las manos una de cada dos veces y no se afina la orilla.
    private var ligera = false
    private var cada = 0.0
    /// En qué segundo del video fue la última y cuántas van. Solo en `cola`.
    private var horaDeSilueta = -1.0
    private var siluetasHechas = 0
    /// Solo si algún shader lee la silueta: con Bright UV o Dark Backlight la IA no corre.
    private var conSilueta = false

    init(gpu: any MTLDevice) {
        self.gpu = gpu
        refinador = RefinadorDeSilueta(gpu: gpu)
        super.init()
        CVMetalTextureCacheCreate(nil, nil, gpu, nil, &cache)
        peticion.qualityLevel = .balanced
        peticion.outputPixelFormat = kCVPixelFormatType_OneComponent8
    }

    func texturas() -> (imagen: (any MTLTexture)?, silueta: (any MTLTexture)?) {
        cerrojo.lock()
        defer { cerrojo.unlock() }
        return (color.flatMap { CVMetalTextureGetTexture($0) }, silueta)
    }

    func foto() -> (bufer: CVPixelBuffer, numero: Int)? {
        cerrojo.lock()
        defer { cerrojo.unlock() }
        return ultimo
    }

    /// Durante el escaneo del AI mapping la cámara no corrige sola la luz, el color ni el foco: si no, cada patrón
    /// se vería con otra exposición. Corre en `cola`.
    func fijarExposicion(_ si: Bool) {
        guard let d = (sesion.inputs.first as? AVCaptureDeviceInput)?.device, (try? d.lockForConfiguration()) != nil else { return }
        let (exposicion, color, foco): (AVCaptureDevice.ExposureMode, AVCaptureDevice.WhiteBalanceMode, AVCaptureDevice.FocusMode) =
            si ? (.locked, .locked, .locked) : (.continuousAutoExposure, .continuousAutoWhiteBalance, .continuousAutoFocus)
        if d.isExposureModeSupported(exposicion) { d.exposureMode = exposicion }
        if d.isWhiteBalanceModeSupported(color) { d.whiteBalanceMode = color }
        if d.isFocusModeSupported(foco) { d.focusMode = foco }
        d.unlockForConfiguration()
    }

    func aligerar(_ si: Bool, cada segundos: Double) {
        cerrojo.lock()
        (ligera, cada) = (si, segundos)
        cerrojo.unlock()
    }

    func usarSilueta(_ si: Bool) {
        cerrojo.lock()
        conSilueta = si
        if !si { silueta = nil }
        cerrojo.unlock()
    }

    /// Conecta la cámara `id` y arranca. Devuelve por qué no se pudo. Corre en `cola`.
    func conectar(_ id: String, espejo: Bool) -> String? {
        sesion.beginConfiguration()
        for i in sesion.inputs { sesion.removeInput(i) }
        for o in sesion.outputs { sesion.removeOutput(o) }
        guard let d = AVCaptureDevice(uniqueID: id) else {
            sesion.commitConfiguration()
            return "The camera is gone."
        }
        do {
            let entrada = try AVCaptureDeviceInput(device: d)
            guard sesion.canAddInput(entrada) else {
                sesion.commitConfiguration()
                return "The camera is busy."
            }
            sesion.addInput(entrada)
        } catch {
            sesion.commitConfiguration()
            return "Couldn't open the camera: \(error.localizedDescription)"
        }
        // 720p basta para la silueta y pesa la mitad que 1080p. A 60 cuadros por segundo si la cámara puede (la Brio
        // sí): un baile rápido se lee con la mitad de distancia entre un cuadro y el siguiente.
        if !ponerSesenta(d), sesion.canSetSessionPreset(.hd1280x720) { sesion.sessionPreset = .hd1280x720 }
        // En la Mac la cámara no se apaga al cambiar de ventana: esto es solo del iPad.
        #if !targetEnvironment(macCatalyst)
        if sesion.isMultitaskingCameraAccessSupported { sesion.isMultitaskingCameraAccessEnabled = true }
        #endif
        let s = AVCaptureVideoDataOutput()
        s.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        s.alwaysDiscardsLateVideoFrames = true
        s.setSampleBufferDelegate(self, queue: cola)
        guard sesion.canAddOutput(s) else {
            sesion.commitConfiguration()
            return "The camera doesn't give video."
        }
        sesion.addOutput(s)
        salida = s
        sesion.commitConfiguration()
        ponerEspejo(espejo)
        if !sesion.isRunning { sesion.startRunning() }
        return nil
    }

    /// Escoge el formato de 1280 × 720 a 60 cuadros por segundo, si la cámara lo tiene. Con poca luz la cámara
    /// puede bajar a 30: solo se fija el mínimo de tiempo entre cuadros.
    private func ponerSesenta(_ d: AVCaptureDevice) -> Bool {
        let sesenta = CMTime(value: 1, timescale: 60)
        guard let f = d.formats.first(where: { f in
            let t = CMVideoFormatDescriptionGetDimensions(f.formatDescription)
            return t.width == 1280 && t.height == 720
                && f.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 59 && $0.minFrameDuration <= sesenta }
        }) else { return false }
        do {
            try d.lockForConfiguration()
            d.activeFormat = f
            d.activeVideoMinFrameDuration = sesenta
            d.unlockForConfiguration()
            return true
        } catch {
            return false
        }
    }

    /// Corre en `cola`.
    func ponerEspejo(_ si: Bool) {
        guard let c = salida?.connection(with: .video), c.isVideoMirroringSupported else { return }
        c.automaticallyAdjustsVideoMirroring = false
        c.isVideoMirrored = si
    }

    /// Corre en `cola`.
    func detener() {
        sesion.stopRunning()
        cerrojo.lock()
        color = nil
        silueta = nil
        ultimo = nil
        cerrojo.unlock()
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pb = CMSampleBufferGetImageBuffer(sampleBuffer), let cache else { return }
        var t: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(nil, cache, pb, nil, .bgra8Unorm,
                                                  CVPixelBufferGetWidth(pb), CVPixelBufferGetHeight(pb), 0, &t)
        cerrojo.lock()
        let (enFrio, minimo, pedida) = (ligera, cada, conSilueta)
        cerrojo.unlock()
        cuadro &+= 1
        var nueva: (any MTLTexture)?
        let hora = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        // Con una cámara a 30 y otra a 60 sale la misma cuenta; el 0.8 perdona lo que tiemblan los cuadros.
        if pedida, !(hora >= horaDeSilueta && hora - horaDeSilueta < minimo * 0.8) {
            horaDeSilueta = hora
            siluetasHechas &+= 1
            let calidad: VNGeneratePersonSegmentationRequest.QualityLevel = enFrio ? .fast : .balanced
            if peticion.qualityLevel != calidad { peticion.qualityLevel = calidad }
            let conManos = !enFrio || siluetasHechas % 2 == 0
            do {
                try manejador.perform(conManos ? [peticion, pose, manos] : [peticion, pose], on: pb)
                if let m = peticion.results?.first?.pixelBuffer {
                    nueva = copiar(m, poses: pose.results ?? [], manos: conManos ? manos.results ?? [] : [])
                    if !enFrio, let chica = nueva, let t, let imagen = CVMetalTextureGetTexture(t) {
                        nueva = refinador?.afinar(chica, con: imagen) ?? chica
                    }
                }
            } catch {
                registroDeCamara.error("sin silueta: \(error.localizedDescription, privacy: .public)")
            }
        }
        cerrojo.lock()
        if let t { color = t }
        if let nueva { silueta = nueva }
        ultimo = (pb, cuadro)
        cerrojo.unlock()
    }

    /// La máscara de Vision (un byte por punto), con brazos, piernas y dedos de las poses y suavizada contra el
    /// cuadro anterior, a una de las tres texturas de la silueta.
    private func copiar(_ m: CVPixelBuffer, poses: [VNHumanBodyPoseObservation],
                        manos: [VNHumanHandPoseObservation]) -> (any MTLTexture)? {
        let w = CVPixelBufferGetWidth(m), h = CVPixelBufferGetHeight(m)
        if siluetas.count != 3 || siluetas[0].width != w || siluetas[0].height != h {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: w, height: h, mipmapped: false)
            d.usage = .shaderRead
            d.storageMode = .shared
            siluetas = (0..<3).compactMap { _ in gpu.makeTexture(descriptor: d) }
            guard siluetas.count == 3 else { return nil }
            anterior = []
        }
        var mascara = [UInt8](repeating: 0, count: w * h)
        CVPixelBufferLockBaseAddress(m, .readOnly)
        guard let base = CVPixelBufferGetBaseAddress(m) else {
            CVPixelBufferUnlockBaseAddress(m, .readOnly)
            return nil
        }
        let fila = CVPixelBufferGetBytesPerRow(m)
        mascara.withUnsafeMutableBytes { destino in
            for y in 0..<h { destino.baseAddress!.advanced(by: y * w).copyMemory(from: base.advanced(by: y * fila), byteCount: w) }
        }
        CVPixelBufferUnlockBaseAddress(m, .readOnly)
        for p in poses { rellenarExtremidades(p, en: &mascara, w, h) }
        for p in manos { rellenarMano(p, en: &mascara, w, h) }
        // Lo que aparece entra de golpe (un brazo que se mueve no se queda atrás); lo que se va baja en dos cuadros:
        // así un hueco de un solo cuadro no parpadea.
        if anterior.count == mascara.count {
            for i in 0..<mascara.count where mascara[i] < anterior[i] {
                mascara[i] = UInt8((UInt16(mascara[i]) * 5 + UInt16(anterior[i]) * 3) / 8)
            }
        }
        anterior = mascara
        turno = (turno + 1) % 3
        let t = siluetas[turno]
        mascara.withUnsafeBytes { t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: w) }
        return t
    }

    /// Brazos y piernas de una pose, como cápsulas del grueso de una extremidad, sumados a la silueta. Solo si la
    /// silueta sí encontró a esa persona (su torso), para no inventar a alguien que no está.
    private func rellenarExtremidades(_ p: VNHumanBodyPoseObservation, en m: inout [UInt8], _ w: Int, _ h: Int) {
        guard let puntos = try? p.recognizedPoints(.all) else { return }
        // En puntos de la máscara, con la fila 0 arriba (Vision pone el origen abajo).
        func punto(_ j: VNHumanBodyPoseObservation.JointName) -> SIMD2<Double>? {
            guard let q = puntos[j], q.confidence > 0.3 else { return nil }
            return SIMD2(q.location.x * Double(w), (1 - q.location.y) * Double(h))
        }
        func valor(_ q: SIMD2<Double>) -> UInt8 {
            let (x, y) = (Int(q.x), Int(q.y))
            return x >= 0 && y >= 0 && x < w && y < h ? m[y * w + x] : 0
        }
        guard let cuello = punto(.neck), let raiz = punto(.root) else { return }
        let torso = ((cuello - raiz) * (cuello - raiz)).sum().squareRoot()
        guard torso > 4, valor((cuello + raiz) / 2) > 128 else { return }
        func capsula(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ radio: Double) {
            Self.capsula(a, b, radio * torso, en: &m, w, h)
        }
        let tramos: [(VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName, Double)] = [
            (.leftShoulder, .leftElbow, 0.10), (.leftElbow, .leftWrist, 0.08),
            (.rightShoulder, .rightElbow, 0.10), (.rightElbow, .rightWrist, 0.08),
            (.leftHip, .leftKnee, 0.14), (.leftKnee, .leftAnkle, 0.10),
            (.rightHip, .rightKnee, 0.14), (.rightKnee, .rightAnkle, 0.10)]
        for (a, b, radio) in tramos {
            if let pa = punto(a), let pb = punto(b) { capsula(pa, pb, radio) }
        }
        // La mano sigue al antebrazo un tercio más; el pie, un círculo en el tobillo.
        for (codo, muneca) in [(VNHumanBodyPoseObservation.JointName.leftElbow, VNHumanBodyPoseObservation.JointName.leftWrist),
                               (.rightElbow, .rightWrist)] {
            if let c = punto(codo), let mu = punto(muneca) { capsula(mu, mu + (mu - c) * 0.35, 0.07) }
        }
        for tobillo in [VNHumanBodyPoseObservation.JointName.leftAnkle, .rightAnkle] {
            if let t = punto(tobillo) { capsula(t, t, 0.09) }
        }
    }

    /// Una mano: la palma y cada dedo por sus cuatro puntos, del grueso de un dedo de verdad (relativo a lo que mide
    /// la mano). Solo si la muñeca o los nudillos caen en la silueta, para no pintar una mano que no es de nadie.
    private func rellenarMano(_ p: VNHumanHandPoseObservation, en m: inout [UInt8], _ w: Int, _ h: Int) {
        guard let puntos = try? p.recognizedPoints(.all) else { return }
        func punto(_ j: VNHumanHandPoseObservation.JointName) -> SIMD2<Double>? {
            guard let q = puntos[j], q.confidence > 0.3 else { return nil }
            return SIMD2(q.location.x * Double(w), (1 - q.location.y) * Double(h))
        }
        func valor(_ q: SIMD2<Double>) -> UInt8 {
            let (x, y) = (Int(q.x), Int(q.y))
            return x >= 0 && y >= 0 && x < w && y < h ? m[y * w + x] : 0
        }
        guard let muneca = punto(.wrist), let medio = punto(.middleMCP) else { return }
        let largo = ((medio - muneca) * (medio - muneca)).sum().squareRoot()
        guard largo > 1.5, max(valor(muneca), valor(medio)) > 100 else { return }
        // Un dedo mide un sexto de la muñeca al nudillo de en medio; nunca menos de tres cuartos de punto.
        let dedo = max(largo * 0.09, 0.75)
        func capsula(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ r: Double) { Self.capsula(a, b, r, en: &m, w, h) }
        capsula(muneca, medio, largo * 0.3)
        if let i = punto(.indexMCP), let c = punto(.littleMCP) { capsula(i, c, largo * 0.14) }
        let dedos: [[VNHumanHandPoseObservation.JointName]] = [
            [.thumbCMC, .thumbMP, .thumbIP, .thumbTip],
            [.indexMCP, .indexPIP, .indexDIP, .indexTip],
            [.middleMCP, .middlePIP, .middleDIP, .middleTip],
            [.ringMCP, .ringPIP, .ringDIP, .ringTip],
            [.littleMCP, .littlePIP, .littleDIP, .littleTip]]
        for (k, cadena) in dedos.enumerated() {
            // El pulgar sale de la muñeca.
            var antes: SIMD2<Double>? = k == 0 ? muneca : nil
            for (n, j) in cadena.enumerated() {
                guard let q = punto(j) else { antes = nil; continue }
                // La punta, un poco más delgada.
                if let a = antes { capsula(a, q, n == cadena.count - 1 ? dedo * 0.85 : dedo) }
                antes = q
            }
        }
    }

    /// Una cápsula (un segmento con grueso `r` en puntos de la máscara) sumada a la máscara, con orilla suave.
    private static func capsula(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ r: Double, en m: inout [UInt8], _ w: Int, _ h: Int) {
        let (x0, x1) = (max(Int(min(a.x, b.x) - r - 2), 0), min(Int(max(a.x, b.x) + r + 2), w - 1))
        let (y0, y1) = (max(Int(min(a.y, b.y) - r - 2), 0), min(Int(max(a.y, b.y) + r + 2), h - 1))
        guard x0 <= x1, y0 <= y1 else { return }
        let ab = b - a
        let largo = max((ab * ab).sum(), 1e-6)
        for y in y0...y1 {
            for x in x0...x1 {
                let q = SIMD2(Double(x) + 0.5, Double(y) + 0.5)
                let t = min(max(((q - a) * ab).sum() / largo, 0), 1)
                let d = q - (a + ab * t)
                // Orilla suave de un punto y medio: sin escalones.
                let cubre = min(max((r - (d * d).sum().squareRoot()) / 1.5 + 0.5, 0), 1)
                let v = UInt8(cubre * 240)
                if v > m[y * w + x] { m[y * w + x] = v }
            }
        }
    }
}

/// Pasa la silueta chica de Vision al tamaño de la cámara con el filtro guiado de Silueta.metal. Corre en la cola
/// de la cámara, con su propia cola de la GPU; cuesta menos de medio milisegundo en el M1.
nonisolated final class RefinadorDeSilueta: @unchecked Sendable {
    private let gpu: any MTLDevice
    private let cola: any MTLCommandQueue
    private let juntar, caja, coeficientes, aplicar: any MTLComputePipelineState
    /// Las de la máscara chica (dos de trabajo y la de a y b), y tres grandes que se turnan como las de la silueta.
    private var x, y, ab: (any MTLTexture)?
    private var grandes: [any MTLTexture] = []
    private var turno = 0

    init?(gpu: any MTLDevice) {
        guard let cola = gpu.makeCommandQueue(), let b = gpu.makeDefaultLibrary() else { return nil }
        func tuberia(_ n: String) -> (any MTLComputePipelineState)? {
            b.makeFunction(name: n).flatMap { try? gpu.makeComputePipelineState(function: $0) }
        }
        guard let j = tuberia("siluetaJuntar"), let c = tuberia("siluetaCaja"),
              let co = tuberia("siluetaCoeficientes"), let a = tuberia("siluetaAplicar") else {
            registroDeCamara.error("sin los shaders de la silueta fina")
            return nil
        }
        self.gpu = gpu
        self.cola = cola
        juntar = j
        caja = c
        coeficientes = co
        aplicar = a
    }

    func afinar(_ chica: any MTLTexture, con imagen: any MTLTexture) -> (any MTLTexture)? {
        let (w, h, W, H) = (chica.width, chica.height, imagen.width, imagen.height)
        guard W > w, H > h else { return nil }
        func textura(_ f: MTLPixelFormat, _ a: Int, _ b: Int) -> (any MTLTexture)? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: a, height: b, mipmapped: false)
            d.usage = [.shaderRead, .shaderWrite]
            d.storageMode = .private
            return gpu.makeTexture(descriptor: d)
        }
        if x?.width != w || x?.height != h {
            (x, y, ab) = (textura(.rgba32Float, w, h), textura(.rgba32Float, w, h), textura(.rg16Float, w, h))
        }
        if grandes.count != 3 || grandes[0].width != W || grandes[0].height != H {
            grandes = (0..<3).compactMap { _ in textura(.r8Unorm, W, H) }
        }
        guard let x, let y, let ab, grandes.count == 3,
              let cb = cola.makeCommandBuffer(), let e = cb.makeComputeCommandEncoder() else { return nil }
        turno = (turno + 1) % 3
        let salida = grandes[turno]
        // La ventana: unos 7 puntos de la cámara a cada lado. Eps: qué tanto contraste hace falta para seguir una orilla.
        var radio = Int32(max(2, (Double(w) / 170).rounded()))
        var eps: Float = 0.0008
        func correr(_ t: any MTLComputePipelineState, _ texturas: [any MTLTexture], ancho: Int, alto: Int) {
            e.setComputePipelineState(t)
            for (i, tx) in texturas.enumerated() { e.setTexture(tx, index: i) }
            let g = MTLSize(width: 16, height: 16, depth: 1)
            e.dispatchThreadgroups(MTLSize(width: (ancho + 15) / 16, height: (alto + 15) / 16, depth: 1), threadsPerThreadgroup: g)
        }
        func cajas(_ de: any MTLTexture, _ medio: any MTLTexture, _ a: any MTLTexture) {
            var lado = SIMD2<Int32>(1, 0), abajo = SIMD2<Int32>(0, 1)
            e.setBytes(&radio, length: 4, index: 1)
            e.setBytes(&lado, length: 8, index: 0)
            correr(caja, [de, medio], ancho: w, alto: h)
            e.setBytes(&abajo, length: 8, index: 0)
            correr(caja, [medio, a], ancho: w, alto: h)
        }
        correr(juntar, [imagen, chica, x], ancho: w, alto: h)
        cajas(x, y, x)
        e.setBytes(&eps, length: 4, index: 0)
        correr(coeficientes, [x, y], ancho: w, alto: h)
        cajas(y, x, ab)
        correr(aplicar, [imagen, ab, salida], ancho: W, alto: H)
        e.endEncoding()
        cb.commit()
        // La cámara espera a la GPU (menos de un milisegundo): así la textura ya está lista cuando el dibujo la lee.
        cb.waitUntilCompleted()
        return cb.status == .completed ? salida : nil
    }
}

/// Una cámara que ve el iPad, para la lista del panel.
struct CamaraVista: Hashable {
    let id: String
    let nombre: String
    let externa: Bool
}

@Observable
final class Camara {
    static let compartida = Camara()

    private(set) var encendida = false
    private(set) var sinPermiso = false
    /// Cuál se está usando: el nombre de la cámara USB o "iPad camera".
    private(set) var nombre = ""
    private(set) var externa = false
    private(set) var falla: String?
    /// Las cámaras que ve el iPad ahora, para escoger a mano.
    private(set) var disponibles: [CamaraVista] = []
    /// La que se escogió a mano (su uniqueID); `nil` escoge sola: la USB si hay, si no la de atrás.
    var escogida = UserDefaults.standard.string(forKey: "camaraEscogida") {
        didSet {
            UserDefaults.standard.set(escogida, forKey: "camaraEscogida")
            escoger()
        }
    }
    /// Voltea la imagen de lado a lado: con la cámara viendo de frente a quien baila y la proyección detrás de
    /// esa persona, así la silueta se mueve hacia el mismo lado que ella.
    var espejo = UserDefaults.standard.bool(forKey: "camaraEspejo") {
        didSet {
            UserDefaults.standard.set(espejo, forKey: "camaraEspejo")
            if let c = captura {
                let e = espejo
                c.cola.async { c.ponerEspejo(e) }
            }
        }
    }

    @ObservationIgnored private var captura: CapturaDeCamara?
    @ObservationIgnored private var ultimoUso: CFTimeInterval = 0
    @ObservationIgnored private var ultimaSilueta: CFTimeInterval = 0
    @ObservationIgnored private var siluetaEncendida = false
    @ObservationIgnored private var vueltas = 0
    @ObservationIgnored private var reloj: Timer?
    @ObservationIgnored private var avisos: [any NSObjectProtocol] = []
    /// La que está conectada ahora, para no reconectar si no cambió.
    @ObservationIgnored private var conectada: String?
    @ObservationIgnored private var otrasAnotadas: [String] = []

    private init() {}

    /// Lo que ven los shaders. La primera vez enciende la cámara; mientras arranca, `nil`. Con `silueta`, un
    /// shader la está leyendo: la IA corre mientras alguno la pida.
    func texturas(gpu: any MTLDevice, silueta: Bool) -> (imagen: (any MTLTexture)?, silueta: (any MTLTexture)?) {
        let ahora = CACurrentMediaTime()
        ultimoUso = ahora
        if !encendida { encender(gpu) }
        if silueta {
            ultimaSilueta = ahora
            if !siluetaEncendida {
                siluetaEncendida = true
                captura?.usarSilueta(true)
            }
        }
        return captura?.texturas() ?? (nil, nil)
    }

    /// Para el AI mapping: el último cuadro de la cámara y su número (crece con cada cuadro). La enciende si hace
    /// falta y la mantiene encendida mientras se pida, como un shader.
    func foto(gpu: any MTLDevice) -> (bufer: CVPixelBuffer, numero: Int)? {
        _ = texturas(gpu: gpu, silueta: false)
        return captura?.foto()
    }

    func fijarExposicion(_ si: Bool) {
        guard let c = captura else { return }
        c.cola.async { c.fijarExposicion(si) }
    }

    private func encender(_ gpu: any MTLDevice) {
        encendida = true
        siluetaEncendida = false
        let c = CapturaDeCamara(gpu: gpu)
        captura = c
        reloj = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            MainActor.assumeIsolated { Camara.compartida.revisarUso() }
        }
        Task { [self] in
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                if !sinPermiso { Bitacora.compartido.anotar("Camera: no permission. Allow it in Settings > Mapiko.") }
                sinPermiso = true
                return
            }
            sinPermiso = false
            guard captura === c else { return }
            // Al conectar o quitar la Brio se vuelve a escoger cámara.
            let centro = NotificationCenter.default
            for n in [AVCaptureDevice.wasConnectedNotification, AVCaptureDevice.wasDisconnectedNotification] {
                avisos.append(centro.addObserver(forName: n, object: nil, queue: .main) { _ in
                    MainActor.assumeIsolated { Camara.compartida.escoger() }
                })
            }
            // Si iPadOS le quita la cámara a la app (otra app la usa, o el iPad la apaga), que quede en la bitácora.
            avisos.append(centro.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: c.sesion, queue: .main) { n in
                let razon = (n.userInfo?[AVCaptureSessionInterruptionReasonKey] as? Int).flatMap(AVCaptureSession.InterruptionReason.init(rawValue:))
                MainActor.assumeIsolated { Camara.compartida.interrumpida(razon) }
            })
            avisos.append(centro.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: c.sesion, queue: .main) { _ in
                MainActor.assumeIsolated {
                    Camara.compartida.falla = nil
                    Bitacora.compartido.anotar("Camera is back.")
                }
            })
            avisos.append(centro.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: c.sesion, queue: .main) { n in
                let e = (n.userInfo?[AVCaptureSessionErrorKey] as? NSError)?.localizedDescription ?? "unknown error"
                MainActor.assumeIsolated {
                    Bitacora.compartido.anotar("Camera error: \(e)")
                    Camara.compartida.conectada = nil
                    Camara.compartida.escoger()
                }
            })
            escoger()
        }
    }

    /// La escogida a mano si está; si no, la cámara USB si hay una, y si no, la de atrás del iPad. Si es la misma
    /// que ya está conectada, no hace nada. También es "Look Again": vuelve a ver qué cámaras hay.
    func escoger() {
        // Sin tipo de medio: una cámara USB que el iPad anuncia como video con audio ("muxed") también cuenta.
        // Se quedan las que dan video.
        let encontradas = AVCaptureDevice.DiscoverySession(deviceTypes: [.external, .builtInWideAngleCamera],
                                                           mediaType: nil, position: .unspecified).devices
        let todas = encontradas.filter { $0.hasMediaType(.video) || $0.hasMediaType(.muxed) }
        let vistas = todas.map { CamaraVista(id: $0.uniqueID, nombre: Self.nombre($0), externa: $0.deviceType == .external) }
        if vistas != disponibles {
            disponibles = vistas
            Bitacora.compartido.anotar("Cameras the iPad sees: \(vistas.isEmpty ? "none" : vistas.map(\.nombre).joined(separator: ", ")).")
        }
        // Para la bitácora: los aparatos USB que el iPad ve aunque no den video (si la Brio sale aquí, el iPad la ve
        // pero no como cámara).
        let otras = encontradas.filter { !todas.contains($0) }.map { "\($0.localizedName) (\($0.deviceType.rawValue))" }
        if !otras.isEmpty, otras != otrasAnotadas {
            otrasAnotadas = otras
            Bitacora.compartido.anotar("Other capture devices without video: \(otras.joined(separator: ", ")).")
        }
        guard let c = captura else { return }
        guard let d = todas.first(where: { $0.uniqueID == escogida })
                ?? todas.first(where: { $0.deviceType == .external })
                ?? todas.first(where: { $0.position == .back }) ?? todas.first else {
            nombre = ""
            conectada = nil
            falla = "No camera found. Connect a USB camera."
            return
        }
        guard d.uniqueID != conectada else { return }
        conectada = d.uniqueID
        let esExterna = d.deviceType == .external
        let n = Self.nombre(d)
        let (id, e) = (d.uniqueID, espejo)
        c.cola.async {
            let error = c.conectar(id, espejo: e)
            Task { @MainActor in
                let cam = Camara.compartida
                guard cam.captura === c else { return }
                cam.falla = error
                if let error {
                    cam.conectada = nil
                    Bitacora.compartido.anotar("Camera: \(error)")
                } else if n != cam.nombre {
                    Bitacora.compartido.anotar("Camera: \(n).")
                }
                cam.nombre = error == nil ? n : ""
                cam.externa = esExterna
            }
        }
    }

    private static func nombre(_ d: AVCaptureDevice) -> String {
        if d.deviceType == .external { return d.localizedName }
        return d.position == .front ? "iPad front camera" : "iPad camera"
    }

    private func interrumpida(_ r: AVCaptureSession.InterruptionReason?) {
        let porque: String = switch r {
        case .videoDeviceNotAvailableWithMultipleForegroundApps: "another app on screen is in the way. Use Mapiko full screen."
        case .videoDeviceInUseByAnotherClient: "another app is using it."
        case .videoDeviceNotAvailableDueToSystemPressure: "the iPad is too hot."
        case .videoDeviceNotAvailableInBackground: "Mapiko is in the background."
        default: "iPadOS paused it."
        }
        falla = "Camera paused: \(porque)"
        Bitacora.compartido.anotar("Camera paused: \(porque)")
    }

    /// Cada 2 segundos: si ningún shader la pidió en 8, se apaga; si ninguno leyó la silueta en 3, la IA se
    /// detiene. También pasa lo del calor a la silueta: a 30 por segundo cuando los shaders van a 30, y ligera en
    /// Modo Frío o cuando ya se detuvo la vista previa.
    private func revisarUso() {
        let v = Vigilante.compartido
        captura?.aligerar(v.modoFrio || v.ritmo.vista == 0, cada: v.ritmo.shaders <= 30 ? 1.0 / 30 : 0)
        // Por si el aviso de "se conectó una cámara" no llega (pasa con algunos hubs): mientras se usa la del iPad,
        // se vuelve a buscar la USB, cada 10 segundos.
        vueltas += 1
        if encendida, !externa, escogida == nil, vueltas % 5 == 0 { escoger() }
        if siluetaEncendida, CACurrentMediaTime() - ultimaSilueta > 3 {
            siluetaEncendida = false
            captura?.usarSilueta(false)
        }
        guard encendida, CACurrentMediaTime() - ultimoUso > 8 else { return }
        apagar()
    }

    private func apagar() {
        encendida = false
        reloj?.invalidate()
        reloj = nil
        avisos.forEach { NotificationCenter.default.removeObserver($0) }
        avisos = []
        if let c = captura { c.cola.async { c.detener() } }
        captura = nil
        if !nombre.isEmpty { Bitacora.compartido.anotar("Camera off: no shader is using it.") }
        nombre = ""
        conectada = nil
        falla = nil
    }
}
