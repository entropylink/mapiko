// Abrir un .zip (Zip.swift) con uno hecho en Python: una carpeta de Materials con un archivo guardado tal cual,
// otro comprimido, basura de Mac y una ruta que quiere salirse.
import Foundation
import Testing
import MapikoCore

private let zip = Data(base64Encoded: "UEsDBBQAAAAAAAAAIQAAAAAAAAAAAAAAAAAFAAAAUGFjay9QSwMEFAAAAAAAAAAhADGqdOENAAAADQAAAA8AAABQYWNrL1Vuby9Vbm8uZnN2b2lkIG1haW4oKXt9UEsDBBQAAAAIAAAAIQAf4u6YCQAAABgAAAAPAAAAUGFjay9Eb3MvRG9zLmZzy8jPSVTIwCQAUEsDBBQAAAAAAAAAIQCDFtyMAQAAAAEAAAAWAAAAX19NQUNPU1gvUGFjay8uX1Vuby5mc3hQSwMEFAAAAAAAAAAhAIMW3IwBAAAAAQAAAA4AAABQYWNrLy5EU19TdG9yZXhQSwMEFAAAAAAAAAAhAIMW3IwBAAAAAQAAAAwAAAAuLi9mdWVyYS50eHR4UEsBAhQAFAAAAAAAAAAhAAAAAAAAAAAAAAAAAAUAAAAAAAAAAAAAAIABAAAAAFBhY2svUEsBAhQAFAAAAAAAAAAhADGqdOENAAAADQAAAA8AAAAAAAAAAAAAAIABIwAAAFBhY2svVW5vL1Vuby5mc1BLAQIUABQAAAAIAAAAIQAf4u6YCQAAABgAAAAPAAAAAAAAAAAAAACAAV0AAABQYWNrL0Rvcy9Eb3MuZnNQSwECFAAUAAAAAAAAACEAgxbcjAEAAAABAAAAFgAAAAAAAAAAAAAAgAGTAAAAX19NQUNPU1gvUGFjay8uX1Vuby5mc1BLAQIUABQAAAAAAAAAIQCDFtyMAQAAAAEAAAAOAAAAAAAAAAAAAACAAcgAAABQYWNrLy5EU19TdG9yZVBLAQIUABQAAAAAAAAAIQCDFtyMAQAAAAEAAAAMAAAAAAAAAAAAAACAAfUAAAAuLi9mdWVyYS50eHRQSwUGAAAAAAYABgBnAQAAIAEAAAAA")!

@Test("el directorio central dice cada archivo, su método y sus tamaños")
func entradas() throws {
    let e = try leerZip(zip)
    #expect(e.map(\.nombre) == ["Pack/", "Pack/Uno/Uno.fs", "Pack/Dos/Dos.fs", "__MACOSX/Pack/._Uno.fs", "Pack/.DS_Store", "../fuera.txt"])
    #expect(e[1].metodo == 0 && e[1].tamano == 13 && e[1].comprimido == 13)
    #expect(e[2].metodo == 8 && e[2].tamano == 24)
    #expect(String(decoding: zip.subdata(in: e[1].inicio..<(e[1].inicio + e[1].comprimido)), as: UTF8.self) == "void main(){}")
}

@Test("extraer deja solo los archivos de la carpeta, sin basura de Mac ni rutas que se salen")
func extraer() throws {
    let fm = FileManager.default
    let base = fm.temporaryDirectory.appendingPathComponent("mapiko-zip-\(UUID().uuidString)")
    let carpeta = base.appendingPathComponent("dentro")
    defer { try? fm.removeItem(at: base) }
    var pedidos: [(Int, Int)] = []
    let escritos = try extraerZip(zip, en: carpeta, inflar: { datos, tamano in
        pedidos.append((datos.count, tamano))
        return Data("hola hola hola hola hola".utf8)
    })
    #expect(escritos == ["Pack/Uno/Uno.fs", "Pack/Dos/Dos.fs"])
    #expect(pedidos.count == 1 && pedidos[0].1 == 24)
    #expect(try String(contentsOf: carpeta.appendingPathComponent("Pack/Uno/Uno.fs"), encoding: .utf8) == "void main(){}")
    #expect(try String(contentsOf: carpeta.appendingPathComponent("Pack/Dos/Dos.fs"), encoding: .utf8) == "hola hola hola hola hola")
    #expect(!fm.fileExists(atPath: base.appendingPathComponent("fuera.txt").path))
}

@Test("lo que no es zip se dice claro")
func noEsZip() {
    #expect(throws: ErrorISF.self) { try leerZip(Data("hola".utf8)) }
    #expect(throws: ErrorISF.self) { try leerZip(Data(repeating: 0, count: 100)) }
}

@Test("un zip de verdad se lee entero (MAPIKO_ZIP=ruta)")
func zipDeVerdad() throws {
    guard let ruta = ProcessInfo.processInfo.environment["MAPIKO_ZIP"] else { return }
    let e = try leerZip(Data(contentsOf: URL(fileURLWithPath: ruta), options: .alwaysMapped))
    print("zip real: \(e.count) entradas, \(e.filter { $0.nombre.hasSuffix(".fs") }.count) .fs")
    #expect(e.contains { $0.nombre.hasSuffix(".fs") })
}
