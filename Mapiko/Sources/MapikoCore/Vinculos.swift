// Superficies vinculadas: varias que muestran lo mismo, sincronizadas. Comparten el contenido, los valores, los
// efectos, los sonidos y los colores; lo que se le cambie a una les cambia a todas, venga del panel, de MIDI, de un
// oscilador o de la timeline. La app dibuja su shader una sola vez para todas, así que llevan el mismo reloj.
// Cada una conserva lo suyo: su forma, su opacidad, su mezcla, su recorte y cómo entra el contenido (Fit).

extension CapaDeMapeo {
    /// La imagen que se extiende sobre varias (One Picture): la de sus vinculadas o la de su grupo. `nil` si no está unida.
    public var zonaUnida: String? {
        guard unida else { return nil }
        return vinculo.map { "\u{1F}vinculo \($0)" } ?? grupo
    }

    /// Con quién comparte lo que dibuja su shader: sus vinculadas o, con One Picture en un grupo, las que tienen el
    /// mismo shader. `nil` si es solo suyo.
    public var dibujoCompartido: String? {
        if let vinculo { return "vinculo \(vinculo)" }
        if case .shader(let ruta) = contenido, let zonaUnida { return "\(zonaUnida)\u{1F}\(ruta)" }
        return nil
    }

    /// Lo que comparten las vinculadas, sin los diccionarios de sus controles.
    private struct Compartido: Equatable {
        var contenido: Contenido
        var efectos: [EfectoDeCapa]
        var unida: Bool
        var matiz: Double
        var colorConAudio: Senal?
        var giroConAudio: Double
        var tenido: Double
        var colorDeTinte: [Double]
        var video: AjustesDeVideo?
        var ahorro: Ahorro?
    }

    private var compartido: Compartido {
        Compartido(contenido: contenido, efectos: efectos, unida: unida, matiz: matiz, colorConAudio: colorConAudio,
                   giroConAudio: giroConAudio, tenido: tenido, colorDeTinte: colorDeTinte, video: video, ahorro: ahorro)
    }

    func seVeIgual(a o: CapaDeMapeo) -> Bool {
        compartido == o.compartido && parametros == o.parametros && parametrosDelEfecto == o.parametrosDelEfecto
            && enlacesDeAudio == o.enlacesDeAudio && enlacesDeAudioDelEfecto == o.enlacesDeAudioDelEfecto
            && respuestas == o.respuestas && respuestasDelEfecto == o.respuestasDelEfecto
    }

    mutating func verseIgual(a o: CapaDeMapeo) {
        (contenido, efectos, unida, video, ahorro) = (o.contenido, o.efectos, o.unida, o.video, o.ahorro)
        (matiz, colorConAudio, giroConAudio) = (o.matiz, o.colorConAudio, o.giroConAudio)
        (tenido, colorDeTinte) = (o.tenido, o.colorDeTinte)
        (parametros, parametrosDelEfecto) = (o.parametros, o.parametrosDelEfecto)
        (enlacesDeAudio, enlacesDeAudioDelEfecto) = (o.enlacesDeAudio, o.enlacesDeAudioDelEfecto)
        (respuestas, respuestasDelEfecto) = (o.respuestas, o.respuestasDelEfecto)
    }

    /// Repite en esta lo que cambió en otra, de `a` a `b`, y nada más: dos controles movidos a la vez en dos
    /// vinculadas distintas quedan los dos.
    fileprivate mutating func repetir(de a: CapaDeMapeo, a b: CapaDeMapeo) {
        func uno<T: Equatable>(_ k: WritableKeyPath<CapaDeMapeo, T>, _ c: inout CapaDeMapeo) {
            if a[keyPath: k] != b[keyPath: k] { c[keyPath: k] = b[keyPath: k] }
        }
        func varios<T: Equatable>(_ k: WritableKeyPath<CapaDeMapeo, [String: T]>, _ c: inout CapaDeMapeo) {
            let (va, vb) = (a[keyPath: k], b[keyPath: k])
            guard va != vb else { return }
            for n in Set(va.keys).union(vb.keys) where va[n] != vb[n] { c[keyPath: k][n] = vb[n] }
        }
        uno(\.contenido, &self)
        uno(\.efectos, &self)
        uno(\.unida, &self)
        uno(\.matiz, &self)
        uno(\.colorConAudio, &self)
        uno(\.giroConAudio, &self)
        uno(\.tenido, &self)
        uno(\.colorDeTinte, &self)
        uno(\.video, &self)
        uno(\.ahorro, &self)
        varios(\.parametros, &self)
        varios(\.parametrosDelEfecto, &self)
        varios(\.enlacesDeAudio, &self)
        varios(\.enlacesDeAudioDelEfecto, &self)
        varios(\.respuestas, &self)
        varios(\.respuestasDelEfecto, &self)
    }
}

