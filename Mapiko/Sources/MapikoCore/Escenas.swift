// Las escenas: cada una es un mapeo completo (sus superficies, máscaras, shaders y todo). Una está al aire, en el
// proyector, y otra se edita en el iPad; pueden ser la misma o no. Así se prepara la siguiente sin que se vea, y se
// manda al aire con su transición.
import Foundation

public enum TipoDeTransicion: String, CaseIterable, Sendable, Codable {
    /// De golpe.
    case corte
    /// Una se funde en la otra.
    case fundido
    /// La de antes se va a negro y la nueva sale del negro.
    case negro
    /// Un destello blanco a la mitad.
    case destello
    /// La nueva entra empujando a la de antes hacia ese lado.
    case izquierda, derecha, arriba, abajo
}

public struct Transicion: Equatable, Sendable, Codable {
    public var tipo: TipoDeTransicion
    /// Segundos. Un corte no dura.
    public var duracion: Double

    public init(_ tipo: TipoDeTransicion = .fundido, duracion: Double = 1) {
        (self.tipo, self.duracion) = (tipo, duracion)
    }

    /// Qué tanto va, de 0 a 1, `t` segundos después de empezar. `nil` cuando ya terminó.
    public func avance(_ t: Double) -> Double? {
        guard tipo != .corte, duracion > 0, t < duracion else { return nil }
        return min(max(t / duracion, 0), 1)
    }
}

public struct Escena: Identifiable, Equatable, Sendable, Codable {
    public var id: Int
    public var nombre: String
    public var mapeo: Mapeo
    /// Cómo entra al aire.
    public var transicion: Transicion

    public init(id: Int, nombre: String, mapeo: Mapeo, transicion: Transicion = Transicion()) {
        (self.id, self.nombre, self.mapeo, self.transicion) = (id, nombre, mapeo, transicion)
    }
}

public struct Escenas: Equatable, Sendable, Codable {
    public private(set) var lista: [Escena]
    /// La que está en el proyector.
    public var alAire: Int
    /// La que se edita en el iPad.
    public var editada: Int
    private var siguiente: Int

    /// Un proyecto de antes de las escenas: lo que tenía es la primera.
    public init(primera mapeo: Mapeo) {
        lista = [Escena(id: 1, nombre: "Scene 1", mapeo: mapeo)]
        (alAire, editada, siguiente) = (1, 1, 2)
    }

    public func indice(_ id: Int) -> Int? {
        lista.firstIndex { $0.id == id }
    }

    public func escena(_ id: Int) -> Escena? {
        indice(id).map { lista[$0] }
    }

    /// La escena `paso` lugares después de la que está al aire (-1 la de antes), dando la vuelta.
    public func vecinaDelAire(_ paso: Int) -> Int {
        guard let i = indice(alAire) else { return alAire }
        let n = lista.count
        return lista[((i + paso) % n + n) % n].id
    }

    /// El mapeo de una escena, listo para editarse: lo que se le agregue no repite el id de ninguna superficie de
    /// otra escena. Con ids repetidos, un cue, una perilla o un oscilador movía también la superficie de otra.
    public func paraEditar(_ id: Int) -> Mapeo? {
        guard var m = escena(id)?.mapeo else { return nil }
        m.numerar(desde: lista.map(\.mapeo.proximoId).max() ?? 1)
        return m
    }

    /// Guarda el mapeo de una escena (el de la editada vive en el proyecto mientras se edita).
    public mutating func guardar(_ mapeo: Mapeo, en id: Int) {
        if let i = indice(id) { lista[i].mapeo = mapeo }
    }

    /// Una escena vacía del tamaño del lienzo, después de `despues` (o al final). Da su id.
    @discardableResult
    public mutating func agregar(lienzo: Punto, despues: Int? = nil) -> Int {
        insertar(Escena(id: 0, nombre: "", mapeo: Mapeo(lienzo: lienzo)), despues: despues)
    }

    /// Una copia de la escena, justo después de ella. Da su id.
    @discardableResult
    public mutating func clonar(_ id: Int) -> Int? {
        guard let e = escena(id) else { return nil }
        var copia = e
        copia.nombre = e.nombre + " copy"
        return insertar(copia, despues: id, conNombre: false)
    }

    /// No se borra la última. Si se borra la que está al aire o la editada, su lugar lo toma la de al lado.
    public mutating func borrar(_ id: Int) {
        guard lista.count > 1, let i = indice(id) else { return }
        lista.remove(at: i)
        let vecina = lista[min(i, lista.count - 1)].id
        if alAire == id { alAire = vecina }
        if editada == id { editada = vecina }
    }

    /// Un lugar hacia la izquierda (-1) o hacia la derecha (+1).
    public mutating func mover(_ id: Int, _ dir: Int) {
        guard let i = indice(id), lista.indices.contains(i + dir) else { return }
        lista.swapAt(i, i + dir)
    }

    public mutating func renombrar(_ id: Int, _ nombre: String) {
        let n = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        if let i = indice(id), !n.isEmpty { lista[i].nombre = n }
    }

    public mutating func cambiarTransicion(_ id: Int, _ t: Transicion) {
        if let i = indice(id) { lista[i].transicion = t }
    }

    /// Todas las escenas se escalan juntas cuando cambia la resolución del proyector.
    public mutating func escalar(a lienzo: Punto) {
        for i in lista.indices where lista[i].mapeo.lienzo != lienzo { lista[i].mapeo.escalar(a: lienzo) }
    }

    private mutating func insertar(_ e: Escena, despues: Int?, conNombre: Bool = true) -> Int {
        var e = e
        e.id = siguiente
        siguiente += 1
        if conNombre { e.nombre = "Scene \(e.id)" }
        if let d = despues, let i = indice(d) { lista.insert(e, at: i + 1) } else { lista.append(e) }
        return e.id
    }
}
