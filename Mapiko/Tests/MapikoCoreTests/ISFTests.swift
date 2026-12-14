// Pruebas del análisis de ISF y de Materials de MadMapper, y de los generadores. Son las de
// prototipo/pruebas-isf.mjs, cambiadas donde Mapiko genera GLSL 4.50 en vez de GLSL ES.
import Foundation
import Testing
@testable import MapikoCore

/// Los shaders de ejemplo del prototipo.
let carpetaDeShaders = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("prototipo/shaders")

func leerShader(_ nombre: String) throws -> String {
    try String(contentsOf: carpetaDeShaders.appendingPathComponent(nombre), encoding: .utf8)
}

/// Un Material escrito como los de MadMapper: sin main, claves en minúsculas, comas de más y de menos.
let materialDePrueba = """
/*{
    "RESOURCE_TYPE": "Material For MadMapper",
    "INPUTS": [
        { "Label": "Animación/Velocidad", "NAME": "mat_speed", "TYPE": "float", "MIN": 0.0, "MAX": 2., "DEFAULT": .5 },
        { "LABEL": "Pasos", "NAME": "mat_pasos", "TYPE": "int", "MIN": 1, "MAX": 5, "DEFAULT": 2 },
        { "LABEL": "Forma", "NAME": "mat_forma", "TYPE": "long", "DEFAULT": "Círculo", "VALUES": ["Nada", "Círculo", "Cuadro dos"], "FLAGS": "generate_as_define" },
        { "LABEL": "Aleatorio", "NAME": "ALEATORIO", "TYPE": "bool", "DEFAULT": "True", "FLAGS": "generate_as_define,button" },
        { "LABEL": "Más uno", "NAME": "mat_mas", "TYPE": "bool", "FLAGS": "button,trigger" },
        { "LABEL": "Rango", "NAME": "mat_rango", "TYPE": "floatRange", "DEFAULT": [0.2, 0.8] },
        { "LABEL": "Curva", "NAME": "mat_curva", "TYPE": "curve", "DEFAULT": [0,0, 1,1,] },
        { "LABEL": "Centro", "NAME": "mat_centro", "TYPE": "point2D", "DEFAULT": 0.5 },
        { "LABEL": "Oculto", "NAME": "mat_oculto", "TYPE": "float", "FLAGS": "hidden" },
    ],
    // los generadores corren en el CPU
    "GENERATORS": [
        {"NAME": "mat_tiempo", "TYPE": "time_base", "PARAMS": {"speed": "mat_speed", "speed_curve": 2}}
        {"NAME": "mat_cuenta", "TYPE": "incrementer", "PARAMS": {"increment": "mat_mas"}},
    ],
    "RENDER_SETTINGS": { "CLAMP_MATERIAL_OUTPUT": false },
}*/

#include "Comun.glsl"

vec4 materialColorForPixel( vec2 texCoord )
{
    return vec4(doble(texCoord.x) * mat_tiempo, IMG_NORM_PIXEL(mat_curva, vec2(texCoord.x, 0.5)).r, mat_cuenta, 1.0);
}
"""

@Test("los shaders de ejemplo se analizan y traducen sin restos de GLSL viejo")
func shadersDeEjemplo() throws {
    for f in ["rayas.fs", "ondas.fs", "eco.fs", "caleidoscopio.fs"] {
        let isf = try analizarISF(try leerShader(f))
        let t = try traducirISF(isf)
        #expect(t.fragmento.range(of: #"gl_FragColor|texture2D|IMG_(NORM_|THIS_)?PIXEL|IMG_SIZE"#, options: .regularExpression) == nil, "\(f)")
        #expect(t.vertice.contains("isf_vertShaderInit();"))
    }
}

@Test("el encabezado da entradas, pases y valores por defecto")
func encabezado() throws {
    let isf = try analizarISF(try leerShader("rayas.fs"))
    #expect(isf.entradas.map(\.tipo) == [.float, .float, .float, .bool, .long, .event])
    #expect(valoresPorDefecto(isf.entradas) == ["ancho": [0.1], "angulo": [0], "velocidad": [0.2], "invertir": [0], "modo": [0], "destello": [0]])
    let eco = try analizarISF(try leerShader("eco.fs"))
    #expect(eco.pases.count == 2)
    #expect(eco.pases[0].objetivo == "memoria")
    #expect(try traducirISF(eco).fragmento.contains("uniform sampler2D memoria;"))
}

