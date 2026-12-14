// Las miniaturas de los shaders, para ver qué se elige antes de ponerlo: si la carpeta del shader trae una
// (thumbnail.jpg, como los Materials que exporta MadMapper) se usa esa; si no, MotorISF lo dibuja un par de
// segundos en chico. Se hacen de una en una, en segundo plano, y se guardan en Caches para la próxima vez.
import Metal
import MapikoCore
import Observation
import SwiftUI
import UIKit

@Observable
final class Miniaturas {
    static let compartido = Miniaturas()
    static let tamano = (256, 144)

    private(set) var imagenes: [URL: UIImage] = [:]
    /// Las que no compilaron: la galería enseña que no se pudo.
    private(set) var fallidas: Set<URL> = []

    @ObservationIgnored private var pendientes: [URL] = []
    @ObservationIgnored private var trabajando = false
    @ObservationIgnored private var cola: (any MTLCommandQueue)?
    @ObservationIgnored private var prueba: (any MTLTexture)?

    private init() {}

    func pedir(_ fs: URL) {
        guard imagenes[fs] == nil, !fallidas.contains(fs), !pendientes.contains(fs) else { return }
        if let img = Self.incluida(fs) ?? Self.guardada(fs) {
            imagenes[fs] = img
            return
        }
        pendientes.append(fs)
        guard !trabajando else { return }
        trabajando = true
        Task { await trabajar() }
    }

    private func trabajar() async {
        while let fs = pendientes.first {
            if let img = await dibujar(fs) {
                imagenes[fs] = img
                Self.guardar(img, de: fs)
            } else {
                fallidas.insert(fs)
            }
            pendientes.removeFirst()
        }
        trabajando = false
    }

    /// Espera a que compile (a lo más 20 s) y lo dibuja.
    private func dibujar(_ fs: URL) async -> UIImage? {
        guard let motor = Motor.compartido else { return nil }
        let isf = motor.isf
        let ruta = fs.path(percentEncoded: false)
        if cola == nil { cola = motor.gpu.makeCommandQueue() }
        guard let cola, case .success(let encabezado) = isf.encabezado(ruta, revision: 0) else { return nil }
        defer { isf.olvidar(ruta) }
        let entrada = encabezado.entradaDeEfecto != nil ? patronDePrueba(motor.gpu) : nil
        for _ in 0..<400 {
            guard let comandos = cola.makeCommandBuffer() else { return nil }
            if let t = isf.miniatura(ruta, tamano: Self.tamano, entrada: entrada, comandos: comandos) {
                return await leer(t, comandos: comandos, gpu: motor.gpu)
            }
            if isf.errores[ruta] != nil { return nil }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return nil
    }

    /// Copia la textura (privada, en medios flotantes) a memoria que se lee, y la vuelve imagen derecha.
    private func leer(_ t: any MTLTexture, comandos: any MTLCommandBuffer, gpu: any MTLDevice) async -> UIImage? {
        let (w, h) = (t.width, t.height)
        let porFila = w * 8
        guard let bufer = gpu.makeBuffer(length: porFila * h, options: .storageModeShared),
              let copia = comandos.makeBlitCommandEncoder() else { return nil }
        copia.copy(from: t, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
                   sourceSize: MTLSize(width: w, height: h, depth: 1), to: bufer, destinationOffset: 0,
                   destinationBytesPerRow: porFila, destinationBytesPerImage: porFila * h)
        copia.endEncoding()
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            comandos.addCompletedHandler { _ in c.resume() }
            comandos.commit()
        }
        let medios = bufer.contents().bindMemory(to: Float16.self, capacity: w * h * 4)
        var bytes = [UInt8](repeating: 255, count: w * h * 4)
        for y in 0..<h {
            let fila = (h - 1 - y) * w * 4   // la textura viene con la fila de abajo primero
            for x in 0..<(w * 4) where x % 4 != 3 {
                let v = Float(medios[fila + x])
                bytes[y * w * 4 + x] = UInt8(min(max(v, 0), 1) * 255 + 0.5)
            }
        }
        guard let datos = CGDataProvider(data: Data(bytes) as CFData),
              let cg = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                               space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                               provider: datos, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return UIImage(cgImage: cg)
    }

