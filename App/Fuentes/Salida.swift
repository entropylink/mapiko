// Lo que va dentro de la ventana del proyector: el mapeo en Metal, o el patrón de prueba de la Fase 0.
// Lo mueve un CADisplayLink de la pantalla del proyector, así que dibuja a la frecuencia del proyector,
// no a la del iPad. En la Mac va en una ventana (VentanaDeSalida) y sigue a la pantalla donde esté la ventana.
import MapikoCore
import Observation
import QuartzCore
import SwiftUI
import UIKit

final class ControlDeSalida: UIViewController {
    /// La pantalla externa del iPad; `nil` en la ventana Projector de la Mac.
    private let pantalla: UIScreen?
    private let lienzo = VistaMetal()
    private let patron = UIHostingController(rootView: PatronDePrueba())
    /// La mira del editor, encima del mapeo: dos líneas que cruzan la pared por el punto que se mueve.
    private let mira = CAShapeLayer()
    private var miraDibujada: Punto?
    private var enlace: CADisplayLink?
    /// Cuándo se conectó, para anotar cuánto tardó el primer cuadro (pruebas de desconexión y de reanudar).
    private var conectadoEn: CFTimeInterval?

    init(pantalla: UIScreen?) {
        self.pantalla = pantalla
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("no se crea desde un storyboard")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        lienzo.frame = view.bounds
        lienzo.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        lienzo.capa.device = Motor.compartido?.gpu
        lienzo.capa.pixelFormat = Motor.formato
        lienzo.capa.framebufferOnly = true
        lienzo.capa.contentsScale = escala
        view.addSubview(lienzo)

        mira.strokeColor = UIColor(Marca.cian).cgColor
        mira.fillColor = nil
        mira.lineWidth = 2
        mira.shadowColor = UIColor.black.cgColor
        mira.shadowOpacity = 1
        mira.shadowRadius = 1.5
        mira.shadowOffset = .zero
        lienzo.layer.addSublayer(mira)

        addChild(patron)
        patron.view.frame = view.bounds
        patron.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        patron.view.backgroundColor = .black
        patron.didMove(toParent: self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let s = escala
        lienzo.capa.contentsScale = s
        lienzo.capa.drawableSize = CGSize(width: max(lienzo.bounds.width * s, 1), height: max(lienzo.bounds.height * s, 1))
        if pantalla == nil {
            EstadoSalida.compartido.conectar(ventana: lienzo.capa.drawableSize, puntos: lienzo.bounds.size, escala: s, hz: hzMax)
        }
    }

    // En la Mac la ventana arranca y se detiene sola: al abrirla y al cerrarla.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard pantalla == nil, enlace == nil else { return }
        arrancar()
        Bitacora.compartido.anotar("Projector window opened: \(Int(lienzo.capa.drawableSize.width))×\(Int(lienzo.capa.drawableSize.height)).")
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard pantalla == nil else { return }
        detener()
        EstadoSalida.compartido.desconectar()
        Bitacora.compartido.anotar("Projector window closed.")
    }

    /// Pixeles por punto de la pantalla donde se ve.
    private var escala: CGFloat {
        pantalla?.scale ?? view.window?.traitCollection.displayScale ?? 2
    }

    private var hzMax: Int {
        (pantalla ?? view.window?.windowScene?.screen)?.maximumFramesPerSecond ?? 60
    }

