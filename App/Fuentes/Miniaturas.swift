// Las miniaturas de los shaders, para ver qué se elige antes de ponerlo: si la carpeta del shader trae una
// (thumbnail.jpg, como los Materials que exporta MadMapper) se usa esa; si no, MotorISF lo dibuja un par de
// segundos en chico. Se hacen de una en una, en segundo plano, y se guardan en Caches para la próxima vez.
import AVFoundation
import Metal
import MapikoCore
import Observation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

@Observable
final class Miniaturas {
    static let compartido = Miniaturas()
    static let tamano = (256, 144)

    private(set) var imagenes: [URL: UIImage] = [:]
    /// Las que no compilaron: la galería enseña que no se pudo.
    private(set) var fallidas: Set<URL> = []

    /// Los shaders por dibujar, de uno en uno; los videos e imágenes que se están leyendo van aparte.
    @ObservationIgnored private var pendientes: [URL] = []
    @ObservationIgnored private var leyendo: Set<URL> = []
    @ObservationIgnored private var trabajando = false
    @ObservationIgnored private var cola: (any MTLCommandQueue)?
    @ObservationIgnored private var prueba: (any MTLTexture)?

    private init() {}

    /// No está hecha ni se sabe que no se puede.
    func falta(_ fs: URL) -> Bool { imagenes[fs] == nil && !fallidas.contains(fs) }

