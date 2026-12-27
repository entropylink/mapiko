// Create a Shader with Claude: se describe con palabras ("convierte los libros en un arcade de pixel art con un
// espiral naranja y azul") y Claude escribe un shader ISF a la medida de lo elegido. Si las superficies son piezas de
// One Picture (Every Piece), Claude recibe dónde cae cada pieza dentro de la imagen, para pensar en ellas.
//
// Antes de ponerlo, el iPad lo compila con el mismo compilador que los demás shaders; si no compila, Claude recibe
// el error y lo corrige (hasta tres intentos). El shader queda en My Shaders, como uno importado.
//
// La llave de la API la escribe quien usa la app; se guarda en el llavero del iPad y solo viaja a Anthropic.
import Foundation
import MapikoCore
import Observation
import Security
import SwiftUI

/// La llave de la API de Claude, en el llavero del iPad.
nonisolated enum LlaveDeClaude {
    private static var consulta: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "mx.entropy.mapiko.claude",
         kSecAttrAccount as String: "api-key"]
    }

    static func leer() -> String? {
        var q = consulta
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var r: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess, let d = r as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    static func guardar(_ llave: String) {
        SecItemDelete(consulta as CFDictionary)
        var q = consulta
        q[kSecValueData as String] = Data(llave.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }

    static func borrar() {
        SecItemDelete(consulta as CFDictionary)
    }
}

/// Lo que respondió mal la API, ya en palabras para el panel.
nonisolated private struct ErrorDeClaude: Error {
    let texto: String
}

@Observable
final class ShaderConClaude {
    static let compartido = ShaderConClaude()

    private(set) var trabajando = false
    private(set) var mensaje = ""
    private(set) var tieneLlave = LlaveDeClaude.leer() != nil

    private static let modelo = "claude-opus-5-5"
    private static let intentos = 3

    private init() {}

    func guardarLlave(_ llave: String) {
        let limpia = llave.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpia.isEmpty else { return }
        LlaveDeClaude.guardar(limpia)
        tieneLlave = LlaveDeClaude.leer() != nil
        mensaje = tieneLlave ? "" : "Couldn't save the key in the Keychain."
    }

    func olvidarLlave() {
        LlaveDeClaude.borrar()
        tieneLlave = false
    }

    /// Qué va a recibir el shader, para el pie de la hoja.
    func destino() -> String {
        let p = Proyecto.compartido
        let ids = p.idsElegidos
        guard let primera = ids.first.flatMap({ p.mapeo.capa($0) }) else { return "Select the surfaces first." }
        if let g = primera.zonaUnida, p.mapeo.zonasUnidas()[g] != nil {
            let n = p.mapeo.capas.filter { $0.zonaUnida == g && $0.superficie.forma != .mascara }.count
            return "Goes on the selected surfaces, as one picture across \(n) pieces."
        }
        let vinculadas = p.mapeo.vinculadas(primera.id).count
        if ids.count == 1, vinculadas > 1 { return "Goes on \(primera.nombre) and the \(vinculadas - 1) linked with it." }
        return ids.count == 1 ? "Goes on \(primera.nombre)." : "Goes on the \(ids.count) selected surfaces."
    }

    func crear(_ idea: String) async {
        let idea = idea.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trabajando, !idea.isEmpty else { return }
        let p = Proyecto.compartido
        let ids = p.idsElegidos
        guard !ids.isEmpty else {
            mensaje = "Select the surfaces first."
            return
        }
        guard let llave = LlaveDeClaude.leer() else {
            tieneLlave = false
            mensaje = "Enter your Claude API key first."
            return
        }
        guard let motor = Motor.compartido else { return }
        let donde = p.paraDonde
        trabajando = true
        defer { trabajando = false }
        let contexto = Self.contexto(p.mapeo, ids)
        var pedido = "Idea: \(idea)\n\n\(contexto)"
        var ultimoError = ""
        var listo: (nombre: String, fs: String)?
        for intento in 0..<Self.intentos {
            mensaje = intento == 0 ? "Sending it to Claude…" : "It didn't compile. Claude is fixing it (try \(intento + 1) of \(Self.intentos))…"
            let texto: String
            do {
                texto = try await pedir(pedido, llave: llave, arreglando: intento > 0)
            } catch let e as ErrorDeClaude {
                mensaje = e.texto
                return
            } catch {
                mensaje = "Couldn't reach Claude: \(error.localizedDescription)"
                return
            }
            guard let (nombre, fs) = Self.separar(texto) else {
                ultimoError = "The answer had no shader code block."
                pedido = Self.arreglo(idea: idea, contexto: contexto, codigo: texto, error: ultimoError)
                continue
            }
            mensaje = "Compiling it on the iPad…"
            if let error = await motor.isf.probar(fs) {
                ultimoError = error
                pedido = Self.arreglo(idea: idea, contexto: contexto, codigo: fs, error: error)
                continue
            }
            listo = (nombre, fs)
            break
        }
        guard let listo else {
            mensaje = "Claude's shader still didn't compile after \(Self.intentos) tries (\(ultimoError)). Try again, or describe it differently."
            return
        }
        // A My Shaders y a las superficies que estaban elegidas al pedirlo, aunque se haya elegido otra mientras.
        let existentes = Set((p.biblioteca.map(\.nombre) + p.shaders.map(\.nombre)).map { $0.lowercased() })
        var nombre = listo.nombre
        var otro = 2
        while existentes.contains(nombre.lowercased()) {
            nombre = "\(listo.nombre) \(otro)"
            otro += 1
        }
        let carpeta = URL.temporaryDirectory.appending(path: "Claude-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: carpeta) }
        do {
            try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
            let archivo = carpeta.appending(path: "\(nombre).fs")
            try listo.fs.write(to: archivo, atomically: true, encoding: .utf8)
            guard try await p.importar([archivo], a: donde) else {
                mensaje = "\(nombre) is ready in My Shaders. It wasn't put on because the scene changed or the show is running."
                Bitacora.compartido.anotar("Claude made the shader \(nombre).")
                return
            }
        } catch {
            mensaje = "Couldn't save the shader: \(error.localizedDescription)"
            return
        }
        mensaje = "\(nombre) is on. It's also in My Shaders, to use it again."
        Bitacora.compartido.anotar("Claude made the shader \(nombre).")
    }

    /// Le manda el pedido a Claude y junta lo que escribe, en vivo (con streaming: un shader largo tarda).
    private func pedir(_ pedido: String, llave: String, arreglando: Bool) async throws -> String {
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        req.httpMethod = "POST"
        req.timeoutInterval = 300
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue(llave, forHTTPHeaderField: "x-api-key")
        req.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        // Si el modelo declina por sus filtros de seguridad, el servidor reintenta con otro sin otra llamada.
        req.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        let cuerpo: [String: Any] = [
            "model": Self.modelo,
            "max_tokens": 32000,
            "stream": true,
            "thinking": ["type": "adaptive"],
            "output_config": ["effort": "medium"],
            "fallbacks": "default",
            "system": Self.instrucciones,
            "messages": [["role": "user", "content": pedido]],
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: cuerpo)
        let (bytes, respuesta) = try await URLSession.shared.bytes(for: req)
        let estado = (respuesta as? HTTPURLResponse)?.statusCode ?? 0
        if estado != 200 {
            var texto = ""
            for try await l in bytes.lines { texto += l }
            let detalle = ((try? JSONSerialization.jsonObject(with: Data(texto.utf8))) as? [String: Any])
                .flatMap { $0["error"] as? [String: Any] }?["message"] as? String ?? "HTTP \(estado)"
            switch estado {
            case 401: throw ErrorDeClaude(texto: "The Claude API key isn't valid. Forget it and enter it again.")
            case 429, 529: throw ErrorDeClaude(texto: "Claude is busy right now. Try again in a minute. (\(detalle))")
            default: throw ErrorDeClaude(texto: "Claude didn't take it: \(detalle)")
            }
        }
        var texto = ""
        var parada: String?
        for try await linea in bytes.lines {
            guard linea.hasPrefix("data:"),
                  let d = (try? JSONSerialization.jsonObject(with: Data(linea.dropFirst(5).utf8))) as? [String: Any],
                  let tipo = d["type"] as? String else { continue }
            switch tipo {
            case "content_block_start":
                if (d["content_block"] as? [String: Any])?["type"] as? String == "thinking" {
                    mensaje = arreglando ? "Claude is reading the error…" : "Claude is thinking about it…"
                }
            case "content_block_delta":
                if let delta = d["delta"] as? [String: Any], delta["type"] as? String == "text_delta",
                   let t = delta["text"] as? String {
                    texto += t
                    mensaje = "Claude is writing the shader (\(texto.count) characters)…"
                }
            case "message_delta":
                parada = (d["delta"] as? [String: Any])?["stop_reason"] as? String
            case "error":
                let m = (d["error"] as? [String: Any])?["message"] as? String ?? "unknown error"
                throw ErrorDeClaude(texto: "Claude stopped: \(m)")
            default:
                break
            }
        }
        if parada == "refusal" {
            throw ErrorDeClaude(texto: "Claude declined this one. Describe it differently and try again.")
        }
        return texto
    }

    /// El nombre y el .fs de la respuesta: la línea "NAME: …" y el primer bloque de código.
    private static func separar(_ texto: String) -> (String, String)? {
        let lineas = texto.components(separatedBy: "\n")
        guard let abre = lineas.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("```") }),
              let cierra = lineas[(abre + 1)...].firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("```") })
        else { return nil }
        let fs = lineas[(abre + 1)..<cierra].joined(separator: "\n")
        guard fs.contains("/*"), fs.contains("main") else { return nil }
        let crudo = lineas.first { $0.uppercased().hasPrefix("NAME:") }.map { String($0.dropFirst(5)) } ?? ""
        let permitido = crudo.filter { $0.isLetter || $0.isNumber || $0 == " " || $0 == "-" }
        let nombre = String(permitido.trimmingCharacters(in: .whitespaces).prefix(40))
        return (nombre.isEmpty ? "Claude Shader" : nombre, fs)
    }

    private static func arreglo(idea: String, contexto: String, codigo: String, error: String) -> String {
        """
        Idea: \(idea)

        \(contexto)

        This shader was written for that idea but failed in Mapiko with this error:
        \(error)

        The shader:
        ```glsl
        \(codigo)
        ```

        Fix it. Return the corrected complete shader in the required format.
        """
    }

    /// Lo que Claude necesita saber de dónde va: el tamaño y, con One Picture, dónde cae cada pieza.
    static func contexto(_ m: Mapeo, _ ids: [Int]) -> String {
        let capas = ids.compactMap { m.capa($0) }.filter { $0.superficie.forma != .mascara }
        guard let primera = capas.first else { return "" }
        func numero(_ x: Double) -> String { String(format: "%.3f", x) }
        if let g = primera.zonaUnida, let z = m.zonasUnidas()[g] {
            let tam = z.max - z.min
            let piezas = m.capas.filter { $0.zonaUnida == g && !$0.oculta && $0.superficie.forma != .mascara }
            let cajas: [(x: Double, y: Double, w: Double, h: Double)] = piezas.map { c in
                let (a, b) = (c.superficie.pts.reduce(Punto(.infinity, .infinity)) { pointwiseMin($0, $1) },
                              c.superficie.pts.reduce(Punto(-.infinity, -.infinity)) { pointwiseMax($0, $1) })
                // En las coordenadas del shader: de 0 a 1, con y hacia arriba.
                return ((a.x - z.min.x) / tam.x, 1 - (b.y - z.min.y) / tam.y, (b.x - a.x) / tam.x, (b.y - a.y) / tam.y)
            }
            let anchos = cajas.map(\.w).sorted(), altos = cajas.map(\.h).sorted()
            let acostadas = cajas.filter { $0.w * tam.x > $0.h * tam.y * 1.5 }.count
            let paradas = cajas.filter { $0.h * tam.y > $0.w * tam.x * 1.5 }.count
            let forma = acostadas > cajas.count / 2 ? "mostly horizontal strips (like stacked book spines)"
                : paradas > cajas.count / 2 ? "mostly vertical strips (like standing book spines)" : "mostly blocks"
            let lista = cajas.prefix(300).map { "\(numero($0.x)) \(numero($0.y)) \(numero($0.w)) \(numero($0.h))" }
            return """
            Where it goes: one picture of \(Int(tam.x)) × \(Int(tam.y)) projector pixels (aspect \(numero(tam.x / tam.y))), \
            drawn once, spread across \(piezas.count) separate physical pieces that were mapped one by one. Only the parts \
            of the picture that fall on a piece are projected; between pieces is dark wall. The pieces are \(forma); a \
            typical one measures \(numero(anchos[anchos.count / 2])) × \(numero(altos[altos.count / 2])) of the picture.
            Every piece as x y width height in isf_FragNormCoord units (0 to 1, origin bottom-left)\
            \(cajas.count > 300 ? ", the first 300 of \(cajas.count)" : ""):
            \(lista.joined(separator: "\n"))
            """
        }
        let n = primera.superficie.tamanoNatural
        let cuantas = capas.count == 1 ? "one surface" : "each of \(capas.count) surfaces (each shows the whole shader)"
        return "Where it goes: \(cuantas) of about \(Int(n.x)) × \(Int(n.y)) projector pixels (aspect \(numero(n.x / max(n.y, 1))))."
    }

    private static let instrucciones = """
    You write shaders for Mapiko, an iPad projection-mapping app used in live shows. A projector throws your shader \
    onto real objects (walls, book spines, boxes, stages), so black means no light and bright, saturated color reads \
    best.

    Format: ISF 2.0 (Interactive Shader Format). A /*{ ... }*/ JSON header, then a GLSL fragment shader. Mapiko turns \
    it into GLSL 4.50 and then Metal, so write plain GLSL that would compile under #version 450 once these are \
    defined: gl_FragColor (write the final color), isf_FragNormCoord (vec2, 0 to 1, origin bottom-left), RENDERSIZE \
    (vec2, pixels), TIME, TIMEDELTA (float seconds), FRAMEINDEX (int), IMG_NORM_PIXEL(image, uv), IMG_PIXEL(image, \
    pixelCoord), IMG_SIZE(image). Declare every input in the header; never declare uniforms yourself. Don't #include \
    anything and don't use IMPORTED files.

    Inputs (the performer gets a slider or button for each): "float" with DEFAULT, MIN, MAX; "bool"; "long" with \
    VALUES and LABELS; "color" (vec4); "point2D"; "event" (a button that is true for one frame; also mappable to a \
    MIDI pad). Give 3 to 8 inputs that matter for a show (speed, scale, colors, intensity), with clear LABELs.
    Music: a float input named exactly kick, snare, hats, bass, melody or level (MIN 0, MAX 1, DEFAULT 0) is driven \
    live by that part of the music, as a 0-to-1 envelope that jumps on each hit and decays. Use them whenever the \
    idea involves music or rhythm, and make the shader look good when they are all 0.
    Camera: an "image" input named camera is the live camera; one named cameraMask is white where a person is and \
    black elsewhere (both upright in isf_FragNormCoord). Use them only if the idea involves people or movement.
    State and games: PASSES with a TARGET keep their texture from frame to frame (float precision), so a pass can \
    read its own previous frame with IMG_NORM_PIXEL(targetName, uv) to hold positions, scores or trails; the last \
    pass is what shows. Use "event" and "point2D" inputs as game controls.

    Performance: it runs every frame at up to 1920 × 1080 on an iPad Air (M1) next to other layers. Keep loops \
    under about 64 iterations and avoid raymarching; prefer cheap 2D math.

    Answer in exactly this format and nothing else:
    NAME: <a 2-to-4-word title>
    ```glsl
    <the complete .fs file>
    ```
    """
}

