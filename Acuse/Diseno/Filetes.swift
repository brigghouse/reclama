import SwiftUI

/// Filete de 1 pt (DISENO.md 6). `fuerte` lo dibuja en `Tinta`.
struct Filete: View {
    var fuerte = false
    @Environment(\.colorSchemeContrast) private var contraste

    var body: some View {
        Rectangle()
            .fill(fuerte ? Color.tinta : (contraste == .increased ? Color.reglaFuerte : Color.regla))
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

/// Filete vertical de 1 pt: la raya del libro de registro.
struct FileteVertical: View {
    @Environment(\.colorSchemeContrast) private var contraste

    var body: some View {
        Rectangle()
            .fill(contraste == .increased ? Color.reglaFuerte : Color.regla)
            .frame(width: 1)
            .accessibilityHidden(true)
    }
}

/// Doble filete: 2 pt y 1 pt separados 2 pt. Firma de las cabeceras.
struct DobleFilete: View {
    var body: some View {
        VStack(spacing: 2) {
            Rectangle().fill(Color.tinta).frame(height: 2)
            Rectangle().fill(Color.tinta).frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}

/// Unidades de la retícula (DISENO.md 6).
enum Medida {
    static let margen: CGFloat = 20
    static let radio: CGFloat = 2
    static let tactil: CGFloat = 44
}
