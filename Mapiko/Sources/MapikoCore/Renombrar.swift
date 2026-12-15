import Foundation

// Renombrar un archivo del show (un video, una imagen, un audio, una pintura o el .fs de un shader) sin que nada
// pierda su contenido: en todo lo que lo nombra (las escenas, los cues, las playlists, la timeline, el MIDI) se
// cambia el nombre viejo por el nuevo.
//
// Se recorre lo guardado como JSON y se cambian solo los textos que nombran archivos: el de un contenido o una
// acción ("_0"), la ruta de un efecto ("ruta"), el de una pista ("archivo") y los de una playlist ("lista"). Los
// nombres que pone la persona (de superficies, escenas, cues) no se tocan aunque coincidan.

/// `valor` con el archivo `viejo` cambiado por `nuevo` en todo lo que lo nombra. Si no lo nombra, sale igual.
public func renombrarArchivo<T: Codable>(_ valor: T, de viejo: String, a nuevo: String) -> T {
    // JSONEncoder puede escribir "/" como "\/": se busca de las dos formas antes de recorrer nada.
    guard viejo != nuevo, let datos = try? JSONEncoder().encode(valor) else { return valor }
    let texto = String(decoding: datos, as: UTF8.self)
    guard texto.contains(viejo) || texto.contains(viejo.replacingOccurrences(of: "/", with: "\\/")),
          let arbol = try? JSONSerialization.jsonObject(with: datos, options: [.fragmentsAllowed])
    else { return valor }
    var cambio = false
    func recorrer(_ x: Any, llave: String?) -> Any {
        if let d = x as? [String: Any] {
            var r: [String: Any] = [:]
            for (k, v) in d { r[k] = recorrer(v, llave: k) }
            return r
        }
        if let a = x as? [Any] {
            return a.map { recorrer($0, llave: llave == "lista" ? "lista" : nil) }
        }
        if let s = x as? String, s == viejo, let llave, llavesDeArchivos.contains(llave) {
            cambio = true
            return nuevo
        }
        return x
    }
    let nuevoArbol = recorrer(arbol, llave: nil)
    guard cambio,
          let otra = try? JSONSerialization.data(withJSONObject: nuevoArbol, options: [.fragmentsAllowed]),
          let r = try? JSONDecoder().decode(T.self, from: otra)
    else { return valor }
    return r
}

/// Las llaves cuyos textos nombran archivos.
private let llavesDeArchivos: Set<String> = ["_0", "ruta", "archivo", "lista"]

/// Si `nombre` sirve para un archivo: no vacío, sin "/" ni ":" y sin empezar con punto.
public func nombreDeArchivoValido(_ nombre: String) -> Bool {
    let n = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
    return !n.isEmpty && !n.hasPrefix(".") && !n.contains("/") && !n.contains(":") && !n.contains("\\")
}
