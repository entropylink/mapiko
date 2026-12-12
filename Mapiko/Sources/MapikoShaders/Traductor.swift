// Lleva un par de shaders GLSL (vértice y fragmento) a Metal: glslang los compila a SPIR-V con las reglas de
// Vulkan relajadas (así acepta los `uniform` sueltos de ISF y de MadMapper, que junta en un solo búfer) y
// SPIRV-Cross traduce cada etapa a MSL para iOS. También dice dónde quedó cada uniform y cada textura, para
// llenarlos desde Swift.
import Glslang
import SpirvCross

/// Dónde quedó cada cosa en una etapa ya traducida a Metal.
public struct EtapaMetal: Sendable {
    /// El código MSL.
    public var codigo: String
    /// El nombre de la función de entrada en `codigo` (SPIRV-Cross cambia `main` por `main0`).
    public var entrada: String
    /// El índice de búfer de los uniforms, `nil` si la etapa no usa ninguno.
    public var buferDeUniformes: Int?
    /// Tamaño en bytes del búfer de uniforms.
    public var tamanoDeUniformes: Int
    /// Desplazamiento en bytes de cada uniform dentro del búfer.
    public var desplazamientos: [String: Int]
    /// Índice de textura (y de sampler, que es el mismo) de cada imagen.
    public var texturas: [String: Int]
}

public struct ShaderMetal: Sendable {
    public var vertice: EtapaMetal
    public var fragmento: EtapaMetal
}

/// Un error de compilación, con el registro de glslang o de SPIRV-Cross tal cual.
public struct ErrorDeShader: Error, Sendable, CustomStringConvertible {
    public var etapa: String
    public var registro: String
    public var description: String { "\(etapa): \(registro)" }
}

/// glslang necesita inicializarse una vez por proceso.
private let inicio: Void = { _ = glslang_initialize_process() }()

/// Compila los dos shaders juntos (para que sus entradas y salidas queden en las mismas ubicaciones) y traduce
/// cada uno a MSL. `vertice` y `fragmento` son GLSL 4.50 sin `#version`.
public func traducirAMetal(vertice: String, fragmento: String) throws -> ShaderMetal {
    _ = inicio
    let reglas = glslang_messages_t(rawValue: GLSLANG_MSG_SPV_RULES_BIT.rawValue | GLSLANG_MSG_VULKAN_RULES_BIT.rawValue)
    var entradas: [glslang_input_t] = []
    var shaders: [OpaquePointer] = []
    // Las cadenas de C deben vivir mientras glslang las lee.
    let codigos = [vertice, fragmento].map { copiaC("#version 450\n" + $0) }
    defer {
        codigos.forEach { $0.deallocate() }
        shaders.forEach { glslang_shader_delete($0) }
    }
    let programa = glslang_program_create()!
    defer { glslang_program_delete(programa) }
    for (i, etapa) in [GLSLANG_STAGE_VERTEX, GLSLANG_STAGE_FRAGMENT].enumerated() {
        var e = glslang_input_t()
        e.language = GLSLANG_SOURCE_GLSL
        e.stage = etapa
        e.client = GLSLANG_CLIENT_VULKAN
        e.client_version = GLSLANG_TARGET_VULKAN_1_1
        e.target_language = GLSLANG_TARGET_SPV
        e.target_language_version = GLSLANG_TARGET_SPV_1_3
        e.code = UnsafePointer(codigos[i])
        e.default_version = 450
        e.default_profile = GLSLANG_NO_PROFILE
        e.messages = reglas
        e.resource = glslang_default_resource()
        entradas.append(e)
        guard let s = glslang_shader_create(&e) else { throw ErrorDeShader(etapa: nombre(etapa), registro: "glslang failed to start") }
        shaders.append(s)
        glslang_shader_set_options(s, Int32(GLSLANG_SHADER_AUTO_MAP_BINDINGS.rawValue | GLSLANG_SHADER_AUTO_MAP_LOCATIONS.rawValue
                                            | GLSLANG_SHADER_VULKAN_RULES_RELAXED.rawValue))
        glslang_shader_set_default_uniform_block_name(s, "ISF")
        glslang_shader_set_default_uniform_block_set_and_binding(s, 0, 0)
        guard glslang_shader_preprocess(s, &e) != 0, glslang_shader_parse(s, &e) != 0 else {
            throw ErrorDeShader(etapa: nombre(etapa), registro: String(cString: glslang_shader_get_info_log(s)))
        }
        glslang_program_add_shader(programa, s)
    }
    guard glslang_program_link(programa, Int32(reglas.rawValue)) != 0, glslang_program_map_io(programa) != 0 else {
        throw ErrorDeShader(etapa: "enlace", registro: String(cString: glslang_program_get_info_log(programa)))
    }
    func spirv(_ etapa: glslang_stage_t) -> [UInt32] {
        glslang_program_SPIRV_generate(programa, etapa)
        let n = glslang_program_SPIRV_get_size(programa)
        var palabras = [UInt32](repeating: 0, count: n)
        palabras.withUnsafeMutableBufferPointer { glslang_program_SPIRV_get(programa, $0.baseAddress) }
        return palabras
    }
    let v = spirv(GLSLANG_STAGE_VERTEX)
    let f = spirv(GLSLANG_STAGE_FRAGMENT)
    return ShaderMetal(vertice: try aMSL(v, etapa: "vértice", modelo: SpvExecutionModelVertex),
                       fragmento: try aMSL(f, etapa: "fragmento", modelo: SpvExecutionModelFragment))
}