    func arrancar() {
        guard enlace == nil else { return }
        let e = pantalla?.displayLink(withTarget: self, selector: #selector(cuadro(_:)))
            ?? CADisplayLink(target: self, selector: #selector(cuadro(_:)))
        let hz = Float(hzMax)
        e.preferredFrameRateRange = CAFrameRateRange(minimum: hz, maximum: hz, preferred: hz)
        e.add(to: .main, forMode: .common)
        enlace = e
        conectadoEn = CACurrentMediaTime()
    }

    /// El CADisplayLink retiene a este controlador: hay que detenerlo al desconectar.
    func detener() {
        enlace?.invalidate()
        enlace = nil
        Medidor.compartido.pausar()
    }

    @objc private func cuadro(_ e: CADisplayLink) {
        let inicio = CACurrentMediaTime()
        // En Modo Frío o con mucho calor va a 30.
        let objetivo = Vigilante.compartido.cuadrosPorSegundo(hzMax)
        if Int(e.preferredFrameRateRange.preferred ?? 0) != objetivo {
            let hz = Float(objetivo)
            e.preferredFrameRateRange = CAFrameRateRange(minimum: hz, maximum: hz, preferred: hz)
        }
        let p = Proyecto.compartido
        let motor = Motor.compartido
        let enPatron = p.salida == .patron || motor == nil
        // El patrón solo existe mientras se ve: escondido, SwiftUI lo seguiría dibujando en cada cuadro.
        if enPatron != (patron.view.superview != nil) {
            if enPatron {
                patron.view.frame = view.bounds
                view.addSubview(patron.view)
            } else {
                patron.view.removeFromSuperview()
            }
        }
        if lienzo.isHidden != enPatron { lienzo.isHidden = enPatron }
        // Congelado, no se dibuja nada nuevo y el proyector se queda con el último cuadro. Blackout manda.
        if !enPatron, !p.congelado || p.apagon, let motor {
            let a = p.alAire(e.targetTimestamp)
            motor.dibujar(en: lienzo.capa, a.escena, desde: a.desde, revision: p.revision, hora: e.targetTimestamp)
        }
        // Solo si se edita la escena que está al aire: preparar la siguiente no debe enseñar nada en la pared.
        ponerMira(!enPatron && !p.show.modoShow && p.editandoAlAire ? p.miraEnProyector : nil, lienzo: p.mapeo.lienzo)
        Medidor.compartido.cuadro(e.timestamp, duracion: max(e.targetTimestamp - e.timestamp, 1 / Double(max(objetivo, 1))),
                                  ms: (CACurrentMediaTime() - inicio) * 1000)
        if let c = conectadoEn {
            conectadoEn = nil
            let b = Bitacora.compartido
            b.anotar(String(format: "First frame on the projector: %.1f s after connecting it, %.1f s after opening the app.",
                            inicio - c, inicio - b.inicio))
        }
    }
}

extension ControlDeSalida {
    private func ponerMira(_ punto: Punto?, lienzo l: Punto) {
        guard punto != miraDibujada else { return }
        miraDibujada = punto
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard let punto, l.x > 0, l.y > 0 else {
            mira.path = nil
            return
        }
        let b = lienzo.bounds
        mira.frame = b
        let q = CGPoint(x: punto.x / l.x * b.width, y: punto.y / l.y * b.height)
        let hueco: CGFloat = 12
        let path = UIBezierPath()
        path.move(to: CGPoint(x: q.x, y: 0)); path.addLine(to: CGPoint(x: q.x, y: q.y - hueco))
        path.move(to: CGPoint(x: q.x, y: q.y + hueco)); path.addLine(to: CGPoint(x: q.x, y: b.height))
        path.move(to: CGPoint(x: 0, y: q.y)); path.addLine(to: CGPoint(x: q.x - hueco, y: q.y))
        path.move(to: CGPoint(x: q.x + hueco, y: q.y)); path.addLine(to: CGPoint(x: b.width, y: q.y))
        mira.path = path.cgPath
    }
}

#if targetEnvironment(macCatalyst)
/// La salida en la Mac: una ventana que se arrastra a la pantalla del proyector y se pone en pantalla completa
/// (Control-Comando-F o el botón verde). Dibuja lo mismo que la pantalla externa del iPad.
struct VentanaDeSalida: UIViewControllerRepresentable {
    static let id = "salida"

    func makeUIViewController(context: Context) -> ControlDeSalida {
        ControlDeSalida(pantalla: nil)
    }

    func updateUIViewController(_ c: ControlDeSalida, context: Context) {}
}
#endif

class VistaMetal: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    var capa: CAMetalLayer { layer as! CAMetalLayer }
}

/// El mismo dibujo del proyector, en el editor del iPad: así se mapea viendo el contenido, con o sin proyector.
/// Lleva su propio CADisplayLink, el de la pantalla del iPad, mientras está en una ventana. Enseña la escena que
/// se edita o, con `programa`, lo que está saliendo por el proyector.
final class VistaPrevia: VistaMetal {
    private var enlace: CADisplayLink?
    /// La parte del lienzo que se ve, en pixeles del proyector (la lupa); `nil` es todo.
    var zona: CGRect?
    var programa = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        capa.device = Motor.compartido?.gpu
        capa.pixelFormat = Motor.formato
        capa.framebufferOnly = true
        isUserInteractionEnabled = false
        backgroundColor = .black
    }

