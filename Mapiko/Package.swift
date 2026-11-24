// swift-tools-version: 6.0
// Paquete de Mapiko. Por ahora solo MapikoCore: Swift puro, sin nada de Apple,
// para que compile y se pruebe en Windows. Los módulos de render, medios, IO y la app
// se agregan cuando haya compilación en la nube para iPad.
import PackageDescription

let package = Package(
    name: "Mapiko",
    products: [
        .library(name: "MapikoCore", targets: ["MapikoCore"]),
    ],
    targets: [
        .target(name: "MapikoCore"),
        .testTarget(name: "MapikoCoreTests", dependencies: ["MapikoCore"]),
    ]
)