private func copiaC(_ s: String) -> UnsafeMutablePointer<CChar> {
    let bytes = Array(s.utf8CString)
    let p = UnsafeMutablePointer<CChar>.allocate(capacity: bytes.count)
    p.initialize(from: bytes, count: bytes.count)
    return p
}

private func nombre(_ etapa: glslang_stage_t) -> String {
    etapa == GLSLANG_STAGE_VERTEX ? "vértice" : "fragmento"
}

/// SPIR-V a MSL 2.4 para iOS, y lo que hay que saber para llenar sus uniforms y texturas.
private func aMSL(_ palabras: [UInt32], etapa: String, modelo: SpvExecutionModel) throws -> EtapaMetal {
    var ctx: spvc_context?
    guard spvc_context_create(&ctx) == SPVC_SUCCESS, let ctx else { throw ErrorDeShader(etapa: etapa, registro: "SPIRV-Cross failed to start") }
    defer { spvc_context_destroy(ctx) }
    func fallo() -> ErrorDeShader { ErrorDeShader(etapa: etapa, registro: String(cString: spvc_context_get_last_error_string(ctx))) }

    var ir: spvc_parsed_ir?
    var comp: spvc_compiler?
    var opciones: spvc_compiler_options?
    guard palabras.withUnsafeBufferPointer({ spvc_context_parse_spirv(ctx, $0.baseAddress, $0.count, &ir) }) == SPVC_SUCCESS,
          spvc_context_create_compiler(ctx, SPVC_BACKEND_MSL, ir, SPVC_CAPTURE_MODE_TAKE_OWNERSHIP, &comp) == SPVC_SUCCESS,
          let comp, spvc_compiler_create_compiler_options(comp, &opciones) == SPVC_SUCCESS
    else { throw fallo() }
    spvc_compiler_options_set_uint(opciones, SPVC_COMPILER_OPTION_MSL_PLATFORM, UInt32(SPVC_MSL_PLATFORM_IOS.rawValue))
    spvc_compiler_options_set_uint(opciones, SPVC_COMPILER_OPTION_MSL_VERSION, 2 * 10000 + 4 * 100)
    // Metal dibuja la fila de arriba primero y GL la de abajo: volteando el vértice, una textura dibujada por un
    // pase queda con la misma orientación que en GL, que es lo que los shaders ISF esperan al leerla.
    spvc_compiler_options_set_bool(opciones, SPVC_COMPILER_OPTION_FLIP_VERTEX_Y, modelo == SpvExecutionModelVertex ? 1 : 0)
    guard spvc_compiler_install_compiler_options(comp, opciones) == SPVC_SUCCESS else { throw fallo() }

    var codigo: UnsafePointer<CChar>?
    guard spvc_compiler_compile(comp, &codigo) == SPVC_SUCCESS, let codigo else { throw fallo() }

    var recursos: spvc_resources?
    guard spvc_compiler_create_shader_resources(comp, &recursos) == SPVC_SUCCESS else { throw fallo() }
    func lista(_ tipo: spvc_resource_type) -> [spvc_reflected_resource] {
        var p: UnsafePointer<spvc_reflected_resource>?
        var n = 0
        spvc_resources_get_resource_list_for_type(recursos, tipo, &p, &n)
        guard let p else { return [] }
        return Array(UnsafeBufferPointer(start: p, count: n))
    }

    var resultado = EtapaMetal(codigo: String(cString: codigo),
                               entrada: String(cString: spvc_compiler_get_cleansed_entry_point_name(comp, "main", modelo)),
                               buferDeUniformes: nil, tamanoDeUniformes: 0, desplazamientos: [:], texturas: [:])
    if let ub = lista(SPVC_RESOURCE_TYPE_UNIFORM_BUFFER).first {
        let tipo = spvc_compiler_get_type_handle(comp, ub.base_type_id)
        var tam = 0
        spvc_compiler_get_declared_struct_size(comp, tipo, &tam)
        resultado.tamanoDeUniformes = tam
        resultado.buferDeUniformes = lugar(spvc_compiler_msl_get_automatic_resource_binding(comp, ub.id))
        for i in 0..<spvc_type_get_num_member_types(tipo) {
            var desp: UInt32 = 0
            spvc_compiler_type_struct_member_offset(comp, tipo, i, &desp)
            resultado.desplazamientos[String(cString: spvc_compiler_get_member_name(comp, ub.base_type_id, i))] = Int(desp)
        }
    }
    for t in lista(SPVC_RESOURCE_TYPE_SAMPLED_IMAGE) {
        if let l = lugar(spvc_compiler_msl_get_automatic_resource_binding(comp, t.id)) {
            resultado.texturas[String(cString: t.name)] = l
        }
    }
    return resultado
}

/// Lo que esta etapa no usa no recibe lugar en Metal: SPIRV-Cross lo dice con 0xFFFFFFFF. Mandarle ese número a la
/// GPU como índice tronaba la app en el iPad; aquí se vuelve "no hay".
private func lugar(_ n: UInt32) -> Int? {
    n == UInt32.max ? nil : Int(n)
}
