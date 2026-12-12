// Abrir un .zip (una carpeta de Materials comprimida) sin librerías: se lee el directorio central, que dice dónde
// empieza cada archivo, cuánto mide comprimido y cuánto mide de verdad. Descomprimir (DEFLATE) lo hace quien
// llama, con `inflar`: en el iPad, el framework Compression de Apple.
import Foundation

public struct EntradaZip: Equatable, Sendable {
    public var nombre: String
    /// 0 guardado tal cual, 8 DEFLATE.
    public var metodo: Int
    public var comprimido: Int
    public var tamano: Int
    /// Dónde empiezan sus datos dentro del .zip.
    public var inicio: Int
    public var esCarpeta: Bool { nombre.hasSuffix("/") }
}

public func leerZip(_ d: Data) throws -> [EntradaZip] {
    // Sin copiar el .zip (puede medir cientos de MB): se lee directo de `d`.
    let o = d.startIndex
    func u16(_ i: Int) -> Int { Int(d[o + i]) | Int(d[o + i + 1]) << 8 }
    func u32(_ i: Int) -> Int { u16(i) | u16(i + 2) << 16 }
    // El final del directorio central está en los últimos 22 bytes más un comentario de hasta 64 KB.
    guard d.count >= 22 else { throw ErrorISF("That isn't a .zip file.") }
    var fin = -1
    for i in stride(from: d.count - 22, through: max(0, d.count - 22 - 65535), by: -1) where u32(i) == 0x0605_4b50 {
        fin = i
        break
    }
    guard fin >= 0 else { throw ErrorISF("That isn't a .zip file.") }
    let cuantas = u16(fin + 10)
    var p = u32(fin + 16)
    guard cuantas != 0xFFFF, p != 0xFFFF_FFFF else {
        throw ErrorISF("That .zip is in ZIP64 format, which Mapiko can't open. Unzip it in Files and import the folder.")
    }
    var r: [EntradaZip] = []
    for _ in 0..<cuantas {
        guard p + 46 <= d.count, u32(p) == 0x0201_4b50 else { throw ErrorISF("That .zip is damaged.") }
        let bandera = u16(p + 8), metodo = u16(p + 10)
        let comprimido = u32(p + 20), tamano = u32(p + 24)
        let largoNombre = u16(p + 28), largoExtra = u16(p + 30), largoComentario = u16(p + 32)
        let local = u32(p + 42)
        guard p + 46 + largoNombre <= d.count, local + 30 <= d.count, u32(local) == 0x0403_4b50 else {
            throw ErrorISF("That .zip is damaged.")
        }
        guard bandera & 1 == 0 else { throw ErrorISF("That .zip has a password. Unzip it in Files and import the folder.") }
        let bytesDelNombre = d[(o + p + 46)..<(o + p + 46 + largoNombre)]
        // UTF-8 si lo dice la bandera 11; los zip de Mac y de Python casi siempre lo son.
        let nombre = String(decoding: bytesDelNombre, as: UTF8.self)
        // El encabezado local puede traer otro extra distinto del central: sus datos empiezan después de los dos.
        let inicio = local + 30 + u16(local + 26) + u16(local + 28)
        guard inicio + comprimido <= d.count else { throw ErrorISF("That .zip is damaged.") }
        r.append(EntradaZip(nombre: nombre, metodo: metodo, comprimido: comprimido, tamano: tamano, inicio: inicio))
        p += 46 + largoNombre + largoExtra + largoComentario
    }
    return r
}

/// Saca los archivos del .zip en `carpeta`. Se salta lo de Mac (__MACOSX, archivos que empiezan con punto) y
/// cualquier ruta que quiera salirse de la carpeta. `inflar(datos, tamaño)` descomprime DEFLATE.
/// `avance(hechos, total)` va diciendo cuántos lleva.
@discardableResult
public func extraerZip(_ d: Data, en carpeta: URL, inflar: (Data, Int) throws -> Data,
                       avance: (Int, Int) -> Void = { _, _ in }) throws -> [String] {
    let fm = FileManager.default
    let entradas = try leerZip(d).filter { e in
        let partes = e.nombre.split(separator: "/")
        return !e.esCarpeta && !partes.isEmpty && !partes.contains("__MACOSX") && !partes.contains("..")
            && !(partes.last?.hasPrefix(".") ?? true) && !e.nombre.hasPrefix("/") && !e.nombre.contains("\\")
    }
    var escritos: [String] = []
    for (n, e) in entradas.enumerated() {
        let datos = d.subdata(in: (d.startIndex + e.inicio)..<(d.startIndex + e.inicio + e.comprimido))
        let contenido: Data
        switch e.metodo {
        case 0: contenido = datos
        case 8: contenido = try inflar(datos, e.tamano)
        default: throw ErrorISF("\(e.nombre) is compressed in a way Mapiko can't open (method \(e.metodo)).")
        }
        guard contenido.count == e.tamano else { throw ErrorISF("\(e.nombre) came out the wrong size: the .zip may be damaged.") }
        let destino = carpeta.appendingPathComponent(e.nombre)
        try fm.createDirectory(at: destino.deletingLastPathComponent(), withIntermediateDirectories: true)
        try contenido.write(to: destino)
        escritos.append(e.nombre)
        avance(n + 1, entradas.count)
    }
    return escritos
}