    /// Lo que ve un efecto en su miniatura: un degradado de colores con una rejilla, para que se note qué le hace.
    private func patronDePrueba(_ gpu: any MTLDevice) -> (any MTLTexture)? {
        if let prueba { return prueba }
        let (w, h) = Self.tamano
        var px = [UInt8](repeating: 255, count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w {
                let i = (y * w + x) * 4
                let rejilla = x % 32 == 0 || y % 32 == 0
                px[i] = rejilla ? 255 : UInt8(255 * x / w)
                px[i + 1] = rejilla ? 255 : UInt8(255 * y / h)
                px[i + 2] = rejilla ? 255 : UInt8(255 - 255 * x / w)
            }
        }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: false)
        d.usage = .shaderRead
        guard let t = gpu.makeTexture(descriptor: d) else { return nil }
        t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: &px, bytesPerRow: w * 4)
        prueba = t
        return t
    }

    // MARK: Archivos

    /// La que trae la carpeta del shader: thumbnail.jpg o .png, o una imagen con el nombre del .fs.
    private static func incluida(_ fs: URL) -> UIImage? {
        let carpeta = fs.deletingLastPathComponent()
        let base = fs.deletingPathExtension().lastPathComponent
        for n in ["thumbnail.jpg", "thumbnail.png", "\(base).jpg", "\(base).png"] {
            let url = carpeta.appending(path: n)
            if FileManager.default.fileExists(atPath: url.path(percentEncoded: false)), let img = UIImage(contentsOfFile: url.path(percentEncoded: false)) {
                return img
            }
        }
        return nil
    }

    private static let carpeta = URL.cachesDirectory.appending(path: "Miniaturas", directoryHint: .isDirectory)

    /// El nombre en Caches cambia si el archivo cambia (tamaño o fecha), así una miniatura vieja no estorba.
    private static func archivo(_ fs: URL) -> URL {
        let a = try? FileManager.default.attributesOfItem(atPath: fs.path(percentEncoded: false))
        let tam = (a?[.size] as? Int) ?? 0
        let fecha = Int((a?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)
        let nombre = "\(fs.deletingLastPathComponent().lastPathComponent)-\(fs.lastPathComponent)-\(tam)-\(fecha)"
            .replacingOccurrences(of: "/", with: "_")
        return carpeta.appending(path: nombre + ".png")
    }

    private static func guardada(_ fs: URL) -> UIImage? {
        UIImage(contentsOfFile: archivo(fs).path(percentEncoded: false))
    }

    private static func guardar(_ img: UIImage, de fs: URL) {
        try? FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        try? img.pngData()?.write(to: archivo(fs), options: .atomic)
    }
}

/// Elegir un shader viéndolo: los del proyecto, los ejemplos de Mapiko y los Materials de MadMapper, en
/// tarjetas con su miniatura. Con `efecto`, los que van encima de otro contenido, más "Sin efecto".
/// Va en la columna de la derecha, junto a la vista previa: se queda abierta para probar uno tras otro.
struct GaleriaDeShaders: View {
    let efecto: Bool
    let elegido: String?
    let alElegir: (Eleccion) -> Void
    let alCerrar: () -> Void
    @State private var porBorrar: ShaderIncluido?
    private let proyecto = Proyecto.compartido
    private let miniaturas = Miniaturas.compartido

    enum Eleccion {
        case delProyecto(String)
        case incluido(ShaderIncluido)
        case ninguno
    }

    private struct Tarjeta: Identifiable {
        let id: URL
        let nombre: String
        let eleccion: Eleccion
        let actual: Bool
        /// Si es de la biblioteca, se puede borrar.
        var deBiblioteca: ShaderIncluido?
    }

