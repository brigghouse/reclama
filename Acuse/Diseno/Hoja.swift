import SwiftUI

/// Hoja de carta: fondo `Hoja`, borde `Regla`, radio 0, relleno 24. Con `esquinaDoblada`
/// lleva un triángulo de 18 pt en la esquina superior derecha (P5 y P6).
struct Hoja<Contenido: View>: View {
    var esquinaDoblada = false
    var relleno: CGFloat = 24
    @ViewBuilder var contenido: Contenido

    @Environment(\.colorSchemeContrast) private var contraste

    var body: some View {
        let borde = contraste == .increased ? Color.reglaFuerte : Color.regla
        contenido
            .padding(relleno)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.hoja)
            .overlay(Rectangle().strokeBorder(borde, lineWidth: 1))
            .overlay(alignment: .topTrailing) {
                if esquinaDoblada {
                    ZStack {
                        Path { p in
                            p.move(to: CGPoint(x: 0, y: 0))
                            p.addLine(to: CGPoint(x: 18, y: 0))
                            p.addLine(to: CGPoint(x: 18, y: 18))
                            p.closeSubpath()
                        }
                        .fill(Color.papel)
                        Path { p in
                            p.move(to: CGPoint(x: 0, y: 0))
                            p.addLine(to: CGPoint(x: 18, y: 18))
                        }
                        .stroke(borde, lineWidth: 1)
                    }
                    .frame(width: 18, height: 18)
                    .accessibilityHidden(true)
                }
            }
    }
}
