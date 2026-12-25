import SwiftUI

/// Bloque de aviso: fondo `Hundido`, barra izquierda de 4 pt. `error` lo marca en `Bermellon`
/// con símbolo (nunca solo color).
struct Aviso<Extra: View>: View {
    let texto: String
    var error = false
    @ViewBuilder var extra: Extra

    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(error ? Color.bermellon : Color.tinta)
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if error {
                        Image(systemName: "exclamationmark.triangle")
                            .foregroundStyle(Color.bermellon)
                            .accessibilityHidden(true)
                    }
                    Text(texto)
                        .texto(.nota, .tinta)
                        .fixedSize(horizontal: false, vertical: true)
                }
                extra
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.hundido)
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension Aviso where Extra == EmptyView {
    init(_ texto: String, error: Bool = false) {
        self.texto = texto
        self.error = error
        self.extra = EmptyView()
    }
}