    private var secciones: [(titulo: String, tarjetas: [Tarjeta])] {
        let propios = proyecto.shaders.filter { $0.efecto == efecto }.map { s in
            Tarjeta(id: Proyecto.carpetaDeMedios.appending(path: s.ruta), nombre: s.nombre,
                    eleccion: .delProyecto(s.ruta), actual: s.ruta == elegido)
        }
        let incluidos = Proyecto.incluidos.filter { $0.efecto == efecto }
        func tarjetas(_ l: [ShaderIncluido]) -> [Tarjeta] {
            l.map { Tarjeta(id: $0.fs, nombre: $0.nombre, eleccion: .incluido($0), actual: false) }
        }
        let guardados = proyecto.biblioteca.filter { $0.efecto == efecto }.map {
            Tarjeta(id: $0.fs, nombre: $0.nombre, eleccion: .incluido($0), actual: false, deBiblioteca: $0)
        }
        return [("In This Project", propios),
                ("My Shaders", guardados),
                ("Mapiko Examples", tarjetas(incluidos.filter { $0.carpeta == nil })),
                ("MadMapper Materials", tarjetas(incluidos.filter { $0.carpeta != nil }))]
            .filter { !$0.tarjetas.isEmpty }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(efecto ? "Effects" : "Shaders").font(.headline)
                Spacer()
                Button("Done", action: alCerrar).fontWeight(.semibold)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            Divider()
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 16) {
                    if efecto, proyecto.efectoEnGaleria != nil {
                        Button {
                            alElegir(.ninguno)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                RoundedRectangle(cornerRadius: 10).fill(Marca.fila)
                                    .aspectRatio(16 / 9, contentMode: .fit)
                                    .overlay(Image(systemName: "nosign").font(.title).foregroundStyle(Marca.tenue))
                                Text("Remove This Effect").font(.subheadline.weight(.medium)).foregroundStyle(.white)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(secciones, id: \.titulo) { s in
                        Section {
                            ForEach(s.tarjetas) { t in tarjeta(t) }
                        } header: {
                            Text(s.titulo)
                                .font(.headline)
                                .foregroundStyle(Marca.tenue)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 8)
                        }
                    }
                }
                .padding(16)
                Text("Shaders you add from Files stay in My Shaders for every show until you delete them (touch and hold one). They're also in Files > On My iPad > Mapiko > Shaders.")
                    .font(.footnote)
                    .foregroundStyle(Marca.tenue)
                    .padding([.horizontal, .bottom], 16)
            }
        }
        .background(Marca.fondo)
        .confirmationDialog("Delete \(porBorrar?.nombre ?? "")?", isPresented: Binding(get: { porBorrar != nil }, set: { if !$0 { porBorrar = nil } }),
                            titleVisibility: .visible) {
            Button("Delete from My Shaders", role: .destructive) {
                if let s = porBorrar { proyecto.borrarDeBiblioteca(s) }
                porBorrar = nil
            }
        } message: {
            Text("Shows that already use it keep their own copy.")
        }
    }

    private func tarjeta(_ t: Tarjeta) -> some View {
        Button {
            alElegir(t.eleccion)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(Color.black)
                    if let img = miniaturas.imagenes[t.id] {
                        Image(uiImage: img).resizable().scaledToFill()
                    } else if miniaturas.fallidas.contains(t.id) {
                        Label("Doesn't Compile", systemImage: "exclamationmark.triangle")
                            .font(.caption).foregroundStyle(.orange)
                    } else {
                        ProgressView()
                    }
                }
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay(alignment: .topTrailing) { EtiquetaDePeso(ruta: t.id.lastPathComponent) }
                .clipShape(.rect(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(t.actual ? Marca.lima : Color.white.opacity(0.1),
                                                                    lineWidth: t.actual ? 3 : 1))
                Text(t.nombre)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            if let s = t.deBiblioteca {
                Button("Delete from My Shaders", systemImage: "trash", role: .destructive) { porBorrar = s }
            }
        }
        .onAppear { miniaturas.pedir(t.id) }
    }
}
