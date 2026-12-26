import SwiftUI

/// Fila de opción única (radio): seleccionada = fondo `Seleccion` y barra izquierda `Tinta`.
struct FilaOpcion<Contenido: View>: View {
    let elegida: Bool
    var altoMinimo: CGFloat = 72
    var id: String = ""
    let accion: () -> Void
    @ViewBuilder var contenido: Contenido

    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento

    var body: some View {
        Button(action: accion) {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(elegida ? Color.tinta : Color.clear)
                        .frame(width: 4)
                    contenido
                        .padding(.vertical, 12)
                        .padding(.leading, 12)
                        .padding(.trailing, 8)
                        .frame(maxWidth: .infinity, minHeight: altoMinimo, alignment: .leading)
                }
                .background(elegida ? Color.seleccion : Color.clear)
                Filete()
            }
            .contentShape(Rectangle())
            .animation(reducirMovimiento ? nil : .easeOut(duration: 0.12), value: elegida)
        }
        .buttonStyle(EstiloFilaPulsable(conFondo: !elegida))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(elegida ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

/// Fila pulsable: fondo `Hundido` mientras se pulsa.
struct EstiloFilaPulsable: ButtonStyle {
    var conFondo = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed && conFondo ? Color.hundido : Color.clear)
    }
}

/// Cuadrado con el número de artículo: identifica el derecho (DISENO.md 10).
struct CuadroArticulo: View {
    let texto: String

    var body: some View {
        Text(texto)
            .font(Tipo.plex(22, medium: true))
            .foregroundStyle(Color.tinta)
            .frame(width: 44, height: 44)
            .overlay(Rectangle().strokeBorder(Color.tinta, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

/// Casilla propia de 22 pt con zona táctil de 44 pt (P4).
struct Casilla: View {
    let titulo: String
    @Binding var marcada: Bool
    var id: String = ""

    var body: some View {
        Button {
            marcada.toggle()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Rectangle().fill(marcada ? Color.tinta : Color.clear)
                    Rectangle().strokeBorder(Color.tinta, lineWidth: 1.5)
                    if marcada {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Color.papel)
                    }
                }
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
                Text(titulo).texto(.cuerpo, .tinta)
                Spacer(minLength: 0)
            }
            .frame(minHeight: Medida.tactil)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(marcada ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

/// Fila con conmutador del sistema, tinte `Tinta`.
struct FilaConmutador: View {
    let titulo: String
    var simbolo: String?
    @Binding var activo: Bool
    var id: String = ""

    @Environment(\.colorScheme) private var esquema

    var body: some View {
        Toggle(isOn: $activo) {
            HStack(spacing: 12) {
                if let simbolo {
                    Image(systemName: simbolo)
                        .foregroundStyle(Color.tinta)
                        .accessibilityHidden(true)
                }
                Text(titulo).texto(.cuerpo, .tinta)
            }
        }
        // En oscuro la tinta es casi blanca y el botón blanco no se distinguiría.
        .tint(esquema == .dark ? Color.azulConmutador : Color.tinta)
        .padding(.vertical, 6)
        .frame(minHeight: 56)
        .accessibilityIdentifier(id)
    }
}