/// La hoja: la idea en palabras, la llave si falta, y cómo va.
struct HojaDeShaderConClaude: View {
    @Environment(\.dismiss) private var cerrar
    private var claude = ShaderConClaude.compartido
    @State private var idea = ""
    @State private var llave = ""

    var body: some View {
        NavigationStack {
            List {
                if !claude.tieneLlave {
                    Section {
                        SecureField("sk-ant-…", text: $llave)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Save the Key") {
                            claude.guardarLlave(llave)
                            llave = ""
                        }
                        .disabled(llave.trimmingCharacters(in: .whitespaces).isEmpty)
                    } header: {
                        Text("Claude API Key")
                    } footer: {
                        Text("Get one at console.anthropic.com, in API Keys. It stays in this iPad's Keychain and only goes to Anthropic. Each shader costs a few cents.")
                    }
                }
                Section {
                    TextField("Turn the books into an 8-bit arcade: each spine a pixel, with a spiral of orange and blue that grows with the kick.",
                              text: $idea, axis: .vertical)
                        .lineLimit(4...10)
                    Button {
                        Task { await claude.crear(idea) }
                    } label: {
                        Label("Create the Shader", systemImage: "sparkles")
                            .font(.headline)
                    }
                    .disabled(claude.trabajando || !claude.tieneLlave || idea.trimmingCharacters(in: .whitespaces).isEmpty)
                } header: {
                    Text("Describe It")
                } footer: {
                    Text(claude.destino() + " The iPad compiles it before putting it on; if it fails, Claude fixes it.")
                }
                if claude.trabajando || !claude.mensaje.isEmpty {
                    Section {
                        if claude.trabajando { ProgressView() }
                        Text(claude.mensaje)
                    }
                }
                if claude.tieneLlave {
                    Section {
                        Button("Forget the API Key", role: .destructive) { claude.olvidarLlave() }
                            .disabled(claude.trabajando)
                    }
                }
            }
            .listaDeMapiko()
            .navigationTitle("Create with Claude")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { cerrar() }
                }
            }
        }
    }
}
