// La bitácora: un archivo de texto por día en Archivos > En mi iPad > Mapiko > Bitácora. Mapiko anota solo lo
// que hace falta para las pruebas de la Fase 6 y para revisar un evento después: el proyector (y cuánto tardó
// el primer cuadro), los cuadros perdidos, el calor, la memoria, cada cue, los cierres inesperados y un
// resumen de salud cada 10 minutos. Durante un evento se anota también a mano.
import Foundation
import Observation
import QuartzCore
import UIKit
import os

@Observable
final class Bitacora {
    static let compartido = Bitacora()

    static var carpeta: URL { URL.documentsDirectory.appending(path: "Bitácora", directoryHint: .isDirectory) }
    /// Existe mientras la app está al frente: si al abrir sigue ahí, la vez anterior se cerró sola.
    private static var marca: URL { carpeta.appending(path: ".abierta") }

    /// Las últimas líneas, para el panel.
    private(set) var ultimas: [String] = []
    /// Cuándo arrancó la app, para medir cuánto tarda el show en volver al proyector.
    let inicio = CACurrentMediaTime()

    private static let hora: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    private static let dia: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private init() {}

    /// Al abrir la app.
    func abrir() {
        try? FileManager.default.createDirectory(at: Self.carpeta, withIntermediateDirectories: true)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        anotar("Se abrió Mapiko \(version) en iPadOS \(UIDevice.current.systemVersion).")
        if FileManager.default.fileExists(atPath: Self.marca.path(percentEncoded: false)) {
            anotar("La vez anterior la app se cerró sola estando al frente: tronó, o iOS la cerró por falta de memoria.")
        }
        alFrente(true)
        // El resumen de salud, cada 10 minutos.
        Task { [self] in
            while true {
                try? await Task.sleep(for: .seconds(600))
                anotar(salud())
            }
        }
    }

    /// Al pasar a segundo plano se quita la marca: que iOS cierre la app ahí no es una falla.
    func alFrente(_ si: Bool) {
        if si {
            FileManager.default.createFile(atPath: Self.marca.path(percentEncoded: false), contents: nil)
        } else {
            try? FileManager.default.removeItem(at: Self.marca)
            anotar("La app pasó a segundo plano.")
        }
    }

    func anotar(_ texto: String) {
        let ahora = Date()
        let linea = "\(Self.hora.string(from: ahora))  \(texto)"
        ultimas = Array((ultimas + [linea]).suffix(6))
        let archivo = Self.carpeta.appending(path: Self.dia.string(from: ahora) + ".txt")
        let datos = Data((linea + "\n").utf8)
        do {
            if let h = try? FileHandle(forWritingTo: archivo) {
                defer { try? h.close() }
                try h.seekToEnd()
                try h.write(contentsOf: datos)
            } else {
                try datos.write(to: archivo)
            }
        } catch {
            // Sin espacio, la bitácora es lo primero que se pierde; el show sigue.
            Logger(subsystem: "mx.entropy.mapiko", category: "bitacora").error("no se pudo anotar: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Una línea con cómo va todo: cuadros, calor, memoria, espacio y en qué cue va el show.
    func salud() -> String {
        let m = Medidor.compartido
        let p = Proyecto.compartido
        let cue = p.show.actual.flatMap { a in p.show.cues.first { $0.id == a }?.nombre } ?? "ninguno"
        let proyector = EstadoSalida.compartido.info == nil ? "sin proyector" : "\(m.fps) fps, \(m.perdidos) perdidos y \(m.pausas) pausas desde \(Self.hora.string(from: m.desde))"
        return "Salud: \(proyector); calor \(Vigilante.nombre(Vigilante.compartido.termico)); memoria libre \(Self.megas(Int64(os_proc_available_memory()))); espacio libre \(Self.espacioLibre().map(Self.megas) ?? "?"); cue \(cue)."
    }

    /// Bytes libres en el iPad para lo importante (lo que la app puede guardar).
    static func espacioLibre() -> Int64? {
        try? URL.documentsDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage
    }

    static func megas(_ bytes: Int64) -> String {
        bytes >= 1 << 30 ? String(format: "%.1f GB", Double(bytes) / Double(1 << 30)) : "\(bytes >> 20) MB"
    }
}