extension Mapeo {
    public var hayVinculos: Bool { capas.contains { $0.vinculo != nil } }

    /// Las vinculadas con esta, con ella, de abajo hacia arriba. Solo ella si no está vinculada.
    public func vinculadas(_ id: Int) -> [Int] {
        guard let c = capa(id) else { return [] }
        guard let v = c.vinculo else { return [id] }
        return capas.filter { $0.vinculo == v }.map(\.id)
    }

    /// Pone lo de `fuente` en todas las de `ids` y las deja vinculadas. Con `unida`, una sola imagen se extiende
    /// sobre todas (One Picture); sin eso, cada una la muestra completa. Las que estaban vinculadas con `fuente` y ya
    /// no vienen en `ids` se sueltan. Las máscaras no llevan contenido y se saltan. Devuelve si quedaron vinculadas.
    @discardableResult
    public mutating func vincular(_ ids: Set<Int>, con fuente: Int, unida: Bool) -> Bool {
        guard let f = capa(fuente), f.superficie.forma != .mascara else { return false }
        let todas = Set(capas.filter { (ids.contains($0.id) || $0.id == fuente) && $0.superficie.forma != .mascara }.map(\.id))
        guard todas.count > 1 else { return false }
        let v = f.vinculo ?? nuevoVinculo()
        for i in capas.indices {
            if todas.contains(capas[i].id) {
                capas[i].verseIgual(a: f)
                (capas[i].opacidad, capas[i].mezcla, capas[i].invertida) = (f.opacidad, f.mezcla, f.invertida)
                (capas[i].acomodo, capas[i].recorte) = (f.acomodo, f.recorte)
                (capas[i].vinculo, capas[i].unida) = (v, unida)
            } else if capas[i].vinculo == v {
                soltar(i)
            }
        }
        soltarSolas()
        return true
    }

    /// Las suelta: siguen mostrando lo mismo, pero cada una ya va por su cuenta.
    public mutating func desvincular(_ ids: Set<Int>) {
        for i in capas.indices where ids.contains(capas[i].id) && capas[i].vinculo != nil { soltar(i) }
        soltarSolas()
    }

    /// Lo que haya cambiado desde `antes` en una vinculada pasa a las demás. Se llama después de cada cambio, y en
    /// cada cuadro con lo que mueven los osciladores y la timeline. Las copias de un fundido (id negativo) no cuentan.
    public mutating func igualarVinculadas(desde antes: Mapeo) {
        guard hayVinculos else { return }
        let grupos = Dictionary(grouping: capas.indices.filter { capas[$0].vinculo != nil && capas[$0].id >= 0 }) { capas[$0].vinculo }
        for indices in grupos.values {
            guard let primera = indices.first,
                  indices.contains(where: { !capas[$0].seVeIgual(a: capas[primera]) }) else { continue }
            let cambios = indices.compactMap { i -> (CapaDeMapeo, CapaDeMapeo)? in
                guard let a = antes.capa(capas[i].id), a.vinculo == capas[i].vinculo, !a.seVeIgual(a: capas[i]) else { return nil }
                return (a, capas[i])
            }
            guard !cambios.isEmpty else { continue }
            var modelo = capas[primera]
            // Al revés, para que gane la primera si dos cambiaron lo mismo.
            for (a, b) in cambios.reversed() { modelo.repetir(de: a, a: b) }
            for i in indices { capas[i].verseIgual(a: modelo) }
        }
    }

    /// Un cue de antes de los vínculos trae lo de cada superficie por su lado: si ya no se ven iguales, se sueltan.
    mutating func soltarDesiguales() {
        for (_, indices) in Dictionary(grouping: capas.indices.filter({ capas[$0].vinculo != nil }), by: { capas[$0].vinculo }) {
            guard let primera = indices.first, indices.contains(where: { !capas[$0].seVeIgual(a: capas[primera]) }) else { continue }
            for i in indices { soltar(i) }
        }
    }

    private mutating func soltar(_ i: Int) {
        (capas[i].vinculo, capas[i].unida) = (nil, false)
    }

    /// Una vinculada con nadie ya no está vinculada.
    mutating func soltarSolas() {
        let cuantas = Dictionary(capas.compactMap { c in c.vinculo.map { ($0, 1) } }, uniquingKeysWith: +)
        for i in capas.indices { if let v = capas[i].vinculo, cuantas[v] == 1 { soltar(i) } }
    }
}
