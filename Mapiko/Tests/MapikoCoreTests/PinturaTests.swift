// Pruebas de Live Paint: los pinceles se mueven como deben y lo guardado se vuelve a abrir igual.
import Foundation
import Testing
@testable import MapikoCore

/// Una "n" como la de los videos, en unidades del lienzo.
private func ene() -> [Punto] {
    var r: [Punto] = []
    for i in 0...40 { r.append(Punto(0.5, 0.7 - 0.3 * Double(i) / 40)) }
    for i in 0...60 {
        let a = Double.pi - Double.pi * Double(i) / 60
        r.append(Punto(0.6 + 0.1 * cos(a), 0.4 - 0.1 * sin(a)))
    }
    for i in 0...40 { r.append(Punto(0.7, 0.4 + 0.3 * Double(i) / 40)) }
    return r
}

private func trazo(_ p: Pincel, _ m: Movimiento? = nil) -> Trazo {
    Trazo(pincel: p, puntos: ene(), color: [1, 1, 1, 1], grosor: 0.012, movimiento: m, semilla: 42)
}

/// Todos los puntos de lo que se pinta, para comparar dos instantes.
private func puntos(_ t: TrazoPintado) -> [Punto] {
    t.primitivas.flatMap { p -> [Punto] in
        switch p {
        case .linea(let q, _, _), .poligono(let q, _), .circulos(let q, _, _): q
        }
    }
}

@Test("cada pincel pinta algo y el mismo instante se ve igual dos veces")
func pincelesPintan() {
    for p in Pincel.allCases {
        let a = primitivas(de: trazo(p), en: 1.234)
        #expect(!a.primitivas.isEmpty, "\(p)")
        #expect(a == primitivas(de: trazo(p), en: 1.234), "\(p)")
        #expect(a.borra == (p == .goma))
    }
}

@Test("hervir: igual dentro de un cuadro de 1/12 s, distinto en el siguiente")
func hierve() {
    let t = trazo(.doble)
    #expect(t.movimiento == .hervir)
    let a = puntos(primitivas(de: t, en: 0.01))
    let b = puntos(primitivas(de: t, en: 0.05))
    let c = puntos(primitivas(de: t, en: 0.01 + 1.0 / 12))
    #expect(a == b)
    #expect(a != c)
}

@Test("un trazo quieto no cambia con el tiempo y no pide cuadros")
func quieto() {
    let t = trazo(.pluma)
    #expect(t.estatico)
    #expect(primitivas(de: t, en: 0) == primitivas(de: t, en: 7.5))
    #expect(Pintura(trazos: [t]).cuadrosPorSegundo == 0)
    #expect(Pintura(trazos: [t, trazo(.rayitas)]).cuadrosPorSegundo == 30)
}

@Test("las rayitas marchan: el primer guion empieza en otro lugar un momento después")
func rayitasAvanzan() {
    let t = trazo(.rayitas)
    #expect(t.movimiento == .avanzar)
    func primero(_ x: Double) -> Punto? {
        if case .linea(let q, _, _)? = primitivas(de: t, en: x).primitivas.first { return q.first }
        return nil
    }
    #expect(primero(0) != nil)
    #expect(primero(0) != primero(0.2))
    // Tres grosores de guion y tres y medio de hueco: en la "n" caben varias.
    #expect(primitivas(de: t, en: 0).primitivas.count > 10)
}

@Test("la sangre escurre hacia abajo y las gotas cambian con el tiempo")
func sangreEscurre() {
    let t = trazo(.sangre)
    #expect(t.cuadrosPorSegundo == 30)
    let maxY = ene().map(\.y).max()!
    func masAbajo(_ x: Double) -> Double { puntos(primitivas(de: t, en: x)).map(\.y).max()! }
    // Alguna gota cuelga por debajo de la línea.
    #expect(masAbajo(1) > maxY + 0.012)
    #expect(masAbajo(1) != masAbajo(1.5))
}

@Test("las partículas se despiden de la línea: se alejan con el tiempo")
func particulasSeAlejan() {
    let t = trazo(.particulas)
    #expect(t.estatico == false)
    let a = primitivas(de: t, en: 0.3)
    let b = primitivas(de: t, en: 0.6)
    #expect(puntos(a) != puntos(b))
    // Se pintan en grupos por brillo, cada uno más tenue.
    let alfas = a.primitivas.compactMap { p -> Double? in
        if case .circulos(_, _, let c) = p { return c[3] } else { return nil }
    }
    #expect(alfas.count >= 2)
    #expect(alfas == alfas.sorted(by: >))
}

