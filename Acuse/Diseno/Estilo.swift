import SwiftUI
import UIKit

/// Los colores son los del sistema salvo estos: el tinte de la app (`AccentColor`), su relleno para
/// botones con texto blanco, el naranja de los plazos vencidos, y el rojo y el gris del sistema con
/// contraste AA.
extension Color {
    static let acentoRelleno = Color("AcentoRelleno")
    static let alerta = Color("Alerta")
    static let destructivo = Color("Destructivo")
    static let secundario = Color("Secundario")
}

extension View {
    /// Acción principal dentro del contenido: ancho completo y tinte de la app.
    func accionPrincipal() -> some View {
        buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(Color.acentoRelleno)
    }

    /// Acción principal que flota sobre el contenido.
    @ViewBuilder private func accionFlotante() -> some View {
        if #available(iOS 26.0, *) {
            buttonStyle(.glassProminent).controlSize(.large).tint(Color.acentoRelleno)
        } else {
            accionPrincipal()
        }
    }

    /// Barra inferior con la acción principal de la pantalla. Se quita mientras se escribe, para
    /// que no suba con el teclado y tape el texto.
    @ViewBuilder func barraInferior(visible: Bool = true, @ViewBuilder _ contenido: () -> some View) -> some View {
        // Flota sobre el contenido: con la letra más grande taparía media pantalla.
        let barra = contenido().dynamicTypeSize(...DynamicTypeSize.accessibility1)
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .bottom) {
                if visible {
                    barra.accionFlotante().padding(.horizontal, 20).padding(.vertical, 8)
                }
            }
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) {
                if visible {
                    barra.accionFlotante().padding(.horizontal, 20).padding(.vertical, 12).background(.bar)
                }
            }
        }
    }
}

/// Rótulo de una acción a todo el ancho.
struct RotuloAncho: View {
    let texto: String

    init(_ texto: String) { self.texto = texto }

    var body: some View {
        Text(texto).fontWeight(.semibold).multilineTextAlignment(.center).frame(maxWidth: .infinity)
    }
}

/// Encabezado de sección sin las mayúsculas que pone iOS 17 y 18.
struct Encabezado: View {
    let texto: String

    init(_ texto: String) { self.texto = texto }

    var body: some View {
        Text(texto).textCase(nil).foregroundStyle(Color.secundario)
    }
}

/// Pie de sección, con contraste AA.
struct Pie: View {
    let texto: String

    init(_ texto: String) { self.texto = texto }

    var body: some View {
        Text(texto).foregroundStyle(Color.secundario)
    }
}

/// Dato con su nombre: «Enviada   15 ene 2026».
struct Dato: View {
    let nombre: String
    let valor: String

    init(_ nombre: String, _ valor: String) {
        self.nombre = nombre
        self.valor = valor
    }

    var body: some View {
        LabeledContent {
            Text(valor).foregroundStyle(Color.secundario).textSelection(.enabled)
        } label: {
            Text(nombre)
        }
    }
}

/// Fallo recuperable, junto a lo que ha fallado.
struct AvisoError: View {
    let texto: String

    init(_ texto: String) { self.texto = texto }

    var body: some View {
        Label {
            Text(texto)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.alerta)
        }
    }
}

/// Fila que se marca al elegirla, como las listas de opciones de Ajustes.
struct FilaMarcable: View {
    let titulo: String
    var detalle: String?
    let marcada: Bool
    let id: String
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo).foregroundStyle(Color.primary)
                    if let detalle {
                        Text(detalle).font(.subheadline).foregroundStyle(Color.secundario).lineLimit(2)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "checkmark")
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.accentColor)
                    .opacity(marcada ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(marcada ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

/// Campo de formulario con su nombre a la izquierda; con letra muy grande, encima.
struct Campo: View {
    let nombre: String
    /// Nombre completo para VoiceOver, si el visible es corto.
    var accesible: String?
    var sugerencia = ""
    @Binding var texto: String
    let id: String
    var varias = false
    var teclado: UIKeyboardType = .default
    var contenido: UITextContentType?
    var mayusculas: TextInputAutocapitalization = .sentences

    @Environment(\.dynamicTypeSize) private var tamano
    @ScaledMetric(relativeTo: .body) private var ancho: CGFloat = 92
    @FocusState private var enfocado: Bool

    var body: some View {
        let disposicion = tamano.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: varias ? .top : .firstTextBaseline, spacing: 12))
        disposicion {
            Text(nombre)
                .frame(width: tamano.isAccessibilitySize ? nil : ancho, alignment: .leading)
                .accessibilityHidden(true)
            TextField(
                nombre, text: $texto,
                prompt: Text(sugerencia).foregroundStyle(Color.secundario),
                axis: varias ? .vertical : .horizontal
            )
            .focused($enfocado)
            .keyboardType(teclado)
            .textContentType(contenido)
            .textInputAutocapitalization(mayusculas)
            .autocorrectionDisabled(teclado == .emailAddress)
            .accessibilityLabel(accesible ?? nombre)
            .accessibilityIdentifier(id)
        }
        .contentShape(Rectangle())
        .onTapGesture { enfocado = true }
    }
}
