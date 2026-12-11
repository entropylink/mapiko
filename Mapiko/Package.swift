// swift-tools-version: 6.0
// Paquete de Mapiko. Nada de aquí usa Apple, así que todo compila y se prueba en Windows:
// - MapikoCore: geometría, el mapeo y el análisis de shaders ISF. Swift puro.
// - MapikoShaders: lleva el GLSL de un ISF a Metal con glslang (GLSL a SPIR-V) y SPIRV-Cross (SPIR-V a MSL).
// - Glslang y SpirvCross: el código de esas dos librerías de Khronos, copiado tal cual (ver sus LEEME.md).
import PackageDescription

let package = Package(
    name: "Mapiko",
    // glslang usa std::filesystem, que en iOS llega con la 13. La app pide 26.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MapikoCore", targets: ["MapikoCore"]),
        .library(name: "MapikoShaders", targets: ["MapikoShaders"]),
    ],
    targets: [
        .target(name: "MapikoCore"),
        .target(name: "MapikoShaders", dependencies: ["MapikoCore", "Glslang", "SpirvCross"]),
        .target(
            name: "Glslang",
            exclude: ["LICENSE.txt", "LEEME.md"],
            publicHeadersPath: "include",
            cxxSettings: [.headerSearchPath(".")]
        ),
        .target(
            name: "SpirvCross",
            exclude: ["LICENSE", "LEEME.md"],
            publicHeadersPath: "include",
            cxxSettings: [
                .headerSearchPath("include"),
                // Solo los traductores a GLSL y a Metal: HLSL, C++ y la reflexión en JSON no hacen falta.
                .define("SPIRV_CROSS_C_API_GLSL", to: "1"),
                .define("SPIRV_CROSS_C_API_MSL", to: "1"),
            ]
        ),
        .testTarget(name: "MapikoCoreTests", dependencies: ["MapikoCore"]),
        .testTarget(name: "MapikoShadersTests", dependencies: ["MapikoShaders", "MapikoCore"]),
    ],
    cxxLanguageStandard: .cxx17
)