@Test("la música engorda el trazo y lo mueve más")
func conMusica() {
    var t = trazo(.pluma, .latir)
    t.senal = .kick
    func ancho(_ golpe: Double) -> Double {
        let p = primitivas(de: t, en: 0, senales: [.kick: golpe])
        if case .linea(_, let g, _)? = p.primitivas.first { return g }
        return 0
    }
    #expect(ancho(1) > ancho(0) * 1.5)
    #expect(t.cuadrosPorSegundo == 30)
}

@Test("figuras: el rectángulo cierra con sus cuatro esquinas y la línea no")
func figuras() {
    let r = Figura.rectangulo.contorno(de: Punto(0.2, 0.2), a: Punto(0.6, 0.5))
    #expect(r.cerrado)
    for e in [Punto(0.2, 0.2), Punto(0.6, 0.2), Punto(0.6, 0.5), Punto(0.2, 0.5)] {
        #expect(r.puntos.contains(e))
    }
    let l = Figura.linea.contorno(de: Punto(0, 0), a: Punto(1, 0))
    #expect(!l.cerrado && l.puntos.first == Punto(0, 0) && l.puntos.last == Punto(1, 0))
    for f in Figura.allCases { #expect(f.contorno(de: Punto(0.1, 0.1), a: Punto(0.4, 0.3)).puntos.count > 8) }
}

@Test("una pintura se guarda y se vuelve a abrir igual, y es contenido de una superficie")
func guardar() throws {
    var t = trazo(.neon, .ondular)
    t.presiones = Array(repeating: 0.5, count: t.puntos.count)
    t.senal = .bajo
    let p = Pintura(aspecto: 1.5, fondo: [0, 0, 0, 1], trazos: [t, trazo(.goma)])
    let datos = try JSONEncoder().encode(p)
    #expect(try JSONDecoder().decode(Pintura.self, from: datos) == p)
    let c = Contenido.pintura("Pintura 1")
    #expect(try JSONDecoder().decode(Contenido.self, from: JSONEncoder().encode(c)) == c)
}

@Test("una pintura de antes, sin opciones, se abre; las de cada pincel cambian lo que se ve")
func opcionesDePincel() throws {
    let viejo = #"{"pincel":"rayitas","puntos":[[0.1,0.5],[0.9,0.5]],"color":[1,1,1,1],"grosor":0.02,"movimiento":"avanzar","velocidad":1,"intensidad":1,"cerrado":false,"relleno":false,"semilla":3}"#
    let t = try JSONDecoder().decode(Trazo.self, from: Data(viejo.utf8))
    #expect(t.opciones == nil)
    #expect(try JSONDecoder().decode(OpcionesDePincel.self, from: Data("{}".utf8)) == OpcionesDePincel())
    for p in Pincel.allCases {
        let base = trazo(p)
        for op in p.opciones {
            var (a, b) = (base, base)
            var (oa, ob) = (OpcionesDePincel(de: p), OpcionesDePincel(de: p))
            switch op {
            case .redondez: (oa.redondez, ob.redondez) = (0, 1)
            case .largo: (oa.largo, ob.largo) = (2, 8)
            case .hueco: (oa.hueco, ob.hueco) = (1, 6)
            case .segundoColor: (oa.color2, ob.color2) = ([1, 0, 0], [0, 1, 0])
            case .ondas: (oa.ondas, ob.ondas) = (0, 1)
            case .largoDeOnda: (oa.largoDeOnda, ob.largoDeOnda) = (0.5, 3)
            case .caida: (oa.caida, ob.caida) = (0, 1)
            case .escala: (oa.escala, ob.escala) = (0.1, 1)
            }
            (a.opciones, b.opciones) = (oa, ob)
            #expect(primitivas(de: a, en: 1.5) != primitivas(de: b, en: 1.5), "\(p) \(op)")
        }
    }
}

@Test("con velocidad 0 cualquier pincel se queda quieto y no pide cuadros")
func velocidadCero() {
    for p in Pincel.allCases {
        var t = trazo(p)
        t.velocidad = 0
        #expect(t.cuadrosPorSegundo == 0, "\(p)")
        #expect(primitivas(de: t, en: 0) == primitivas(de: t, en: 7.3), "\(p)")
        #expect(!primitivas(de: t, en: 0).primitivas.isEmpty, "\(p)")
    }
}

@Test("la cápsula corre por el trazo y da la vuelta; en una figura cerrada nunca falta")
func capsulaCorre() {
    let t = trazo(.capsula)
    let a = puntos(primitivas(de: t, en: 0.5)), b = puntos(primitivas(de: t, en: 0.8))
    #expect(!a.isEmpty && !b.isEmpty && a != b)
    // Va sobre la línea, no más lejos que su grosor.
    for p in a { #expect(ene().contains { ((($0 - p) * ($0 - p)).sum()).squareRoot() < 0.03 }) }
    var c = Trazo(pincel: .capsulaMulticolor, puntos: Figura.elipse.contorno(de: Punto(0.2, 0.2), a: Punto(0.8, 0.8)).puntos,
                  color: [0, 1, 1, 1], grosor: 0.02, semilla: 1)
    c.cerrado = true
    var colores = Set<[Double]>()
    for i in 0..<60 {
        let r = primitivas(de: c, en: Double(i) * 0.1).primitivas
        #expect(!r.isEmpty)
        for case .linea(_, _, let k) in r { colores.insert(k) }
    }
    #expect(colores.count > 10)
}

@Test("borrar un trazo entero: el de más arriba bajo el dedo, y la goma sola se va")
func borrarTrazo() {
    let raya = { (y: Double, p: Pincel) in Trazo(pincel: p, puntos: [Punto(0.1, y), Punto(0.9, y)], color: [1, 1, 1, 1], grosor: 0.02, semilla: 1) }
    var p = Pintura(trazos: [raya(0.3, .pluma), raya(0.31, .neon), raya(0.3, .goma), raya(0.7, .pluma)])
    #expect(p.trazo(en: Punto(0.5, 0.31), radio: 0.01) == 1)
    #expect(p.trazo(en: Punto(0.5, 0.5), radio: 0.01) == nil)
    p.quitar(1)
    #expect(p.trazo(en: Punto(0.5, 0.31), radio: 0.01) == 0)
    p.quitar(0)
    p.quitar(1)
    #expect(p.trazos.isEmpty)
    var q = Pintura(aspecto: 0.1, trazos: [raya(0.5, .pluma)])
    q.cambiarAspecto(1.7)
    #expect(abs(q.trazos[0].puntos[0].x - 0.9) < 1e-12)
    // De una tira larga a un lienzo normal: se encoge parejo y todo queda adentro.
    var l = Pintura(aspecto: 10, trazos: [Trazo(pincel: .pluma, puntos: [Punto(0, 0), Punto(10, 1)], color: [1, 1, 1, 1], grosor: 0.1, semilla: 1)])
    l.cambiarAspecto(2)
    #expect(abs(l.trazos[0].puntos[0].x) < 1e-12 && abs(l.trazos[0].puntos[0].y - 0.4) < 1e-12)
    #expect(abs(l.trazos[0].puntos[1].x - 2) < 1e-12 && abs(l.trazos[0].puntos[1].y - 0.6) < 1e-12)
    #expect(abs(l.trazos[0].grosor - 0.02) < 1e-12)
}

/// Con MAPIKO_VOLCADO=carpeta, escribe cuadros de cada pincel en JSON para verlos (ver herramientas).
@Test("volcado de cuadros para revisarlos a ojo")
func volcado() throws {
    guard let carpeta = ProcessInfo.processInfo.environment["MAPIKO_VOLCADO"] else { return }
    var cuadros: [String: [[TrazoPintado]]] = [:]
    for p in Pincel.allCases where p != .goma {
        let t = trazo(p)
        cuadros[p.rawValue] = (0..<8).map { i in [primitivas(de: t, en: 2 + Double(i) / 8)] }
    }
    // Una figura rellena con rayitas y un tap.
    var r = Trazo(pincel: .rayitas, puntos: Figura.estrella.contorno(de: Punto(0.1, 0.1), a: Punto(0.4, 0.45)).puntos,
                  color: [1, 0.3, 0.6, 1], grosor: 0.01, semilla: 3)
    r.cerrado = true
    r.relleno = true
    cuadros["estrella"] = (0..<8).map { i in [primitivas(de: r, en: Double(i) / 8)] }
    let datos = try JSONEncoder().encode(cuadros)
    try datos.write(to: URL(fileURLWithPath: carpeta).appendingPathComponent("cuadros.json"))
}
