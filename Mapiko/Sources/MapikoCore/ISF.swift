// Shaders ISF (Interactive Shader Format, isf.video) y Materials y Surface FX de MadMapper: el encabezado
// JSON, sus entradas y pases, y la traducción del GLSL de escritorio a GLSL 4.50 que compila glslang
// (MapikoShaders lo lleva a Metal). Es el port de prototipo/isf.js, sin las reparaciones para WebGL: el GLSL
// de escritorio ya acepta enteros donde van decimales.
// Formato de MadMapper: MaterialsDoc.md y MadMapperSurfaceFxDoc.md en github.com/madmappersoftware/MadMapper-Materials.
import Foundation

/// Qué clase de archivo es. Los Materials y los FX de MadMapper no tienen `main`.
public enum ClaseDeShader: String, Sendable {
    case isf, material, fx
}

public enum TipoDeEntrada: String, Sendable, CaseIterable {
    case float, bool, long, int, event, color, point2d, floatrange, image, audio, audiofft, curve

    /// Las que llegan al shader como textura. La curva también, pero su valor son sus puntos.
    public var esImagen: Bool { [.image, .audio, .audiofft].contains(self) }

    fileprivate var glsl: String {
        switch self {
        case .float: "float"
        case .bool, .event: "bool"
        case .long, .int: "int"
        case .color: "vec4"
        case .point2d, .floatrange: "vec2"
        case .image, .audio, .audiofft, .curve: "sampler2D"
        }
    }
}

/// Una entrada del encabezado. Todos los valores van como listas de números: un float es [x], un bool [0 o 1],
/// un color [r, g, b, a], un punto [x, y] y una curva [x0, y0, x1, y1, ...].
public struct EntradaISF: Sendable, Equatable {
    public var nombre: String
    public var tipo: TipoDeEntrada
    public var etiqueta: String?
    public var defecto: [Double]?
    public var minimo: [Double]?
    public var maximo: [Double]?
    /// Los "long": los valores posibles y su texto.
    public var valores: [Int]?
    public var etiquetas: [String]?
    public var oculta = false
    /// generate_as_define de MadMapper: el valor elegido se vuelve un #define y cambiarlo recompila.
    public var comoDefine = false
    /// Audio: cuántas muestras (la onda) o bandas (el espectro) pide; SIZE en MadMapper, MAX en ISF.
    public var muestras: Int?
    /// El espectro de MadMapper: segundos para subir (ATTACK), para que baje el pico (DECAY) y para bajar (RELEASE).
    public var ataque = 0.0
    public var caida = 0.0
    public var liberacion = 0.0
}

public struct PaseISF: Sendable, Equatable {
    /// Dónde se dibuja; `nil` es la salida.
    public var objetivo: String?
    /// Expresiones como "$WIDTH/2.0"; `nil` es el tamaño de la salida.
    public var ancho: String?
    public var alto: String?
    public var flotante = false
}

public struct ImportadoISF: Sendable, Equatable {
    public var nombre: String
    public var ruta: String
}

/// Un parámetro de un generador de MadMapper: un número, o un texto que puede ser el nombre de una entrada.
public enum ParametroDeGenerador: Sendable, Equatable {
    case numero(Double)
    case texto(String)
}

public struct GeneradorISF: Sendable, Equatable {
    public var nombre: String
    public var tipo: String
    public var parametros: [String: ParametroDeGenerador]
}

public struct ShaderISF: Sendable {
    public var clase: ClaseDeShader
    public var descripcion: String?
    public var categorias: [String]
    public var entradas: [EntradaISF]
    public var pases: [PaseISF]
    public var importados: [ImportadoISF]
    public var generadores: [GeneradorISF]
    /// MadMapper: lee `mm_LastFrame`, el cuadro anterior.
    public var usaUltimoCuadro: Bool
    /// MadMapper: CLAMP_MATERIAL_OUTPUT. Sin límite, la salida es de punto flotante.
    public var limitar: Bool
    /// El GLSL, sin el encabezado.
    public var glsl: String
    /// La línea del archivo donde empieza `glsl`, para que los errores digan la línea original.
    public var lineaGLSL: Int
}

public struct ErrorISF: Error, Sendable, CustomStringConvertible {
    public var mensaje: String
    public init(_ mensaje: String) { self.mensaje = mensaje }
    public var description: String { mensaje }
}

/// La entrada "image" que recibe el medio de la superficie en un Surface FX.
public let entradaDelFX = "fx_medio_mapiko"

extension ShaderISF {
    /// La entrada por donde llega lo que hay abajo, si el shader es un efecto: un Surface FX de MadMapper o
    /// un filtro ISF (los que tienen la imagen "inputImage").
    public var entradaDeEfecto: String? {
        if clase == .fx { return entradaDelFX }
        return entradas.contains { $0.nombre == "inputImage" && $0.tipo == .image } ? "inputImage" : nil
    }

    /// Lee la cámara: tiene una entrada "image" llamada `camera` o `cameraMask`.
    public var usaCamara: Bool {
        entradas.contains { $0.tipo == .image && EntradaDeCamara($0.nombre) != nil }
    }
}

/// Las entradas "image" que llena la cámara (la Brio, o la del iPad): `camera` es lo que ve y `cameraMask`, la
/// silueta de las personas (blanco donde hay alguien). Sin cámara llegan en negro.
public enum EntradaDeCamara: Sendable, Equatable {
    case imagen, silueta

