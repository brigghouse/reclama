import SwiftUI

/// Primera apertura: qué hace Acuse, qué no hace y dónde vive el usuario. El país sale de la
/// región del iPhone y se puede cambiar.
struct PantallaBienvenida: View {
    /// Crece con la letra: con un ancho fijo, el icono acababa pegado al texto.
    @ScaledMetric(relativeTo: .title2) private var anchoIcono: CGFloat = 36
    @Environment(ModeloApp.self) private var modelo
    @State private var pais: Pais? = Pais.sugerido()

    private let pasos = [
        (1, "doc.text"), (2, "envelope"), (3, "bell"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                Text(L("bienvenida.titular"))
                    .font(.largeTitle.bold())
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 56)
                VStack(alignment: .leading, spacing: 26) {
                    ForEach(pasos, id: \.0) { n, simbolo in paso(n, simbolo) }
                }
                Divider()
                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent(L("bienvenida.dondeVives")) {
                        Picker(L("bienvenida.dondeVives"), selection: $pais) {
                            if pais == nil { Text(L("bienvenida.elegir")).tag(Pais?.none) }
                            ForEach(Pais.allCases) { Text($0.nombre).tag(Pais?.some($0)) }
                        }
                        .labelsHidden()
                        .accessibilityIdentifier("bienvenida.pais")
                    }
                    Text(L("bienvenida.aviso"))
                        .font(.footnote)
                        .foregroundStyle(Color.secundario)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .accessibilityIdentifier("pantalla.bienvenida")
        .barraInferior {
            Button {
                if let pais { modelo.terminarBienvenida(pais: pais) }
            } label: {
                RotuloAncho(L("bienvenida.empezar"))
            }
            .disabled(pais == nil)
            .accessibilityIdentifier("bienvenida.empezar")
        }
    }

    private func paso(_ n: Int, _ simbolo: String) -> some View {
        HStack(alignment: .top, spacing: 18) {
            Image(systemName: simbolo)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: anchoIcono)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(L("bienvenida.paso\(n).titulo")).font(.headline)
                Text(L("bienvenida.paso\(n)")).foregroundStyle(Color.secundario)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
