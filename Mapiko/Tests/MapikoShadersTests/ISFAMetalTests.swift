// De punta a punta: un ISF o un Material de MadMapper, analizado y traducido por MapikoCore, llega a MSL.
import Foundation
import Testing
import MapikoCore
import MapikoShaders

private let prototipo = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("prototipo/shaders")

private func leer(_ ruta: String) throws -> String {
    try String(contentsOf: prototipo.appendingPathComponent(ruta), encoding: .utf8)
}

private func aMetal(_ fuente: String, vs: String? = nil, incluidos: [String: String] = [:]) throws -> (ShaderISF, ShaderMetal) {
    let isf = try analizarISF(fuente)
    let glsl = try traducirISF(isf, vs: vs, incluidos: incluidos, defines: definesDe(isf, valores: valoresPorDefecto(isf.entradas)))
    do {
        return (isf, try traducirAMetal(vertice: glsl.vertice, fragmento: glsl.fragmento))
    } catch let e as ErrorDeShader {
        let archivos = e.etapa == "vértice" ? glsl.archivosVertice : glsl.archivosFragmento
        throw ErrorISF("\(e.etapa): \(explicarError(e.registro, archivos: archivos))")
    }
}

@Test("los cuatro shaders de ejemplo llegan a Metal", arguments: ["rayas.fs", "ondas.fs", "eco.fs", "caleidoscopio.fs"])
func ejemplos(_ archivo: String) throws {
    let (isf, s) = try aMetal(try leer(archivo))
    #expect(s.fragmento.codigo.contains("fragment"))
    for e in isf.entradas where !e.tipo.esImagen {
        #expect(s.fragmento.desplazamientos[e.nombre] != nil || !(isf.glsl.contains(e.nombre)), "\(archivo): \(e.nombre)")
    }
}

