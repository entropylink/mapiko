// Criterio de salida de la Fase 4: al menos el 95% de los Materials de video del repositorio público de MadMapper
// (github.com/madmappersoftware/MadMapper-Materials, carpeta Materials) llegan a Metal. Solo corre si
// MAPIKO_MATERIALES apunta a una copia de ese repositorio. Con MAPIKO_MSL además deja ahí el MSL de cada uno,
// para que CI lo compile con el compilador de Metal de Apple.
import Foundation
import Testing
import MapikoCore
import MapikoShaders

private let raiz = ProcessInfo.processInfo.environment["MAPIKO_MATERIALES"].map { URL(fileURLWithPath: $0) }

@Test("al menos el 95% de los Materials de MadMapper llegan a Metal", .enabled(if: raiz != nil))
func materialesDeMadMapper() throws {
    let raiz = raiz!
    let fm = FileManager.default
    var librerias: [String: String] = [:]
    for f in try fm.contentsOfDirectory(atPath: raiz.appendingPathComponent("Libraries").path) where f.hasSuffix(".glsl") {
        librerias[f] = try String(contentsOf: raiz.appendingPathComponent("Libraries/\(f)"), encoding: .utf8)
    }
    let materiales = raiz.appendingPathComponent("Materials")
    let archivos = (fm.enumerator(atPath: materiales.path)?.compactMap { $0 as? String } ?? [])
        .filter { $0.hasSuffix(".fs") }.sorted()
    let salida = ProcessInfo.processInfo.environment["MAPIKO_MSL"].map { URL(fileURLWithPath: $0) }
    if let salida { try fm.createDirectory(at: salida, withIntermediateDirectories: true) }

    var bien = 0
    var fallas: [(String, String)] = []
    for (n, ruta) in archivos.enumerated() {
        let fs = materiales.appendingPathComponent(ruta)
        let carpeta = fs.deletingLastPathComponent()
        do {
            var incluidos = librerias
            for f in try fm.contentsOfDirectory(atPath: carpeta.path) where f.hasSuffix(".glsl") {
                incluidos[f] = try String(contentsOf: carpeta.appendingPathComponent(f), encoding: .utf8)
            }
            let vsURL = fs.deletingPathExtension().appendingPathExtension("vs")
            let vs = fm.fileExists(atPath: vsURL.path) ? try String(contentsOf: vsURL, encoding: .utf8) : nil
            let isf = try analizarISF(try String(contentsOf: fs, encoding: .utf8))
            let glsl = try traducirISF(isf, vs: vs, incluidos: incluidos, defines: definesDe(isf, valores: valoresPorDefecto(isf.entradas)))
            do {
                let s = try traducirAMetal(vertice: glsl.vertice, fragmento: glsl.fragmento)
                if let salida {
                    try s.vertice.codigo.write(to: salida.appendingPathComponent("\(n).vert.metal"), atomically: true, encoding: .utf8)
                    try s.fragmento.codigo.write(to: salida.appendingPathComponent("\(n).frag.metal"), atomically: true, encoding: .utf8)
                }
                bien += 1
            } catch let e as ErrorDeShader {
                let archivos = e.etapa == "vértice" ? glsl.archivosVertice : glsl.archivosFragmento
                throw ErrorISF("\(e.etapa): \(explicarError(e.registro, archivos: archivos))")
            }
        } catch {
            let primera = "\(error)".split(separator: "\n").prefix(3).joined(separator: " | ")
            fallas.append((ruta, primera))
        }
    }
    let total = archivos.count
    let porcentaje = Double(bien) / Double(max(total, 1)) * 100
    var reporte = "\(bien) de \(total) Materials llegan a Metal (\(String(format: "%.1f", porcentaje))%)\n\n"
    for (r, e) in fallas { reporte += "\(r)\n    \(e)\n" }
    print(reporte)
    if let destino = ProcessInfo.processInfo.environment["MAPIKO_REPORTE"] {
        try reporte.write(toFile: destino, atomically: true, encoding: .utf8)
    }
    #expect(total >= 600)
    #expect(porcentaje >= 95)
}
