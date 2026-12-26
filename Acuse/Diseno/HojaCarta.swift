import SwiftUI

/// Una hoja sobre la mesa: márgenes de carta, letra del sistema y nada más.
struct HojaPapel<Contenido: View>: View {
    @ViewBuilder let contenido: Contenido
    @Environment(\.dynamicTypeSize) private var tamano

    var body: some View {
        contenido
            .font(.subheadline)
            .lineSpacing(3)
            .padding(.horizontal, tamano.isAccessibilitySize ? 16 : 26)
            .padding(.vertical, 32)
            .frame(maxWidth: .infinity, minHeight: 500, alignment: .topLeading)
            .background {
                // La sombra va en el papel y no en el conjunto, que también sombrearía la letra.
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
            }
    }
}

enum CampoCarta: Hashable {
    case asunto, cuerpo
}

/// La carta tal como va a salir, con su destinatario y su asunto encima, como al escribir un correo.
struct EditorCarta: View {
    let para: String
    let direccion: String
    @Binding var asunto: String
    @Binding var cuerpo: String
    /// Prefijo de los identificadores: `nueva` o `reiteracion`.
    let id: String
    @FocusState.Binding var foco: CampoCarta?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                linea(L("carta.para")) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(para)
                        if !direccion.isEmpty {
                            Text(verbatim: direccion)
                                .font(.subheadline)
                                .foregroundStyle(Color.secundario)
                                .textSelection(.enabled)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                Divider()
                linea(L("nueva.carta.asunto")) {
                    TextField(L("nueva.carta.asunto"), text: $asunto, axis: .vertical)
                        .focused($foco, equals: .asunto)
                        .accessibilityIdentifier("\(id).asunto")
                }
            }
            .padding(.horizontal, 4)
            HojaPapel {
                TextField("", text: $cuerpo, axis: .vertical)
                    .focused($foco, equals: .cuerpo)
                    .accessibilityLabel(L("nueva.carta.accesible"))
                    .accessibilityIdentifier("\(id).carta")
            }
        }
    }

    private func linea(_ nombre: String, @ViewBuilder _ contenido: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(nombre).foregroundStyle(Color.secundario).accessibilityHidden(true)
            contenido().frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 11)
    }
}