// Metal tiene 31 lugares para búferes y texturas. Si una etapa no usa los uniforms, SPIRV-Cross no les da lugar
// y avisa con 0xFFFFFFFF; mandarle eso a la GPU tronaba la app en el iPad (diciembre de 2026, con eco.fs).
@Test("cada búfer y textura cae en un lugar que Metal acepta", arguments: ["rayas.fs", "ondas.fs", "eco.fs", "caleidoscopio.fs"])
func lugaresValidos(_ archivo: String) throws {
    let (_, s) = try aMetal(try leer(archivo))
    for etapa in [s.vertice, s.fragmento] {
        if let b = etapa.buferDeUniformes { #expect(b < 31, "\(archivo): búfer en \(b)") }
        for (nombre, t) in etapa.texturas { #expect(t < 31, "\(archivo): \(nombre) en \(t)") }
    }
}

@Test("un Material con las tres librerías de MadMapper, un .vs y el cuadro anterior llega a Metal")
func materialCompleto() throws {
    let incluidos = try Dictionary(uniqueKeysWithValues: ["MadCommon.glsl", "MadNoise.glsl", "MadSDF.glsl"].map { ($0, try leer("madmapper/\($0)")) })
    let fs = """
    /*{
        "RESOURCE_TYPE": "Material For MadMapper",
        "INPUTS": [
            { "LABEL": "Escala", "NAME": "mat_escala", "TYPE": "float", "MIN": 1, "MAX": 20, "DEFAULT": 4 },
            { "LABEL": "Color", "NAME": "mat_color", "TYPE": "color", "DEFAULT": [1, 0.5, 0, 1] },
            { "LABEL": "Forma", "NAME": "mat_forma", "TYPE": "long", "VALUES": ["Círculo", "Cuadro"], "DEFAULT": "Cuadro", "FLAGS": "generate_as_define" },
            { "LABEL": "Curva", "NAME": "mat_curva", "TYPE": "curve" },
        ],
        "GENERATORS": [ { "NAME": "mat_t", "TYPE": "animator", "PARAMS": { "speed": 0.5 } } ],
    }*/
    #include "MadCommon.glsl"
    #include "MadNoise.glsl"
    #include "MadSDF.glsl"

    in vec2 desdeElVertice;

    vec4 materialColorForPixel(vec2 uv) {
        float n = vnoise(uv * mat_escala + mat_t);
        #ifdef mat_forma_IS_Cuadro
        float d = rectangle(uv - 0.5, vec2(0.3));
        #else
        float d = circle(uv - 0.5, 0.3);
        #endif
        vec3 c = hsv2rgb(vec3(n, 1, 1)) * mat_color.rgb * IMG_NORM_PIXEL(mat_curva, vec2(n, 0.5)).r;
        vec4 antes = IMG_NORM_PIXEL(mm_LastFrame, uv);
        int k = 2;
        return mix(vec4(c * step(d, 0) + desdeElVertice.x * k, 1), antes, 0.5);
    }
    """
    let vs = """
    out vec2 desdeElVertice;
    void materialVsFunc(vec2 uv) { desdeElVertice = uv * 2; }
    """
    let (isf, s) = try aMetal(fs, vs: vs, incluidos: incluidos)
    #expect(isf.usaUltimoCuadro)
    #expect(s.fragmento.texturas.keys.contains("mm_LastFrame"))
    #expect(s.fragmento.texturas.keys.contains("mat_curva"))
    #expect(s.fragmento.desplazamientos["mat_t"] != nil)
    #expect(s.fragmento.desplazamientos["mat_color"] != nil)
    #expect(s.vertice.codigo.contains("vertex"))
}

@Test("un Surface FX llega a Metal con el medio como textura")
func fx() throws {
    let (_, s) = try aMetal("""
    /*{ "INPUTS": [ { "NAME": "fx_k", "TYPE": "float", "DEFAULT": 0.5 } ] }*/
    vec4 fxColorForPixel(vec2 mm_FragNormCoord) {
        vec2 t = 1.0 / FX_IMG_SIZE();
        return FX_NORM_PIXEL(mm_FragNormCoord + t) * fx_k + FX_TEXEL_FETCH(ivec2(0), 0);
    }
    """)
    #expect(s.fragmento.texturas.keys.contains(entradaDelFX))
}

@Test("un error en una librería dice el archivo y la línea")
func errorEnLibreria() throws {
    let fs = """
    /*{ "INPUTS": [] }*/
    #include "Rota.glsl"
    vec4 materialColorForPixel(vec2 uv) { return vec4(f(uv)); }
    """
    #expect { try aMetal(fs, incluidos: ["Rota.glsl": "float f(vec2 p) {\n  return p.x + noExiste;\n}"]) } throws: {
        "\($0)".contains("Rota.glsl, line 2")
    }
}

private let ejemplosDeLaApp = prototipo.deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("App/Shaders/Ejemplos")

@Test("los shaders de cámara llegan a Metal, leen la cámara y caben en Metal",
      arguments: ["Body Pixels.fs", "Body Particles.fs", "Body Echo.fs", "Camera.fs"])
func shadersDeCamara(_ archivo: String) throws {
    let fuente = try String(contentsOf: ejemplosDeLaApp.appendingPathComponent(archivo), encoding: .utf8)
    let (isf, s) = try aMetal(fuente)
    #expect(isf.usaCamara)
    #expect(isf.entradaDeEfecto == nil, "\(archivo) debe ser un generador, no un efecto")
    #expect(s.fragmento.texturas["cameraMask"] != nil, "\(archivo): sin la silueta")
    for etapa in [s.vertice, s.fragmento] {
        if let b = etapa.buferDeUniformes { #expect(b < 31, "\(archivo): búfer en \(b)") }
        for (nombre, t) in etapa.texturas { #expect(t < 31, "\(archivo): \(nombre) en \(t)") }
    }
}

@Test("con Bright UV o Dark Backlight el shader no lee la silueta de la IA; con Person sí",
      arguments: ["Body Pixels.fs", "Body Particles.fs", "Body Echo.fs", "Camera.fs"])
func fuenteDeLaSilueta(_ archivo: String) throws {
    let fuente = try String(contentsOf: ejemplosDeLaApp.appendingPathComponent(archivo), encoding: .utf8)
    let isf = try analizarISF(fuente)
    for (opcion, conIA) in [(0.0, true), (1.0, false), (2.0, false)] {
        var valores = valoresPorDefecto(isf.entradas)
        valores["fuente"] = [opcion]
        let glsl = try traducirISF(isf, vs: nil, incluidos: [:], defines: definesDe(isf, valores: valores))
        let s = try traducirAMetal(vertice: glsl.vertice, fragmento: glsl.fragmento)
        #expect((s.fragmento.texturas["cameraMask"] != nil) == conIA, "\(archivo), opción \(opcion)")
        #expect(s.fragmento.texturas["camera"] != nil || conIA, "\(archivo), opción \(opcion): sin la imagen")
    }
}

@Test("los efectos para video llegan a Metal, son efectos y Smart Mix le da música a sus sliders",
      arguments: ["RGB Split.fs", "Glitch.fs", "LED Pixels.fs", "Echo Trails.fs", "Neon Edges.fs", "Mirror.fs",
                  "Ripple.fs", "Zoom Pulse.fs", "Tunnel.fs", "Hue Cycle.fs", "Duotone.fs", "Strobe.fs", "VHS.fs",
                  "Slices.fs", "Twirl.fs", "Glow.fs", "Video Particles.fs", "Halftone.fs", "Shake.fs",
                  "Wave Warp.fs", "Heat Vision.fs", "Blur.fs", "Posterize.fs", "Video Look.fs"])
func efectosParaVideo(_ archivo: String) throws {
    let fuente = try String(contentsOf: ejemplosDeLaApp.appendingPathComponent(archivo), encoding: .utf8)
    let (isf, s) = try aMetal(fuente)
    #expect(isf.entradaDeEfecto == "inputImage", "\(archivo) debe ser un efecto")
    #expect(s.fragmento.texturas["inputImage"] != nil, "\(archivo): no lee el video")
    for etapa in [s.vertice, s.fragmento] {
        if let b = etapa.buferDeUniformes { #expect(b < 31, "\(archivo): búfer en \(b)") }
        for (nombre, t) in etapa.texturas { #expect(t < 31, "\(archivo): \(nombre) en \(t)") }
    }
    // Mix es maestro: ningún preset lo mueve. Los demás sliders sí reciben un sonido.
    let mezcla = PresetDeFabrica.mezcla.ajustes(entradas: isf.entradas, valores: [:])
    #expect(mezcla["mezcla"] == nil, "\(archivo): Mix no debe moverse con la música")
    #expect(mezcla.values.contains { $0.senal != nil }, "\(archivo): Smart Mix no le dio música a nada")
}
