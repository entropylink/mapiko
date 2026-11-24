// Lo que sale por el proyector: borde de 1 pixel en la orilla exacta del cuadro, rejilla cada 120 pixeles,
// cruz al centro y la resolución real. El cuadro verde da una vuelta cada 4 segundos: si brinca o se
// congela, se están perdiendo cuadros.
import SwiftUI

struct PatronDePrueba: View {
    @Environment(\.displayScale) private var escala

    var body: some View {
        TimelineView(.animation) { linea in
            Canvas { ctx, tam in
                let px = 1 / escala
                let (w, h) = (tam.width, tam.height)
                let (cx, cy) = (w / 2, h / 2)

                var rejilla = Path()
                let paso = 120 * px
                var x = paso
                while x < w - px {
                    rejilla.move(to: CGPoint(x: x + px / 2, y: 0))
                    rejilla.addLine(to: CGPoint(x: x + px / 2, y: h))
                    x += paso
                }
                var y = paso
                while y < h - px {
                    rejilla.move(to: CGPoint(x: 0, y: y + px / 2))
                    rejilla.addLine(to: CGPoint(x: w, y: y + px / 2))
                    y += paso
                }
                ctx.stroke(rejilla, with: .color(Color(white: 0.35)), lineWidth: px)

                var cruz = Path()
                cruz.move(to: CGPoint(x: cx - 60 * px, y: cy + px / 2))
                cruz.addLine(to: CGPoint(x: cx + 60 * px, y: cy + px / 2))
                cruz.move(to: CGPoint(x: cx + px / 2, y: cy - 60 * px))
                cruz.addLine(to: CGPoint(x: cx + px / 2, y: cy + 60 * px))
                ctx.stroke(cruz, with: .color(.white), lineWidth: px)

                // Borde de 1 pixel: la línea cae justo sobre la primera y la última fila y columna.
                let borde = CGRect(x: px / 2, y: px / 2, width: w - px, height: h - px)
                ctx.stroke(Path(borde), with: .color(.white), lineWidth: px)

                let resolucion = Text("\(Int((w * escala).rounded()))×\(Int((h * escala).rounded())) px")
                    .font(.system(size: 56 * px, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                ctx.draw(resolucion, at: CGPoint(x: cx, y: cy - 120 * px))

                let t = linea.date.timeIntervalSinceReferenceDate
                let fase = CGFloat(t.truncatingRemainder(dividingBy: 4) / 4)
                let lado = 60 * px
                let cuadro = CGRect(x: fase * (w - lado), y: h * 0.75, width: lado, height: lado)
                ctx.fill(Path(cuadro), with: .color(Color(red: 0.659, green: 0.827, blue: 0)))
            }
        }
        .background(Color.black)
        .ignoresSafeArea()
    }
}