    required init?(coder: NSCoder) {
        fatalError("no se crea desde un storyboard")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        enlace?.invalidate()
        enlace = nil
        guard let window else { return }
        capa.contentsScale = window.traitCollection.displayScale
        let e = CADisplayLink(target: self, selector: #selector(cuadro(_:)))
        e.add(to: .main, forMode: .common)
        enlace = e
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let s = capa.contentsScale
        capa.drawableSize = CGSize(width: max(bounds.width * s, 1), height: max(bounds.height * s, 1))
    }

    @objc private func cuadro(_ e: CADisplayLink) {
        let p = Proyecto.compartido
        let objetivo = Vigilante.compartido.cuadrosDeVistaPrevia(window?.screen.maximumFramesPerSecond ?? 60)
        if Int(e.preferredFrameRateRange.preferred ?? 0) != objetivo {
            let hz = Float(objetivo)
            e.preferredFrameRateRange = CAFrameRateRange(minimum: hz, maximum: hz, preferred: hz)
        }
        // Sin Preview o con calor, la vista previa se detiene (también el monitor del modo Show) para dejarle la
        // GPU al proyector. Congelado, lo que sale por el proyector se queda quieto; una escena que se prepara
        // aparte sigue viva.
        let quieta = p.congelado && (programa || p.editandoAlAire)
        guard p.vistaPrevia, !quieta, !Vigilante.compartido.vistaPreviaEnPausa,
              let motor = Motor.compartido, bounds.width > 0 else { return }
        let a = programa ? p.alAire(e.targetTimestamp) : p.enEdicion(e.targetTimestamp)
        motor.dibujar(en: capa, a.escena, desde: a.desde, revision: p.revision, hora: e.targetTimestamp, zona: programa ? nil : zona)
    }
}

/// Cuadros por segundo y cuadros perdidos, para la prueba de 30 minutos a 60 fps.
/// Un cuadro se cuenta como perdido cuando entre dos llamadas del CADisplayLink pasó más de un refresco.
/// Huecos de más de medio segundo (iPad bloqueado, app en segundo plano) se cuentan aparte como pausas.
@Observable
final class Medidor {
    static let compartido = Medidor()

    private(set) var fps = 0
    private(set) var hz = 0
    private(set) var perdidos = 0
    private(set) var pausas = 0
    private(set) var msPorCuadro = 0.0
    private(set) var desde = Date()

    @ObservationIgnored private var anterior: CFTimeInterval = 0
    @ObservationIgnored private var inicioDelSegundo: CFTimeInterval = 0
    @ObservationIgnored private var cuadrosDelSegundo = 0
    @ObservationIgnored private var msDelSegundo = 0.0
    @ObservationIgnored private var perdidosVivos = 0
    @ObservationIgnored private var pausasVivas = 0

    func cuadro(_ t: CFTimeInterval, duracion: CFTimeInterval, ms: Double) {
        if anterior > 0, duracion > 0 {
            let hueco = t - anterior
            if hueco > 0.5 {
                pausasVivas += 1
            } else {
                let saltados = Int((hueco / duracion).rounded()) - 1
                if saltados > 0 { perdidosVivos += saltados }
            }
        }
        anterior = t
        cuadrosDelSegundo += 1
        msDelSegundo += ms
        if inicioDelSegundo == 0 { inicioDelSegundo = t }
        // La interfaz se actualiza una vez por segundo, no 60.
        if t - inicioDelSegundo >= 1 {
            fps = Int((Double(cuadrosDelSegundo) / (t - inicioDelSegundo)).rounded())
            if duracion > 0 { hz = Int((1 / duracion).rounded()) }
            msPorCuadro = msDelSegundo / Double(cuadrosDelSegundo)
            if perdidosVivos > perdidos {
                Bitacora.compartido.anotar("Dropped \(perdidosVivos - perdidos) frames (\(fps) fps, \(String(format: "%.1f", msPorCuadro)) ms per frame).")
            }
            if pausasVivas > pausas {
                Bitacora.compartido.anotar("Output stopped for more than half a second (iPad locked, another app, or the app froze).")
            }
            perdidos = perdidosVivos
            pausas = pausasVivas
            cuadrosDelSegundo = 0
            msDelSegundo = 0
            inicioDelSegundo = t
        }
    }

    /// Al desconectar: el siguiente cuadro no se compara con el último de antes.
    func pausar() {
        anterior = 0
        inicioDelSegundo = 0
        cuadrosDelSegundo = 0
        msDelSegundo = 0
        fps = 0
    }

    func reiniciar() {
        pausar()
        perdidosVivos = 0
        pausasVivas = 0
        perdidos = 0
        pausas = 0
        desde = Date()
    }
}