@Test("los macros de imagen se traducen, también anidados, y toda lectura sabe voltear")
func macros() {
    #expect(traducirMacros("IMG_NORM_PIXEL(a, vec2(0.5))") == "texture(a, isf_voltear(vec2(0.5), _a_flip))")
    #expect(traducirMacros("IMG_PIXEL(a, gl_FragCoord.xy)") == "texture(a, isf_voltear((gl_FragCoord.xy) / _a_imgSize, _a_flip))")
    #expect(traducirMacros("IMG_THIS_PIXEL(b)") == "texture(b, isf_voltear(isf_FragNormCoord, _b_flip))")
    #expect(traducirMacros("IMG_PIXEL(a, IMG_SIZE(a) * 0.5)") == "texture(a, isf_voltear((_a_imgSize * 0.5) / _a_imgSize, _a_flip))")
    #expect(traducirMacros("IMG_TEXEL_FETCH(a, p, 0)") == "texelFetch(a, isf_voltear(ivec2(p), _a_imgSize, _a_flip), int(0))")
}

@Test("acepta IMPORTED como objeto o como lista, y JSON con comas sobrantes")
func importados() throws {
    let a = try analizarISF(#"/*{ "IMPORTED": { "tex": { "PATH": "a.png" } }, }*/ void main(){}"#)
    let b = try analizarISF(#"/*{ "IMPORTED": [ { "NAME": "tex", "PATH": "a.png" } ] }*/ void main(){}"#)
    #expect(a.importados == [ImportadoISF(nombre: "tex", ruta: "a.png")])
    #expect(b.importados == a.importados)
    #expect(try traducirISF(a).fragmento.contains("uniform sampler2D tex;"))
}

@Test("rechaza archivos que no son ISF con un mensaje claro")
func rechazos() {
    #expect { try analizarISF("void main(){}") } throws: { "\($0)".contains("JSON header") }
    #expect { try analizarISF(#"/*{ "INPUTS": [ { "NAME": "x", "TYPE": "rara" } ] }*/"#) } throws: { "\($0)".contains("Unknown input type") }
    #expect { try analizarISF(#"/*{ "RESOURCE_TYPE": "Laser Material for MadMapper" }*/ void laserMaterialFunc(int a){}"#) } throws: { "\($0)".contains("laser") }
    #expect { try analizarISF(#"/*{ "IMPORTED": [ { "NAME": "c", "TYPE": "cube", "PATH": "x" } ] }*/ vec4 materialColorForPixel(vec2 t){return vec4(1);}"#) } throws: { "\($0)".contains("cube") }
}

@Test("los tamaños de pase se evalúan sin ejecutar código arbitrario")
func tamanos() throws {
    #expect(try evaluarTamano("$WIDTH/2.0", variables: ["WIDTH": 1920]) == 960)
    #expect(try evaluarTamano("floor($HEIGHT*0.33)", variables: ["HEIGHT": 1080]) == 356)
    #expect(try evaluarTamano("64", variables: [:]) == 64)
    #expect(try evaluarTamano("max($WIDTH, 2) - -1", variables: ["WIDTH": 1]) == 3)
    #expect { try evaluarTamano("alert(1)", variables: [:]) } throws: { "\($0)".contains("not allowed") }
    #expect { try evaluarTamano("$NADA", variables: [:]) } throws: { "\($0)".contains("Unknown variable") }
    #expect { try evaluarTamano("1 2", variables: [:]) } throws: { _ in true }
}

@Test("los errores del compilador apuntan al archivo y la línea originales")
func errores() {
    #expect(explicarError("ERROR: 0:20: x undeclared") == "line 20: x undeclared")
    #expect(explicarError("ERROR: 1:7: y undeclared", archivos: ["the .fs", "MadNoise.glsl"]) == "MadNoise.glsl, line 7: y undeclared")
}

@Test("lee el encabezado de un Material de MadMapper")
func encabezadoDeMaterial() throws {
    let m = try analizarISF(materialDePrueba)
    #expect(m.clase == .material)
    let por = Dictionary(uniqueKeysWithValues: m.entradas.map { ($0.nombre, $0) })
    #expect(por["mat_speed"]?.etiqueta == "Animación › Velocidad")
    #expect(por["mat_speed"]?.defecto == [0.5])
    #expect(por["mat_speed"]?.maximo == [2])
    #expect(por["mat_forma"]?.etiquetas == ["Nada", "Círculo", "Cuadro dos"])
    #expect(por["mat_forma"]?.valores == [0, 1, 2])
    #expect(por["mat_forma"]?.defecto == [1])
    #expect(por["ALEATORIO"]?.defecto == [1])
    #expect(por["mat_mas"]?.tipo == .event)
    #expect(por["mat_centro"]?.defecto == [0.5, 0.5])
    #expect(por["mat_oculto"]?.oculta == true)
    #expect(m.generadores.map { [$0.nombre, $0.tipo] } == [["mat_tiempo", "time_base"], ["mat_cuenta", "incrementer"]])
    #expect(m.generadores[0].parametros["speed_curve"] == .numero(2))
    #expect(m.generadores[0].parametros["speed"] == .texto("mat_speed"))
    #expect(m.limitar == false)
    #expect(m.usaUltimoCuadro == false)
    #expect(valoresPorDefecto(m.entradas)["mat_rango"] == [0.2, 0.8])
    #expect(valoresPorDefecto(m.entradas)["mat_curva"] == [0, 0, 1, 1])
}

@Test("jsonTolerante acepta lo que escriben los archivos reales")
func json() throws {
    let a = try jsonTolerante("{ \"a\": 360., \"b\": .5, \"c\": -1.0f, \"d\": True, // nota\n \"e\": [1,2,], }") as! [String: Any]
    #expect(a["a"] as? Double == 360)
    #expect(a["b"] as? Double == 0.5)
    #expect(a["c"] as? Double == -1)
    #expect(a["d"] as? Bool == true)
    #expect(a["e"] as? [Int] == [1, 2])
    let b = try jsonTolerante("{ \"l\": [ {\"x\": 1} {\"x\": 2} ], \"t\": \"dos\nlíneas\" }") as! [String: Any]
    #expect((b["l"] as? [[String: Int]])?.map { $0["x"] } == [1, 2])
    #expect(b["t"] as? String == "dos\nlíneas")
    let c = try jsonTolerante(#"{ "url": "http://a/b", "v": "/custom/BPM/bpm" }"#) as! [String: Any]
    #expect(c["url"] as? String == "http://a/b")
    #expect(c["v"] as? String == "/custom/BPM/bpm")
}

@Test("un Material se traduce con main, includes, defines y uniforms de generadores")
func traduccionDeMaterial() throws {
    let m = try analizarISF(materialDePrueba)
    let defines = definesDe(m, valores: valoresPorDefecto(m.entradas))
    #expect(defines == "#define mat_forma_IS_C_rculo\n#define ALEATORIO_IS_true")
    let otros = definesDe(m, valores: ["mat_forma": [2], "ALEATORIO": [0]])
    #expect(otros == "#define mat_forma_IS_Cuadro_dos\n#define ALEATORIO_IS_false")
    let t = try traducirISF(m, incluidos: ["carpeta/comun.GLSL": "float doble(float x) { return x * 2.0; }"], defines: defines)
    let f = t.fragmento
    for linea in ["uniform float mat_tiempo;", "uniform int mat_pasos;", "uniform vec2 mat_rango;", "uniform sampler2D mat_curva;",
                  "uniform sampler2D mm_LastFrame;", "uniform bool _mm_LastFrame_flip;", "#line \(m.lineaGLSL) 0\n", "#line 1 1\nfloat doble",
                  "materialColorForPixel(isf_FragNormCoord); isf_FragColor = c;", defines] {
        #expect(f.contains(linea), "\(linea)")
    }
    #expect(!f.contains("#include") && !f.contains("IMG_NORM_PIXEL"))
    #expect(t.archivosFragmento[1] == "Comun.glsl")
    #expect(t.vertice.contains("void main() { isf_vertShaderInit(); }"))
    #expect { try traducirISF(m) } throws: { "\($0)".contains("The included file Comun.glsl is missing") }
}

@Test("un Surface FX recibe el medio como entrada y FX_NORM_PIXEL lo lee")
func surfaceFX() throws {
    let fx = try analizarISF("/*{ \"INPUTS\": [ { \"NAME\": \"fx_k\", \"TYPE\": \"float\" } ] }*/\nvec4 fxColorForPixel(vec2 mm_FragNormCoord) { return FX_NORM_PIXEL(mm_FragNormCoord) * fx_k; }")
    #expect(fx.clase == .fx)
    #expect(fx.entradas[0].nombre == entradaDelFX)
    let f = try traducirISF(fx).fragmento
    #expect(f.contains("texture(\(entradaDelFX), isf_voltear(mm_FragNormCoord, _\(entradaDelFX)_flip))"))
    #expect(f.contains("fxColorForPixel(isf_FragNormCoord)"))
}

@Test("el encabezado puede venir después de otros comentarios y la línea del GLSL es la del archivo")
func encabezadoTardio() throws {
    let m = try analizarISF("// autor\n/* otro comentario */\n/*{ \"INPUTS\": [] }*/\nvec4 materialColorForPixel(vec2 t) { return vec4(1.0); }")
    #expect(m.clase == .material)
    #expect(m.lineaGLSL == 3)
    #expect(try traducirISF(m).fragmento.contains("#line 3 0\n"))
}

@Test("los archivos con fin de línea de Windows se leen igual")
func finDeLineaDeWindows() throws {
    let m = try analizarISF("/*{ \"INPUTS\": [] }*/\r\n#include \"A.glsl\"\r\nvec4 materialColorForPixel(vec2 t) { return vec4(a()); }\r\n")
    #expect(m.lineaGLSL == 1)
    let f = try traducirISF(m, incluidos: ["A.glsl": "// a\r\nfloat a() { return 1.0; }\r\n"]).fragmento
    #expect(!f.contains("#include") && !f.contains("\r"))
    #expect(f.contains("#line 1 1\n// a\nfloat a()"))
    #expect(f.contains("#line 3 0\nvec4 materialColorForPixel"))
}

@Test("la curva se muestrea entre sus puntos")
func curva() {
    #expect(muestrearCurva([0, 0, 1, 1], n: 5).map { ($0 * 1000).rounded() / 1000 } == [0, 0.25, 0.5, 0.75, 1])
    #expect(muestrearCurva([0.5, 0.3], n: 3)[0] == Float(0.3))
}

// MARK: Generadores

private func gen(_ nombre: String, _ tipo: String, _ p: [String: ParametroDeGenerador]) -> GeneradorISF {
    GeneradorISF(nombre: nombre, tipo: tipo, parametros: p)
}

private func r6(_ x: Double?) -> Double { ((x ?? .nan) * 1e6).rounded() / 1e6 }

@Test("time_base suma velocidad por tiempo, con curva, reversa, BPM y reset")
func timeBase() {
    var g = Generadores([gen("t", "time_base", ["speed": .texto("v"), "speed_curve": .numero(2), "reverse": .texto("r"), "reset": .texto("z")])])
    g.paso(0.1, entradas: ["v": [-2], "r": [0], "z": [0]])
    #expect(r6(g.valores["t"]) == -0.4) // -(2^2) * 0.1, conserva el signo
    g.paso(0.1, entradas: ["v": [1], "r": [1], "z": [0]])
    #expect(r6(g.valores["t"]) == -0.5)
    g.paso(0.1, entradas: ["v": [1], "r": [0], "z": [1]])
    #expect(r6(g.valores["t"]) == 0.1)
    var b = Generadores([gen("t", "time_base", ["speed": .numero(0.3), "bpm_sync": .numero(1)])])
    b.paso(0.1, entradas: [:])
    #expect(r6(b.valores["t"]) == 0.05) // 0.3 se cuantiza a 1/4 de pulso, a 120 BPM: 0.25*2*0.1
}

@Test("time_base con strob solo avanza cada tantos segundos")
func strob() {
    var g = Generadores([gen("t", "time_base", ["speed": .numero(1), "strob": .numero(0.25)])])
    let vals = (0..<6).map { _ in r6(g.paso(0.1, entradas: [:])["t"]) }
    #expect(vals == [0.1, 0.1, 0.3, 0.3, 0.5, 0.5])
}

@Test("animator, shaper, multiplier, incrementer, linear_filter, adsr y pass_thru")
func otrosGeneradores() {
    var forma = EntradaISF(nombre: "forma", tipo: .long)
    forma.etiquetas = ["Smooth", "Cut"]
    forma.valores = [0, 1]
    var g = Generadores([
        gen("a", "animator", ["speed": .numero(1), "shape": .texto("In")]),
        gen("s", "shaper", ["input_value": .numero(0.75), "shape": .texto("forma")]),
        gen("m", "multiplier", ["value1": .texto("x"), "value2": .numero(3)]),
        gen("i", "incrementer", ["increment": .texto("mas"), "decrement": .texto("menos")]),
        gen("l", "linear_filter", ["input_value": .texto("x"), "duration": .numero(1)]),
        gen("r", "adsr", ["input_value": .texto("x"), "attack": .numero(0), "release": .numero(0), "decay": .numero(0.15)]),
        gen("p", "pass_thru", ["input_value": .texto("/custom/BPM/bpm")]),
    ], entradas: [forma])
    var v = g.paso(0.25, entradas: ["forma": [1], "x": [2], "mas": [1], "menos": [0]])
    #expect(v["a"] == 0.25)
    #expect(v["s"] == 1) // Cut en 0.75
    #expect(v["m"] == 6)
    #expect(v["i"] == 1)
    #expect(v["l"] == 2)
    #expect(v["p"] == 120)
    v = g.paso(0.25, entradas: ["forma": [0], "x": [0], "mas": [1], "menos": [0]]) // el botón sigue apretado: no cuenta otra vez
    #expect(v["i"] == 1)
    #expect(v["l"] == 1.5) // va de 2 a 0 en 1 s: a los 0.25 s lleva un cuarto
    #expect(v["r"] == 0) // ya pasó el decay de 0.15 s y release 0 baja de golpe
    v = g.paso(0.25, entradas: ["forma": [0], "x": [0], "mas": [0], "menos": [1]])
    #expect(v["i"] == 0)
    #expect(g.desconocidos.isEmpty)
}

@Test("un Surface FX y un filtro ISF son efectos; un generador no")
func efectos() throws {
    #expect(try analizarISF(try leerShader("caleidoscopio.fs")).entradaDeEfecto == "inputImage")
    #expect(try analizarISF(try leerShader("rayas.fs")).entradaDeEfecto == nil)
    #expect(try analizarISF("/*{}*/ vec4 fxColorForPixel(vec2 p) { return FX_NORM_PIXEL(p); }").entradaDeEfecto == entradaDelFX)
}

@Test("la cámara llena solo las imágenes camera y cameraMask")
func entradasDeCamara() throws {
    #expect(EntradaDeCamara("camera") == .imagen)
    #expect(EntradaDeCamara("cameraMask") == .silueta)
    #expect(EntradaDeCamara("CAMERAMASK") == .silueta)
    #expect(EntradaDeCamara("inputImage") == nil)
    let con = try analizarISF(#"/*{ "INPUTS": [ { "NAME": "cameraMask", "TYPE": "image" } ] }*/ void main() { gl_FragColor = IMG_NORM_PIXEL(cameraMask, isf_FragNormCoord); }"#)
    #expect(con.usaCamara)
    #expect(con.entradaDeEfecto == nil)
    let sin = try analizarISF(#"/*{ "INPUTS": [ { "NAME": "foto", "TYPE": "image" } ] }*/ void main() { gl_FragColor = vec4(1.0); }"#)
    #expect(!sin.usaCamara)
}
