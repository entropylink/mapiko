// Pruebas del camino GLSL → SPIR-V → Metal. Corren en Windows: glslang y SPIRV-Cross no usan nada de Apple.
import Testing
import MapikoShaders

private let vertice = """
layout(location = 0) out vec2 isf_FragNormCoord;
void main() {
    vec2 p = vec2(float(gl_VertexIndex & 1) * 2.0 - 1.0, float(gl_VertexIndex >> 1) * 2.0 - 1.0);
    gl_Position = vec4(p, 0.0, 1.0);
    isf_FragNormCoord = p * 0.5 + 0.5;
}
"""

@Test("un fragmento con uniforms sueltos e imágenes llega a MSL, con dónde quedó cada cosa")
func uniformsSueltos() throws {
    let fragmento = """
    layout(location = 0) in vec2 isf_FragNormCoord;
    layout(location = 0) out vec4 isf_FragColor;
    uniform float TIME;
    uniform vec2 RENDERSIZE;
    uniform vec4 color;
    uniform int modo;
    uniform sampler2D imagen;
    void main() {
        vec4 c = texture(imagen, isf_FragNormCoord) * color;
        // GLSL de escritorio: un entero se vuelve decimal solo.
        float k = modo + 1;
        isf_FragColor = c * sin(TIME * k);
    }
    """
    let s = try traducirAMetal(vertice: vertice, fragmento: fragmento)
    #expect(s.fragmento.codigo.contains("#include <metal_stdlib>"))
    #expect(s.fragmento.codigo.contains("fragment"))
    #expect(s.vertice.codigo.contains("vertex"))
    #expect(s.fragmento.buferDeUniformes != nil)
    let d = s.fragmento.desplazamientos
    #expect(Set(d.keys) == ["TIME", "RENDERSIZE", "color", "modo"])
    // std140: cada cosa alineada a su tamaño, vec4 a 16.
    #expect(d.values.allSatisfy { $0 % 4 == 0 })
    #expect(d["color"]! % 16 == 0)
    #expect(s.fragmento.tamanoDeUniformes >= 16 + 8 + 4 + 4)
    #expect(s.fragmento.texturas.keys.contains("imagen"))
    print(s.fragmento.codigo)
}

@Test("un error de GLSL llega con su registro")
func errorDeCompilacion() {
    let fragmento = """
    layout(location = 0) out vec4 isf_FragColor;
    void main() { isf_FragColor = vec4(noExiste); }
    """
    #expect(throws: ErrorDeShader.self) { try traducirAMetal(vertice: vertice, fragmento: fragmento) }
    do {
        _ = try traducirAMetal(vertice: vertice, fragmento: fragmento)
    } catch let e as ErrorDeShader {
        #expect(e.registro.contains("noExiste"))
    } catch {}
}