    func pedir(_ fs: URL) {
        guard falta(fs), !pendientes.contains(fs), !leyendo.contains(fs) else { return }
        // Un video o una imagen: su cuadro, sin la GPU.
        if fs.pathExtension.lowercased() != "fs" {
            leyendo.insert(fs)
            Task {
                if let img = await Self.cuadro(de: fs) { imagenes[fs] = img } else { fallidas.insert(fs) }
                leyendo.remove(fs)
            }
            return
        }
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

    /// Un archivo que cambió o se borró: la próxima vez se vuelve a hacer su miniatura.
    func olvidar(_ url: URL) {
        imagenes[url] = nil
        fallidas.remove(url)
    }

    /// Un cuadro del video (al segundo, o a la mitad si dura menos) o la imagen en chico.
    private nonisolated static func cuadro(de url: URL) async -> UIImage? {
        let maximo = CGSize(width: 512, height: 288)
        // Una pintura de Live Paint: su primer instante, sin fondo negro de más.
        if url.pathExtension.lowercased() == "json" {
            guard let d = try? Data(contentsOf: url), let p = try? JSONDecoder().decode(Pintura.self, from: d) else { return nil }
            let (w, h) = PintorCG.tamano(aspecto: p.aspecto, ancho: maximo.width, alto: maximo.height)
            return PintorCG.cuadro(p, tiempo: 0, senales: [:], ancho: w, alto: h, base: nil, paraGPU: false).map { UIImage(cgImage: $0.imagen) }
        }
        if UTType(filenameExtension: url.pathExtension)?.conforms(to: .audiovisualContent) == true {
            let asset = AVURLAsset(url: url)
            let duracion = (try? await asset.load(.duration).seconds) ?? 0
            let g = AVAssetImageGenerator(asset: asset)
            g.appliesPreferredTrackTransform = true
            g.maximumSize = maximo
            guard let r = try? await g.image(at: CMTime(seconds: min(1, duracion / 2), preferredTimescale: 600)) else { return nil }
            return UIImage(cgImage: r.image)
        }
        guard let img = UIImage(contentsOfFile: url.path(percentEncoded: false)), img.size.width > 0, img.size.height > 0 else { return nil }
        let f = min(maximo.width / img.size.width, maximo.height / img.size.height, 1)
        return await img.byPreparingThumbnail(ofSize: CGSize(width: img.size.width * f, height: img.size.height * f))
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

/// Elegir viendo: los videos e imágenes del show, los shaders del proyecto, los ejemplos de Mapiko y los
/// Materials de MadMapper, en tarjetas con su miniatura, en pestañas (Shaders, Videos, Images, Paintings) y con
/// búsqueda; los favoritos de cada pestaña hasta arriba. Con `efecto`, solo los shaders que van encima de otro
/// contenido, más "Quitar este efecto".
/// Va en la columna de la derecha, junto a la vista previa: se queda abierta para probar uno tras otro.
struct GaleriaDeShaders: View {
    let efecto: Bool
    let elegido: String?
    let alElegir: (Eleccion) -> Void
    let alCerrar: () -> Void
    @State private var porBorrar: Tarjeta?
    /// Lo que encontró "Delete Duplicates", para confirmar antes de borrar; vacío si no hubo.
    @State private var duplicados: [Duplicado]?
    @State private var buscando = false
    /// La pestaña que se escogió; antes de escoger, la del contenido de la superficie.
    @State private var pestanaEscogida: Pestana?
    @State private var texto = ""
    @State private var porRenombrar: Tarjeta?
    @State private var nombreNuevo = ""
    @State private var errorAlRenombrar: String?
    @State private var desplazamiento = Desplazamiento()
    private let proyecto = Proyecto.compartido
    private let miniaturas = Miniaturas.compartido

    enum Eleccion {
        case delProyecto(String)
        case incluido(ShaderIncluido)
        case medio(Contenido)
        case ninguno
    }

    private enum Pestana: String, CaseIterable {
        case shaders = "Shaders", videos = "Videos", imagenes = "Images", pinturas = "Paintings"
    }

    private var pestana: Pestana {
        if efecto { return .shaders }
        if let p = pestanaEscogida { return p }
        switch proyecto.elegida?.contenido {
        case .video: return .videos
        case .imagen: return .imagenes
        case .pintura: return .pinturas
        default: return .shaders
        }
    }

    /// Qué se borra o se renombra en una tarjeta. Los que trae la app se quedan como están.
    private enum Borrable {
        case deBiblioteca(ShaderIncluido)
        case shaderDelShow(String)
        case medio(String)
        case pintura(String)
    }

    private struct Tarjeta: Identifiable {
        let id: URL
        let nombre: String
        let eleccion: Eleccion
        let actual: Bool
        /// Con qué se guarda entre los favoritos.
        let favorito: String
        var borrable: Borrable?
        var pestana = Pestana.shaders
    }

    private var secciones: [(titulo: String, tarjetas: [Tarjeta])] {
        let carpeta = Proyecto.carpetaDeMedios
        let actual = proyecto.elegida?.contenido
        let medios: [Tarjeta] = efecto ? [] : proyecto.medios.compactMap { m in
            let n: String
            let p: Pestana
            switch m {
            case .video(let x): (n, p) = (x, .videos)
            case .imagen(let x): (n, p) = (x, .imagenes)
            default: return nil
            }
            return Tarjeta(id: carpeta.appending(path: n), nombre: n, eleccion: .medio(m), actual: m == actual,
                           favorito: "medio:" + n, borrable: .medio(n), pestana: p)
        }
        let pinturas: [Tarjeta] = efecto ? [] : Pinturas.compartido.nombres.map { n in
            Tarjeta(id: Pinturas.compartido.url(n), nombre: n, eleccion: .medio(.pintura(n)), actual: actual == .pintura(n),
                    favorito: "pintura:" + n, borrable: .pintura(n), pestana: .pinturas)
        }
        let propios = proyecto.shaders.filter { $0.efecto == efecto }.map { s in
            Tarjeta(id: carpeta.appending(path: s.ruta), nombre: s.nombre, eleccion: .delProyecto(s.ruta),
                    actual: s.ruta == elegido, favorito: "shader:" + s.nombre, borrable: .shaderDelShow(s.ruta))
        }
        let incluidos = Proyecto.incluidos.filter { $0.efecto == efecto }
        func tarjetas(_ l: [ShaderIncluido]) -> [Tarjeta] {
            l.map { Tarjeta(id: $0.fs, nombre: $0.nombre, eleccion: .incluido($0), actual: false, favorito: "shader:" + $0.nombre) }
        }
        let guardados = proyecto.biblioteca.filter { $0.efecto == efecto }.map {
            Tarjeta(id: $0.fs, nombre: $0.nombre, eleccion: .incluido($0), actual: false, favorito: "shader:" + $0.nombre,
                    borrable: .deBiblioteca($0))
        }
        let todas: [(titulo: String, tarjetas: [Tarjeta])] = [("Paintings", pinturas),
                     ("Videos", medios.filter { $0.pestana == .videos }),
                     ("Images", medios.filter { $0.pestana == .imagenes }),
                     ("Shaders in This Show", propios),
                     ("My Shaders", guardados),
                     ("Mapiko Examples", tarjetas(incluidos.filter { $0.carpeta == nil })),
                     ("MadMapper Materials", tarjetas(incluidos.filter { $0.carpeta != nil }))]
        let busqueda = texto.trimmingCharacters(in: .whitespaces)
        let resto = todas.map { s in
            (titulo: s.titulo, tarjetas: s.tarjetas.filter { t in
                t.pestana == pestana
                    && (busqueda.isEmpty || t.nombre.range(of: busqueda, options: [.caseInsensitive, .diacriticInsensitive]) != nil)
            })
        }
        // El mismo shader puede estar en el show, en My Shaders y entre los ejemplos: sale una vez.
        var vistos = Set<String>()
        let favoritas = resto.flatMap { $0.tarjetas }.filter { proyecto.favoritos.contains($0.favorito) && vistos.insert($0.favorito).inserted }
        return ([(titulo: "Favorites", tarjetas: favoritas)] + resto).filter { !$0.tarjetas.isEmpty }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(efecto ? "Effects" : "Content").font(.headline)
                Spacer()
                Button {
                    buscando = true
                    Task {
                        duplicados = await proyecto.buscarDuplicados()
                        buscando = false
                    }
                } label: {
                    if buscando { ProgressView() } else { Label("Delete Duplicates", systemImage: "square.on.square") }
                }
                .font(.subheadline)
                .disabled(buscando)
                .padding(.trailing, 12)
                Button("Done", action: alCerrar).fontWeight(.semibold)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            VStack(spacing: 10) {
                if !efecto {
                    Picker("Show", selection: Binding(get: { pestana }, set: { pestanaEscogida = $0 })) {
                        ForEach(Pestana.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Marca.tenue)
                    TextField("Search \(pestana.rawValue)", text: $texto)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                    if !texto.isEmpty {
                        Button { texto = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Marca.tenue)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear Search")
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 36)
                .background(Marca.fila, in: .rect(cornerRadius: 10))
                SaltosDeSeccion(titulos: secciones.map(\.titulo), desplazamiento: desplazamiento)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
            Divider()
            ScrollView {
                if secciones.isEmpty {
                    if texto.trimmingCharacters(in: .whitespaces).isEmpty {
                        ContentUnavailableView("No \(pestana.rawValue) Yet", systemImage: "photo.on.rectangle",
                                               description: Text(pestana == .pinturas
                                                                 ? "Choose Paint on a surface to make one."
                                                                 : "Add them from Photos or Files."))
                            .padding(.top, 40)
                    } else {
                        ContentUnavailableView.search(text: texto).padding(.top, 40)
                    }
                }
                // Una cuadrícula por sección, cada una con su id: los botones de arriba saltan a donde empieza.
                LazyVStack(alignment: .leading, spacing: 20) {
                    if efecto, proyecto.efectoEnGaleria != nil {
                        LazyVGrid(columns: columnas, spacing: 16) { quitarEfecto }
                    }
                    ForEach(secciones, id: \.titulo) { s in
                        VStack(alignment: .leading, spacing: 12) {
                            Text(s.titulo)
                                .font(.headline)
                                .foregroundStyle(s.titulo == "Favorites" ? Color.yellow : Marca.tenue)
                            LazyVGrid(columns: columnas, spacing: 16) {
                                ForEach(s.tarjetas) { t in tarjeta(t) }
                            }
                        }
                        .id(s.titulo)
                    }
                }
                .scrollTargetLayout()
                .padding(16)
                // Espacio para la barra de desplazamiento: tocarla no elige una tarjeta.
                .padding(.trailing, 14)
                Text("Tap the star to add one to Favorites, at the top. Touch and hold to rename or delete your own videos, images, paintings and shaders (the ones that come with Mapiko stay). Shaders you add from Files stay in My Shaders for every show; they're also in Files > On My iPad > Mapiko > Shaders.")
                    .font(.footnote)
                    .foregroundStyle(Marca.tenue)
                    .padding([.horizontal, .bottom], 16)
            }
            .scrollPosition(Binding(get: { desplazamiento.posicion }, set: { desplazamiento.posicion = $0 }))
            .onScrollGeometryChange(for: ScrollGeometry.self) { $0 } action: { _, g in desplazamiento.geometria = g }
            .scrollIndicators(.hidden)
            .overlay(alignment: .trailing) { BarraDeDesplazamiento(desplazamiento: desplazamiento) }
            // Otra pestaña u otra búsqueda empieza desde arriba.
            .onChange(of: pestana) { desplazamiento.posicion.scrollTo(edge: .top) }
            .onChange(of: texto) { desplazamiento.posicion.scrollTo(edge: .top) }
        }
        .background(Marca.fondo)
        .alert("Rename \(porRenombrar?.nombre ?? "")", isPresented: Binding(get: { porRenombrar != nil }, set: { if !$0 { porRenombrar = nil } })) {
            TextField("Name", text: $nombreNuevo)
            Button("Rename") { renombrar() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Surfaces, scenes and cues that use it keep using it with the new name.")
        }
        .alert("Couldn't Rename", isPresented: Binding(get: { errorAlRenombrar != nil }, set: { if !$0 { errorAlRenombrar = nil } })) {
            Button("OK") {}
        } message: {
            Text(errorAlRenombrar ?? "")
        }
        .alert(duplicados?.isEmpty == true ? "No Duplicates" : "Delete \(duplicados?.count ?? 0) Duplicates?",
               isPresented: Binding(get: { duplicados != nil }, set: { if !$0 { duplicados = nil } })) {
            if let d = duplicados, !d.isEmpty {
                Button("Delete", role: .destructive) { proyecto.borrarDuplicados(d) }
                Button("Cancel", role: .cancel) {}
            } else {
                Button("OK") {}
            }
        } message: {
            if let d = duplicados, !d.isEmpty {
                let lineas = d.prefix(12).map { "\($0.nombre) (\($0.donde))" }
                Text((lineas + (d.count > 12 ? ["and \(d.count - 12) more"] : [])).joined(separator: "\n")
                     + "\n\nOne copy of each stays: the one the show uses, or the newest. Nothing the show uses is deleted.")
            } else {
                Text("Every shader, video and image is here only once.")
            }
        }
        .confirmationDialog("Delete \(porBorrar?.nombre ?? "")?", isPresented: Binding(get: { porBorrar != nil }, set: { if !$0 { porBorrar = nil } }),
                            titleVisibility: .visible, presenting: porBorrar?.borrable) { b in
            Button(textoDeBorrar(b), role: .destructive) {
                switch b {
                case .deBiblioteca(let s): proyecto.borrarDeBiblioteca(s)
                case .shaderDelShow(let r): proyecto.borrarShaderDelProyecto(r)
                case .medio(let n): proyecto.borrarMedio(n)
                case .pintura(let n): Pinturas.compartido.borrar(n)
                }
                porBorrar = nil
            }
        } message: { b in
            switch b {
            case .deBiblioteca: Text("Shows that already use it keep their own copy.")
            case .shaderDelShow: Text("Surfaces in this show that use it go dark. If it's in My Shaders, it stays there.")
            case .medio: Text("Surfaces in this show that use it go dark. The original in Photos or Files isn't touched.")
            case .pintura: Text("Surfaces in this show that use it go dark.")
            }
        }
    }

    private func renombrar() {
        guard let t = porRenombrar, let b = t.borrable else { return }
        let error: String? = switch b {
        case .deBiblioteca(let s): proyecto.renombrarEnBiblioteca(s, a: nombreNuevo)
        case .shaderDelShow(let r): proyecto.renombrarShaderDelProyecto(r, a: nombreNuevo)
        case .medio(let n): proyecto.renombrarMedio(n, a: nombreNuevo)
        case .pintura(let n): Pinturas.compartido.renombrar(n, a: nombreNuevo)
        }
        porRenombrar = nil
        // Después de que se cierre la primera alerta, o la segunda no sale.
        if let error { Task { try? await Task.sleep(for: .milliseconds(400)); errorAlRenombrar = error } }
    }

    private var columnas: [GridItem] { [GridItem(.adaptive(minimum: 140), spacing: 12)] }

    private var quitarEfecto: some View {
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

    private func textoDeBorrar(_ b: Borrable) -> String {
        switch b {
        case .deBiblioteca: "Delete from My Shaders"
        case .shaderDelShow, .medio, .pintura: "Delete from This Show"
        }
    }

    private func tarjeta(_ t: Tarjeta) -> some View {
        let favorito = proyecto.favoritos.contains(t.favorito)
        return Button {
            alElegir(t.eleccion)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                // El tamaño lo pone el rectángulo de 16:9; la miniatura va encima, para que una muy alargada (una
                // pintura de una superficie larga) no estire la tarjeta y tape a las de al lado.
                RoundedRectangle(cornerRadius: 10).fill(Color.black)
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay {
                    if let img = miniaturas.imagenes[t.id] {
                        Image(uiImage: img).resizable().scaledToFill()
                    } else if miniaturas.fallidas.contains(t.id) {
                        Label(t.id.pathExtension.lowercased() == "fs" ? "Doesn't Compile" : "No Preview", systemImage: "exclamationmark.triangle")
                            .font(.caption).foregroundStyle(.orange)
                    } else {
                        ProgressView()
                    }
                }
                .overlay(alignment: .topTrailing) { EtiquetaDePeso(ruta: t.id.lastPathComponent) }
                .overlay(alignment: .bottomTrailing) {
                    if case .medio(.video) = t.eleccion {
                        Image(systemName: "film").font(.caption).foregroundStyle(.white).padding(6)
                            .shadow(radius: 2)
                    }
                }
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
        // La estrella va encima del botón (no adentro), para que tocarla no elija la tarjeta.
        .overlay(alignment: .topLeading) {
            Button {
                proyecto.alternarFavorito(t.favorito)
            } label: {
                Image(systemName: favorito ? "star.fill" : "star")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(favorito ? Color.yellow : Color.white.opacity(0.8))
                    .shadow(color: .black, radius: 2)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(favorito ? "Remove from Favorites" : "Add to Favorites")
        }
        .contextMenu {
            Button(favorito ? "Remove from Favorites" : "Add to Favorites", systemImage: favorito ? "star.slash" : "star") {
                proyecto.alternarFavorito(t.favorito)
            }
            if let b = t.borrable {
                Button("Rename", systemImage: "pencil") {
                    // Un video o una imagen se queda con su extensión: se escribe solo el nombre.
                    if case .medio = b { nombreNuevo = (t.nombre as NSString).deletingPathExtension } else { nombreNuevo = t.nombre }
                    porRenombrar = t
                }
                Button(textoDeBorrar(b), systemImage: "trash", role: .destructive) { porBorrar = t }
            }
        }
        // También al reemplazar o renombrar el archivo con la galería abierta.
        .task(id: miniaturas.falta(t.id)) { miniaturas.pedir(t.id) }
    }
}

/// Dónde va una lista larga y qué tan larga es. En una clase aparte: al desplazarse solo se vuelve a dibujar la
/// barra, no la galería entera.
@Observable
final class Desplazamiento {
    var posicion = ScrollPosition(edge: .top)
    var geometria: ScrollGeometry?
}

/// Una barra a la derecha que se toca y se arrastra para ir rápido a cualquier parte de una lista larga: la
/// manija sigue al dedo y tocar la barra salta ahí. Solo sale si la lista no cabe.
struct BarraDeDesplazamiento: View {
    let desplazamiento: Desplazamiento
    @State private var arrastrando = false

    var body: some View {
        GeometryReader { caja in
            if let g = desplazamiento.geometria, g.contentSize.height > g.containerSize.height + 1 {
                let alto = caja.size.height
                let arriba = -g.contentInsets.top
                let abajo = g.contentSize.height - g.containerSize.height + g.contentInsets.bottom
                let manija = max(alto * g.containerSize.height / g.contentSize.height, 44)
                let recorrido = max(alto - manija, 1)
                let fraccion = min(max((g.contentOffset.y - arriba) / max(abajo - arriba, 1), 0), 1)
                ZStack(alignment: .top) {
                    Capsule()
                        .fill(Color.white.opacity(arrastrando ? 0.12 : 0.05))
                        .frame(width: arrastrando ? 10 : 6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Capsule()
                        .fill(arrastrando ? Marca.lima : Color.white.opacity(0.45))
                        .frame(width: arrastrando ? 10 : 6, height: manija)
                        .offset(y: fraccion * recorrido)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .frame(width: 28)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { v in
                            arrastrando = true
                            // El dedo queda a la mitad de la manija.
                            let f = min(max((v.location.y - manija / 2) / recorrido, 0), 1)
                            desplazamiento.posicion.scrollTo(y: arriba + f * (abajo - arriba))
                        }
                        .onEnded { _ in arrastrando = false }
                )
                .frame(maxWidth: .infinity, alignment: .trailing)
                .animation(.easeOut(duration: 0.15), value: arrastrando)
                .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 6)
        .padding(.trailing, 2)
    }
}

/// Los nombres de las secciones de la galería en una fila: tocar uno lleva a donde empieza esa sección. El de la
/// sección que se está viendo va marcado. Con una sola sección no sale.
struct SaltosDeSeccion: View {
    let titulos: [String]
    let desplazamiento: Desplazamiento

    var body: some View {
        if titulos.count > 1 {
            let actual = desplazamiento.posicion.viewID(type: String.self)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(titulos, id: \.self) { t in
                        Button {
                            withAnimation(.easeOut(duration: 0.25)) { desplazamiento.posicion.scrollTo(id: t, anchor: .top) }
                        } label: {
                            Text(t)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(t == actual ? Marca.fondo : (t == "Favorites" ? Color.yellow : Color.white))
                                .padding(.horizontal, 12)
                                .frame(minHeight: 32)
                                .background(t == actual ? Marca.lima : Marca.fila, in: .capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }
}
