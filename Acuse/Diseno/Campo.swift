import SwiftUI
import UIKit

/// Campo de texto con rótulo encima (DISENO.md 6).
struct Campo: View {
    let rotulo: String
    @Binding var texto: String
    var id: String = ""
    var multilinea = false
    var error: String?
    var teclado: UIKeyboardType = .default
    var contenido: UITextContentType?
    var mayusculas: TextInputAutocapitalization = .sentences
    var simbolo: String?
    var ayuda: String?

    @FocusState private var enfocado: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(rotulo)
                .texto(.etiqueta, .tinta2)
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let simbolo {
                    Image(systemName: simbolo)
                        .foregroundStyle(Color.tinta2)
                        .accessibilityHidden(true)
                }
                TextField("", text: $texto, axis: multilinea ? .vertical : .horizontal)
                    .lineLimit(multilinea ? 3...10 : 1...1)
                    .texto(.cuerpo, .tinta)
                    .keyboardType(teclado)
                    .textContentType(contenido)
                    .textInputAutocapitalization(mayusculas)
                    .autocorrectionDisabled(teclado == .emailAddress || contenido != nil)
                    .focused($enfocado)
                    .accessibilityLabel(rotulo)
                    .accessibilityIdentifier(id)
            }
            .padding(12)
            .frame(minHeight: multilinea ? 88 : 48, alignment: multilinea ? .topLeading : .leading)
            .background(Color.hoja)
            .overlay(
                RoundedRectangle(cornerRadius: Medida.radio)
                    .strokeBorder(colorBorde, lineWidth: (enfocado || error != nil) ? 2 : 1)
            )
            .contentShape(Rectangle())
            .onTapGesture { enfocado = true }
            if let error {
                Label {
                    Text(error)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
                .texto(.nota, .bermellon)
            } else if let ayuda {
                Text(ayuda).texto(.nota).tintaDeAyuda()
            }
        }
    }

    private var colorBorde: Color {
        if error != nil { return .bermellon }
        return enfocado ? .azulCalco : .reglaFuerte
    }
}