    public init?(_ nombre: String) {
        switch nombre.lowercased() {
        case "camera": self = .imagen
        case "cameramask": self = .silueta
        default: return nil
        }
    }
}

// MARK: Análisis del encabezado

public func analizarISF(_ fuente: String) throws -> ShaderISF {
    let fuente = soloLF(fuente)
    // El encabezado es el primer comentario /* ... */ que empieza con "{"; algunos archivos traen otros antes.
    guard let m = primera(#"/\*(\s*\{[\s\S]*?)\*/"#, en: fuente) else {
        throw ErrorISF("It doesn't have the ISF JSON header ( /* { ... } */ at the top)")
    }
    let ns = fuente as NSString
    let objeto: Any
    do {
        objeto = try jsonTolerante(ns.substring(with: m.range(at: 1)))
    } catch {
        throw ErrorISF("The JSON header isn't valid: \(error)")
    }
    guard let crudo = objeto as? [String: Any] else { throw ErrorISF("The header isn't a JSON object") }
    let meta = mayus(crudo)
    let fin = m.range.location + m.range.length
    let glsl = ns.substring(from: fin)
    let lineaGLSL = ns.substring(to: fin).components(separatedBy: "\n").count

    let sinComentarios = reemplazar(#"/\*[\s\S]*?\*/|//[^\n]*"#, en: glsl, por: "")
    let tieneMain = primera(#"\bvoid\s+main\s*\("#, en: sinComentarios) != nil
    if texto(meta["RESOURCE_TYPE"])?.lowercased().contains("laser") == true
        || primera(#"\blaserMaterialFunc\s*\("#, en: sinComentarios) != nil {
        throw ErrorISF("It's a MadMapper laser Material: it draws strokes for a laser, not pixels. Mapiko doesn't have laser output yet.")
    }
    let clase: ClaseDeShader = if !tieneMain, primera(#"\bmaterialColorForPixel\s*\("#, en: sinComentarios) != nil {
        .material
    } else if !tieneMain, primera(#"\bfxColorForPixel\s*\("#, en: sinComentarios) != nil {
        .fx
    } else {
        .isf
    }

    var entradas = try ((meta["INPUTS"] as? [Any]) ?? []).map { o -> EntradaISF in
        guard let d = o as? [String: Any] else { throw ErrorISF("An input isn't an object") }
        return try normalizarEntrada(mayus(d))
    }
    if clase == .fx {
        entradas.insert(EntradaISF(nombre: entradaDelFX, tipo: .image, etiqueta: "Input media"), at: 0)
    }

    // Los Materials y FX de MadMapper no tienen varios pases; los ISF sí.
    var pases: [PaseISF] = []
    if clase == .isf, let lista = meta["PASSES"] as? [Any] {
        pases = lista.compactMap { $0 as? [String: Any] }.map(mayus).map { p in
            PaseISF(objetivo: texto(p["TARGET"]).flatMap { $0.isEmpty ? nil : $0 }, ancho: texto(p["WIDTH"]),
                    alto: texto(p["HEIGHT"]), flotante: comoBool(p["FLOAT"]))
        }
    }
    if pases.isEmpty { pases = [PaseISF()] }

    // IMPORTED viene como objeto { nombre: { PATH } } (ISF 2) o como lista [{ NAME, PATH }] (ISF 1 y MadMapper).
    var importados: [ImportadoISF] = []
    var crudos: [[String: Any]] = []
    if let lista = meta["IMPORTED"] as? [Any] {
        crudos = lista.compactMap { $0 as? [String: Any] }.map(mayus)
    } else if let obj = meta["IMPORTED"] as? [String: Any] {
        crudos = obj.keys.sorted().compactMap { k in (obj[k] as? [String: Any]).map { mayus($0).merging(["NAME": k]) { a, _ in a } } }
    }
    for i in crudos {
        let t = (texto(i["TYPE"]) ?? "2d").lowercased()
        guard t == "2d" else {
            throw ErrorISF("The imported image \(texto(i["NAME"]) ?? "?") is a \(t) texture: Mapiko doesn't load cube or 3D textures yet.")
        }
        guard let n = texto(i["NAME"]), let r = texto(i["PATH"]) else { continue }
        importados.append(ImportadoISF(nombre: n, ruta: r))
    }

    let generadores = try ((meta["GENERATORS"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }.map(mayus).map { d in
        guard let n = texto(d["NAME"]), esNombre(n) else { throw ErrorISF("A generator doesn't have a valid NAME") }
        var params: [String: ParametroDeGenerador] = [:]
        for (k, v) in (d["PARAMS"] ?? d["FILTERS"]) as? [String: Any] ?? [:] {
            if let x = numero(v) { params[k.lowercased()] = .numero(x) } else if let s = texto(v) { params[k.lowercased()] = .texto(s) }
        }
        return GeneradorISF(nombre: n, tipo: (texto(d["TYPE"]) ?? "").lowercased(), parametros: params)
    }

    let ras = (meta["RASTERISATION_SETTINGS"] as? [String: Any]).map(mayus) ?? [:]
    let ren = (meta["RENDER_SETTINGS"] as? [String: Any]).map(mayus) ?? [:]
    return ShaderISF(
        clase: clase,
        descripcion: texto(meta["DESCRIPTION"]),
        categorias: (meta["CATEGORIES"] as? [Any])?.compactMap(texto) ?? [],
        entradas: entradas,
        pases: pases,
        importados: importados,
        generadores: generadores,
        usaUltimoCuadro: comoBool(ras["REQUIRES_LAST_FRAME"]) || primera(#"\bmm_LastFrame\b"#, en: glsl) != nil,
        limitar: ren["CLAMP_MATERIAL_OUTPUT"].map { comoBool($0) } ?? true,
        glsl: glsl,
        lineaGLSL: lineaGLSL
    )
}

private func normalizarEntrada(_ e: [String: Any]) throws -> EntradaISF {
    guard let nombre = texto(e["NAME"]), esNombre(nombre) else { throw ErrorISF("An input doesn't have a valid NAME") }
    let crudo = (texto(e["TYPE"]) ?? "").lowercased()
    guard var tipo = TipoDeEntrada(rawValue: crudo) else {
        throw ErrorISF("Unknown input type: \(texto(e["TYPE"]) ?? "") (\(nombre))")
    }
    let banderas = Set((texto(e["FLAGS"]) ?? "").lowercased().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
    var r = EntradaISF(nombre: nombre, tipo: tipo)
    r.etiqueta = texto(e["LABEL"]).map { $0.replacingOccurrences(of: "/", with: " › ") }
    r.oculta = banderas.contains("hidden")
    r.comoDefine = banderas.contains("generate_as_define")
    r.minimo = lista(e["MIN"])
    r.maximo = lista(e["MAX"])
    r.defecto = lista(e["DEFAULT"])
    switch tipo {
    case .bool:
        if let d = e["DEFAULT"] { r.defecto = [comoBool(d) ? 1 : 0] }
        // Botón momentáneo: verdadero un solo cuadro.
        if banderas.contains("trigger") { tipo = .event }
    case .long:
        // MadMapper escribe los "long" con VALUES de texto (las etiquetas) y el shader recibe el índice.
        let valores = (e["VALUES"] as? [Any]) ?? []
        if valores.contains(where: { numero($0) == nil }) {
            let etiquetas = valores.compactMap(texto)
            r.etiquetas = etiquetas
            r.valores = Array(etiquetas.indices)
            if let d = texto(e["DEFAULT"]), numero(e["DEFAULT"] as Any) == nil {
                r.defecto = [Double(etiquetas.firstIndex { $0.lowercased() == d.lowercased() } ?? 0)]
            }
        } else {
            r.valores = valores.compactMap(numero).map { Int($0.rounded()) }
            r.etiquetas = (e["LABELS"] as? [Any])?.compactMap(texto)
        }
        r.defecto = r.defecto.map { [$0[0].rounded()] }
    case .int:
        r.defecto = r.defecto.map { [$0[0].rounded()] }
    case .point2d:
        r.defecto = r.defecto.map { $0.count == 1 ? [$0[0], $0[0]] : $0 }
        r.minimo = r.minimo.map { $0.count == 1 ? [$0[0], $0[0]] : $0 }
        r.maximo = r.maximo.map { $0.count == 1 ? [$0[0], $0[0]] : $0 }
    case .floatrange:
        if r.defecto == nil || r.defecto!.count < 2 { r.defecto = [r.minimo?.first ?? 0, r.maximo?.first ?? 1] }
    case .color:
        r.defecto = r.defecto.map { d in (0..<4).map { $0 < d.count ? d[$0] : 1 } }
    case .audio, .audiofft:
        r.muestras = (e["SIZE"].flatMap(numero) ?? r.maximo?.first).map { min(max(Int($0.rounded()), 1), 4096) }
        r.ataque = max(e["ATTACK"].flatMap(numero) ?? 0, 0)
        r.caida = max(e["DECAY"].flatMap(numero) ?? 0, 0)
        r.liberacion = max(e["RELEASE"].flatMap(numero) ?? 0, 0)
    default:
        break
    }
    r.tipo = tipo
    return r
}

/// El valor de cada entrada cuando nadie lo ha tocado. Las imágenes no llevan valor.
public func valoresPorDefecto(_ entradas: [EntradaISF]) -> [String: [Double]] {
    var v: [String: [Double]] = [:]
    for e in entradas where !e.tipo.esImagen {
        if e.tipo == .event {
            v[e.nombre] = [0]
        } else if let d = e.defecto {
            v[e.nombre] = d
        } else {
            v[e.nombre] = switch e.tipo {
            case .long: [Double(e.valores?.first ?? 0)]
            case .int: [e.minimo?.first ?? 0]
            case .color: [1, 1, 1, 1]
            case .point2d: [0, 0]
            case .floatrange: [0, 1]
            case .curve: [0, 0, 1, 1]
            default: [0]
            }
        }
    }
    return v
}

/// generate_as_define: el valor elegido se vuelve "#define NOMBRE_IS_Valor".
public func definesDe(_ isf: ShaderISF, valores: [String: [Double]]) -> String {
    var lineas: [String] = []
    for e in isf.entradas where e.comoDefine {
        let v = valores[e.nombre]?.first ?? e.defecto?.first ?? 0
        let t: String
        if e.tipo == .bool || e.tipo == .event {
            t = v != 0 ? "true" : "false"
        } else if let etiquetas = e.etiquetas, let valores = e.valores {
            t = valores.firstIndex(of: Int(v.rounded())).map { etiquetas[$0] } ?? etiquetas.first ?? "0"
        } else {
            t = v == v.rounded() ? String(Int(v)) : String(v)
        }
        let limpio = String(t.unicodeScalars.map { $0.properties.isAlphabetic && $0.isASCII || ("0"..."9").contains($0) || $0 == "_" ? Character($0) : "_" })
        lineas.append("#define \(e.nombre)_IS_\(limpio)")
    }
    return lineas.joined(separator: "\n")
}

// MARK: Traducción a GLSL 4.50

/// Lo que se le da a glslang, con los nombres de los archivos que cada `#line` numera.
public struct GLSLDeISF: Sendable {
    public var vertice: String
    public var fragmento: String
    public var archivosVertice: [String]
    public var archivosFragmento: [String]
}

/// `vs`: el .vs del shader, si trae. `incluidos`: los archivos de los `#include`, por nombre (sin importar
/// mayúsculas ni carpetas). `defines`: lo que da `definesDe`.
public func traducirISF(_ isf: ShaderISF, vs: String? = nil, incluidos: [String: String] = [:], defines: String = "") throws -> GLSLDeISF {
    let decl = declaraciones(isf)
    func cabecera(_ etapa: Etapa) -> String {
        var l: [String] = []
        if etapa == .vertice {
            l += ["out vec2 isf_FragNormCoord;", "vec2 isf_Position;"]
        } else {
            l += ["in vec2 isf_FragNormCoord;", "out vec4 isf_FragColor;"]
        }
        l += [decl, defines,
              // Las imágenes de afuera (medios) llegan con la fila de arriba primero; ISF espera la de abajo.
              "vec2 isf_voltear(vec2 c, bool f) { return f ? vec2(c.x, 1.0 - c.y) : c; }",
              // Leer el audio con una sola coordenada: MadMapper lo acepta.
              "vec2 isf_voltear(float c, bool f) { return vec2(c, 0.5); }",
              "ivec2 isf_voltear(ivec2 c, vec2 t, bool f) { return f ? ivec2(c.x, int(t.y) - 1 - c.y) : c; }"]
        if etapa == .vertice {
            // Un cuadro que cubre todo, sin búfer de vértices: cuatro vértices en tira de triángulos.
            l += ["void isf_vertShaderInit() {",
                  "  isf_Position = vec2(float(gl_VertexIndex & 1) * 2.0 - 1.0, float(gl_VertexIndex >> 1) * 2.0 - 1.0);",
                  "  gl_Position = vec4(isf_Position, 0.0, 1.0);",
                  "  isf_FragNormCoord = isf_Position * 0.5 + 0.5;",
                  "}"]
        }
        return l.joined(separator: "\n") + "\n"
    }
    func armar(_ etapa: Etapa, _ fuente: String, inicio: Int, nombre: String) throws -> (String, [String]) {
        let (src, archivos) = try expandirIncludes(fuente, incluidos: incluidos, archivos: [nombre], lineaInicial: inicio)
        let cuerpo = traducirMacros(modernizar(src, etapa))
        let fin = envoltura(isf, etapa, fuente)
        let cola = fin.isEmpty ? "\n" : "\n#line 1 \(archivos.count)\n\(fin)\n"
        return ("\(cabecera(etapa))#line \(inicio) 0\n\(cuerpo)\(cola)", archivos + ["the code Mapiko adds"])
    }
    let vertFuente = vs.map(soloLF) ?? (isf.clase == .isf ? "void main() { isf_vertShaderInit(); }" : "")
    let (f, af) = try armar(.fragmento, isf.glsl, inicio: isf.lineaGLSL, nombre: "the .fs")
    let (v, av) = try armar(.vertice, vertFuente, inicio: 1, nombre: vs == nil ? "the default vertex shader" : "the .vs")
    return GLSLDeISF(vertice: v, fragmento: f, archivosVertice: av, archivosFragmento: af)
}

private enum Etapa {
    case vertice, fragmento
}

private func declaraciones(_ isf: ShaderISF) -> String {
    var lineas = ["uniform int PASSINDEX;", "uniform vec2 RENDERSIZE;", "uniform float TIME;", "uniform float TIMEDELTA;",
                  "uniform vec4 DATE;", "uniform int FRAMEINDEX;", "uniform float CLOCK_TIME;"]
    func imagen(_ n: String) {
        lineas += ["uniform sampler2D \(n);", "uniform vec2 _\(n)_imgSize;", "uniform vec4 _\(n)_imgRect;", "uniform bool _\(n)_flip;"]
    }
    for e in isf.entradas {
        if e.tipo.esImagen || e.tipo == .curve { imagen(e.nombre) } else { lineas.append("uniform \(e.tipo.glsl) \(e.nombre);") }
        // MadMapper llama nombre_size al tamaño de una entrada de audio.
        if e.tipo == .audio || e.tipo == .audiofft { lineas.append("#define \(e.nombre)_size _\(e.nombre)_imgSize") }
    }
    for i in isf.importados { imagen(i.nombre) }
    for p in isf.pases {
        if let t = p.objetivo, !isf.entradas.contains(where: { $0.nombre == t }) { imagen(t) }
    }
    for g in isf.generadores { lineas.append("uniform float \(g.nombre);") }
    if isf.clase != .isf {
        imagen("mm_LastFrame")
        lineas.append("#define SURFACE_IS_quad")
    }
    var vistas = Set<String>()
    return lineas.filter { vistas.insert($0).inserted }.joined(separator: "\n")
}

/// main() para lo que no es un ISF normal: MadMapper no les pide main a sus Materials ni a sus FX.
private func envoltura(_ isf: ShaderISF, _ etapa: Etapa, _ src: String) -> String {
    if etapa == .vertice {
        if isf.clase == .isf { return "" }
        guard isf.clase == .material, let m = primera(#"\bmaterialVsFunc\s*\(([^)]*)\)"#, en: src) else {
            return "void main() { isf_vertShaderInit(); }"
        }
        let params = (src as NSString).substring(with: m.range(at: 1)).split(separator: ",")
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count
        let args = params > 1 ? "isf_FragNormCoord, isf_FragNormCoord" : "isf_FragNormCoord"
        return "void main() { isf_vertShaderInit(); materialVsFunc(\(args)); }"
    }
    switch isf.clase {
    case .material:
        return "void main() { vec4 c = materialColorForPixel(isf_FragNormCoord); isf_FragColor = \(isf.limitar ? "clamp(c, 0.0, 1.0)" : "c"); }"
    case .fx:
        return "void main() { isf_FragColor = fxColorForPixel(isf_FragNormCoord); }"
    case .isf:
        return ""
    }
}

/// GLSL de escritorio (1.20 de ISF o 1.50 de MadMapper) a 4.50. No cambia el número de líneas.
private func modernizar(_ src: String, _ etapa: Etapa) -> String {
    var s = reemplazar(#"(?m)^[ \t]*#version.*$"#, en: src, por: "")
    for (patron, nuevo) in [
        (#"\btexture2DRect\s*\("#, "texture("), (#"\btexture2D\s*\("#, "texture("), (#"\btexture2DLod\s*\("#, "textureLod("),
        (#"\bgl_FragColor\b"#, "isf_FragColor"), (#"\bgl_FragData\s*\[\s*0\s*\]"#, "isf_FragColor"),
        (#"\bvv_FragNormCoord\b"#, "isf_FragNormCoord"), (#"\bvv_vertShaderInit\b"#, "isf_vertShaderInit"),
        (#"\bvarying\b"#, etapa == .vertice ? "out" : "in"), (#"\battribute\b"#, "in"),
        // La precisión no significa nada en GLSL de escritorio, y si una declaración la trae y la definición
        // no, glslang lo toma como funciones distintas.
        (#"\bprecision\s+(lowp|mediump|highp)\s+\w+\s*;"#, ""), (#"\b(lowp|mediump|highp)\s+"#, ""),
        // MadMapper deja escribir "long" (el tipo de sus menús) donde va un int.
        (#"\blong\b"#, "int"),
    ] {
        s = reemplazar(patron, en: s, por: nuevo)
    }
    return s
}

/// Los macros de imagen de ISF y de MadMapper a llamadas de GLSL. Toda lectura pasa por `isf_voltear`.
public func traducirMacros(_ src: String) -> String {
    var s = src
    let normal: (String, String) -> String = { img, c in "texture(\(img), isf_voltear(\(c), _\(img)_flip))" }
    s = reemplazarLlamadas(s, "IMG_SIZE") { a in "_\(a[0])_imgSize" }
    for m in ["IMG_NORM_THIS_PIXEL", "IMG_THIS_NORM_PIXEL", "IMG_THIS_PIXEL"] {
        s = reemplazarLlamadas(s, m) { a in normal(a[0], "isf_FragNormCoord") }
    }
    s = reemplazarLlamadas(s, "IMG_NORM_PIXEL_LOD") { a in
        "textureLod(\(a[0]), isf_voltear(\(arg(a, 1)), _\(a[0])_flip), float(\(arg(a, 2, "0"))))"
    }
    s = reemplazarLlamadas(s, "IMG_TEXEL_FETCH") { a in
        "texelFetch(\(a[0]), isf_voltear(ivec2(\(arg(a, 1))), _\(a[0])_imgSize, _\(a[0])_flip), int(\(arg(a, 2, "0"))))"
    }
    s = reemplazarLlamadas(s, "IMG_NORM_PIXEL") { a in normal(a[0], arg(a, 1)) }
    s = reemplazarLlamadas(s, "IMG_PIXEL") { a in normal(a[0], "(\(arg(a, 1))) / _\(a[0])_imgSize") }
    // Surface FX de MadMapper: leen el medio de la superficie.
    let fx = entradaDelFX
    s = reemplazarLlamadas(s, "FX_IMG_SIZE") { _ in "_\(fx)_imgSize" }
    s = reemplazarLlamadas(s, "FX_NORM_PIXEL_LOD") { a in
        "textureLod(\(fx), isf_voltear(\(arg(a, 0)), _\(fx)_flip), float(\(arg(a, 1, "0"))))"
    }
    s = reemplazarLlamadas(s, "FX_TEXEL_FETCH") { a in
        "texelFetch(\(fx), isf_voltear(ivec2(\(arg(a, 0))), _\(fx)_imgSize, _\(fx)_flip), int(\(arg(a, 1, "0"))))"
    }
    s = reemplazarLlamadas(s, "FX_NORM_PIXEL") { a in normal(fx, arg(a, 0)) }
    return s
}

private func arg(_ a: [String], _ i: Int, _ porDefecto: String = "") -> String {
    i < a.count && !a[i].isEmpty ? a[i] : porDefecto
}

/// Reemplaza llamadas tipo NOMBRE(a, b) respetando paréntesis anidados; los argumentos ya van traducidos.
private func reemplazarLlamadas(_ src: String, _ nombre: String, _ f: ([String]) -> String) -> String {
    let u = Array(src.utf16)
    guard let re = try? NSRegularExpression(pattern: "\\b\(nombre)\\s*\\(") else { return src }
    var out: [UInt16] = []
    var i = 0
    var desde = 0
    while let m = re.firstMatch(in: src, range: NSRange(location: desde, length: u.count - desde)) {
        var j = m.range.location + m.range.length
        var prof = 1
        var ini = j
        var args: [String] = []
        while j < u.count {
            let c = u[j]
            if c == 40 { prof += 1 } else if c == 41 {
                prof -= 1
                if prof == 0 { break }
            } else if c == 44, prof == 1 {
                args.append(String(decoding: u[ini..<j], as: UTF16.self))
                ini = j + 1
            }
            j += 1
        }
        guard prof == 0 else { break }
        args.append(String(decoding: u[ini..<j], as: UTF16.self))
        out += u[i..<m.range.location]
        out += Array(f(args.map { traducirMacros($0.trimmingCharacters(in: .whitespacesAndNewlines)) }).utf16)
        i = j + 1
        desde = i
    }
    out += u[i...]
    return String(decoding: out, as: UTF16.self)
}

/// Resuelve `#include "archivo.glsl"`. Cada archivo incluido recibe su número de fuente en `#line`, para que
/// los errores digan de qué archivo son. Un mismo archivo se incluye una sola vez.
public func expandirIncludes(_ src: String, incluidos: [String: String], archivos: [String] = ["the file"],
                             lineaInicial: Int = 1) throws -> (src: String, archivos: [String]) {
    var mapa: [String: String] = [:]
    for (k, v) in incluidos { mapa[nombreIncluido(k)] = soloLF(v) }
    var vistos = Set<String>()
    var archivos = archivos
    func expandir(_ texto: String, _ num: Int, _ base: Int) throws -> String {
        try texto.components(separatedBy: "\n").enumerated().map { i, linea in
            guard let m = primera(#"^\s*#\s*include\s+["<]([^">]+)[">]"#, en: linea) else { return linea }
            let ruta = (linea as NSString).substring(with: m.range(at: 1))
            let clave = nombreIncluido(ruta)
            guard let contenido = mapa[clave] else {
                throw ErrorISF("The included file \(ultimoTramo(ruta)) is missing: pick it along with the .fs")
            }
            if !vistos.insert(clave).inserted { return "" }
            archivos.append(ultimoTramo(ruta))
            let n = archivos.count - 1
            return "#line 1 \(n)\n\(try expandir(contenido, n, 1))\n#line \(base + i + 1) \(num)"
        }.joined(separator: "\n")
    }
    return (try expandir(soloLF(src), 0, lineaInicial), archivos)
}

public func nombreIncluido(_ ruta: String) -> String {
    ultimoTramo(ruta).lowercased()
}

private func ultimoTramo(_ ruta: String) -> String {
    String(ruta.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last ?? Substring(ruta))
}

/// Lleva los errores de glslang ("ERROR: fuente:línea:") a la línea y el archivo originales.
public func explicarError(_ registro: String, archivos: [String] = ["the file"]) -> String {
    guard let re = try? NSRegularExpression(pattern: #"ERROR:\s*(\d+):(\d+):"#) else { return registro }
    let ns = registro as NSString
    var out = ""
    var i = 0
    for m in re.matches(in: registro, range: NSRange(location: 0, length: ns.length)) {
        out += ns.substring(with: NSRange(location: i, length: m.range.location - i))
        let f = Int(ns.substring(with: m.range(at: 1))) ?? 0
        let n = ns.substring(with: m.range(at: 2))
        out += f == 0 ? "line \(n):" : "\(f < archivos.count ? archivos[f] : "file \(f)"), line \(n):"
        i = m.range.location + m.range.length
    }
    out += ns.substring(from: i)
    return out.trimmingCharacters(in: .whitespacesAndNewlines)
}

// MARK: Tamaños de pase

/// Evalúa un tamaño de pase como "$WIDTH/2.0" o "floor($HEIGHT*0.5)". Solo números, variables con $,
/// + - * / y unas cuantas funciones: nada de código arbitrario.
public func evaluarTamano(_ expr: String, variables: [String: Double]) throws -> Double {
    var p = Evaluador(Array(expr.unicodeScalars), variables)
    let r = try p.suma()
    p.espacios()
    guard p.i == p.c.count else { throw ErrorISF("Expression not allowed: \(expr)") }
    guard r.isFinite else { throw ErrorISF("The size isn't a number: \(expr)") }
    return r
}

private struct Evaluador {
    let c: [Unicode.Scalar]
    let variables: [String: Double]
    var i = 0

    init(_ c: [Unicode.Scalar], _ variables: [String: Double]) {
        (self.c, self.variables) = (c, variables)
    }

    mutating func espacios() {
        while i < c.count, c[i].properties.isWhitespace { i += 1 }
    }

    mutating func toma(_ s: Unicode.Scalar) -> Bool {
        espacios()
        if i < c.count, c[i] == s {
            i += 1
            return true
        }
        return false
    }

    mutating func suma() throws -> Double {
        var r = try producto()
        while true {
            if toma("+") { r += try producto() } else if toma("-") { r -= try producto() } else { return r }
        }
    }

    mutating func producto() throws -> Double {
        var r = try unario()
        while true {
            if toma("*") { r *= try unario() } else if toma("/") { r /= try unario() } else { return r }
        }
    }

    mutating func unario() throws -> Double {
        if toma("-") { return -(try unario()) }
        if toma("+") { return try unario() }
        return try atomo()
    }

    mutating func palabra() -> String {
        var s = ""
        while i < c.count, c[i].properties.isAlphabetic || c[i] == "_" || ("0"..."9").contains(c[i]) {
            s.unicodeScalars.append(c[i])
            i += 1
        }
        return s
    }

    mutating func atomo() throws -> Double {
        espacios()
        guard i < c.count else { throw ErrorISF("Incomplete expression") }
        if toma("(") {
            let r = try suma()
            guard toma(")") else { throw ErrorISF("Missing a parenthesis") }
            return r
        }
        if c[i] == "$" {
            i += 1
            let n = palabra()
            guard let v = variables[n] else { throw ErrorISF("Unknown variable in a pass size: $\(n)") }
            return v
        }
        if ("0"..."9").contains(c[i]) || c[i] == "." {
            var s = ""
            while i < c.count, ("0"..."9").contains(c[i]) || c[i] == "." || c[i] == "e" || c[i] == "E" {
                s.unicodeScalars.append(c[i])
                i += 1
            }
            guard let v = Double(s) else { throw ErrorISF("Invalid number: \(s)") }
            return v
        }
        let f = palabra()
        guard !f.isEmpty, toma("(") else { throw ErrorISF("Expression not allowed") }
        var args = [try suma()]
        while toma(",") { args.append(try suma()) }
        guard toma(")") else { throw ErrorISF("Missing a parenthesis") }
        let a = args[0], b = args.count > 1 ? args[1] : 0
        switch f {
        case "floor": return a.rounded(.down)
        case "ceil": return a.rounded(.up)
        case "round": return a.rounded()
        case "abs": return Swift.abs(a)
        case "sqrt": return a.squareRoot()
        case "max": return Swift.max(a, b)
        case "min": return Swift.min(a, b)
        case "pow": return Foundation.pow(a, b)
        default: throw ErrorISF("Function not allowed in a size: \(f)")
        }
    }
}

// MARK: Curvas

/// Curva de MadMapper ([x0, y0, x1, y1, ...]) muestreada con Catmull-Rom en `n` valores entre 0 y 1.
public func muestrearCurva(_ puntos: [Double], n: Int = 256) -> [Float] {
    var p: [(Double, Double)] = stride(from: 0, to: puntos.count - 1, by: 2).map { (puntos[$0], puntos[$0 + 1]) }
    p.sort { $0.0 < $1.0 }
    if p.isEmpty { p = [(0, 0), (1, 1)] }
    return (0..<n).map { k in
        let x = Double(k) / Double(n - 1)
        var y: Double
        if x <= p[0].0 {
            y = p[0].1
        } else if x >= p[p.count - 1].0 {
            y = p[p.count - 1].1
        } else {
            var i = 0
            while p[i + 1].0 < x { i += 1 }
            let (y1, y2) = (p[i].1, p[i + 1].1)
            let y0 = i > 0 ? p[i - 1].1 : 2 * y1 - y2
            let y3 = i + 2 < p.count ? p[i + 2].1 : 2 * y2 - y1
            let d = p[i + 1].0 - p[i].0
            let t = (x - p[i].0) / (d == 0 ? 1 : d)
            y = 0.5 * (2 * y1 + (-y0 + y2) * t + (2 * y0 - 5 * y1 + 4 * y2 - y3) * t * t + (-y0 + 3 * y1 - 3 * y2 + y3) * t * t * t)
        }
        return Float(min(max(y, 0), 1))
    }
}

// MARK: JSON tolerante

/// Los encabezados de MadMapper no siempre son JSON estricto: comas de más o de menos entre objetos,
/// comentarios, números como "360." o ".5", True/False, comillas simples, barras invertidas sueltas,
/// saltos de línea dentro de los textos y texto suelto después de cerrar el objeto.
public func jsonTolerante(_ texto: String) throws -> Any {
    if let d = texto.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) { return o }
    let c = Array(texto.unicodeScalars)
    var out: [Unicode.Scalar] = []
    var i = 0
    var prof = 0
    func ultimo() -> Unicode.Scalar? { out.last { !$0.properties.isWhitespace } }
    func abrir() {
        if let u = ultimo(), "}]\"".unicodeScalars.contains(u) { out.append(",") }
    }
    func digito(_ s: Unicode.Scalar) -> Bool { ("0"..."9").contains(s) }
    func letra(_ s: Unicode.Scalar) -> Bool { ("a"..."z").contains(s) || ("A"..."Z").contains(s) || s == "_" }
    let escapes: Set<Unicode.Scalar> = ["\"", "\\", "/", "b", "f", "n", "r", "t", "u"]
    while i < c.count {
        let ch = c[i]
        if ch == "\"" || ch == "'" {
            var j = i + 1
            while j < c.count, c[j] != ch { j += c[j] == "\\" ? 2 : 1 }
            abrir()
            out.append("\"")
            var k = i + 1
            while k < min(j, c.count) {
                let s = c[k]
                if s == "\\" {
                    let sig = k + 1 < c.count ? c[k + 1] : " "
                    if sig == "'" {
                        out.append("'")
                        k += 2
                    } else if escapes.contains(sig) {
                        out += ["\\", sig]
                        k += 2
                    } else {
                        out += ["\\", "\\"]
                        k += 1
                    }
                    continue
                }
                switch s {
                case "\"": out += ["\\", "\""]
                case "\r": break
                case "\n": out += ["\\", "n"]
                case "\t": out += ["\\", "t"]
                default: out.append(s)
                }
                k += 1
            }
            out.append("\"")
            i = j + 1
        } else if ch == "/", i + 1 < c.count, c[i + 1] == "/" {
            while i < c.count, c[i] != "\n" { i += 1 }
        } else if ch == "/", i + 1 < c.count, c[i + 1] == "*" {
            var k = i + 2
            while k + 1 < c.count, !(c[k] == "*" && c[k + 1] == "/") { k += 1 }
            i = k + 1 < c.count ? k + 2 : c.count
        } else if ch == "}" || ch == "]" {
            while let u = out.last, u.properties.isWhitespace { out.removeLast() }
            if out.last == "," { out.removeLast() }
            out.append(ch)
            i += 1
            prof -= 1
            if prof == 0 { break }
        } else if ch == "{" || ch == "[" {
            abrir()
            out.append(ch)
            i += 1
            prof += 1
        } else if digito(ch) || ch == "-" || ch == "+" || ch == "." {
            var j = i
            if c[j] == "-" || c[j] == "+" { j += 1 }
            var entero: [Unicode.Scalar] = [], decimal: [Unicode.Scalar] = [], exponente: [Unicode.Scalar] = []
            while j < c.count, digito(c[j]) { entero.append(c[j]); j += 1 }
            var punto = false
            if j < c.count, c[j] == "." {
                punto = true
                j += 1
                while j < c.count, digito(c[j]) { decimal.append(c[j]); j += 1 }
            }
            if j < c.count, c[j] == "e" || c[j] == "E" {
                var k = j + 1
                var e: [Unicode.Scalar] = [c[j]]
                if k < c.count, c[k] == "-" || c[k] == "+" { e.append(c[k]); k += 1 }
                let antes = e.count
                while k < c.count, digito(c[k]) { e.append(c[k]); k += 1 }
                if e.count > antes { exponente = e; j = k }
            }
            if j < c.count, c[j] == "f" || c[j] == "F" { j += 1 }
            if ch == "-" { out.append("-") }
            out += entero.isEmpty ? ["0"] : entero
            if punto { out += ["."] + (decimal.isEmpty ? ["0"] : decimal) }
            out += exponente
            i = j > i ? j : i + 1
        } else if letra(ch) {
            var w = ""
            while i < c.count, letra(c[i]) || digito(c[i]) {
                w.unicodeScalars.append(c[i])
                i += 1
            }
            let l = w.lowercased()
            out += ["true", "false", "null"].contains(l) ? Array(l.unicodeScalars) : Array("\"\(w)\"".unicodeScalars)
        } else {
            out.append(ch)
            i += 1
        }
    }
    var s = ""
    s.unicodeScalars.append(contentsOf: out)
    return try JSONSerialization.jsonObject(with: Data(s.utf8))
}

// MARK: Ayudas

/// Muchos archivos de MadMapper traen fin de línea de Windows, y Swift toma "\r\n" como un solo carácter:
/// partir por "\n" no los separaría.
private func soloLF(_ s: String) -> String {
    s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
}

/// Las claves se escriben en mayúsculas o no ("Label", "LABEL"): se pasan a mayúsculas.
private func mayus(_ d: [String: Any]) -> [String: Any] {
    var r: [String: Any] = [:]
    for (k, v) in d { r[k.uppercased()] = v }
    return r
}

private func texto(_ v: Any?) -> String? {
    switch v {
    case let s as String: s
    case let n as NSNumber: n.stringValue
    default: nil
    }
}

private func numero(_ v: Any) -> Double? {
    switch v {
    case let n as NSNumber: n.doubleValue
    case let s as String: Double(s.trimmingCharacters(in: .whitespaces))
    default: nil
    }
}

private func lista(_ v: Any?) -> [Double]? {
    guard let v else { return nil }
    if let a = v as? [Any] { return a.map { numero($0) ?? 0 } }
    if let s = v as? String, Double(s) == nil {
        return ["true", "1", "yes"].contains(s.lowercased()) ? [1] : nil
    }
    return numero(v).map { [$0] }
}

private func comoBool(_ v: Any?) -> Bool {
    switch v {
    case let s as String: ["true", "1", "yes"].contains(s.trimmingCharacters(in: .whitespaces).lowercased())
    case let n as NSNumber: n.doubleValue != 0
    default: false
    }
}

private func esNombre(_ s: String) -> Bool {
    primera(#"^[A-Za-z_]\w*$"#, en: s) != nil
}

private func primera(_ patron: String, en s: String) -> NSTextCheckingResult? {
    (try? NSRegularExpression(pattern: patron))?.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length))
}

private func reemplazar(_ patron: String, en s: String, por plantilla: String) -> String {
    guard let re = try? NSRegularExpression(pattern: patron) else { return s }
    return re.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length),
                                       withTemplate: NSRegularExpression.escapedTemplate(for: plantilla))
}
