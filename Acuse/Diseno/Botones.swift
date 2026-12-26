import SwiftUI
import UIKit

/// Botón principal: fondo `Tinta`, texto `Papel`. Uno por pantalla como máximo.
/// `destructivo` lo pinta en `Bermellon` (solo en la confirmación de «Borrar todo»).
struct EstiloBotonPrincipal: ButtonStyle {
    var destructivo = false

    func makeBody(configuration: Configuration) -> some View {
        Cuerpo(configuration: configuration, destructivo: destructivo)
    }

    private struct Cuerpo: View {
        let configuration: ButtonStyleConfiguration
        let destructivo: Bool
        @Environment(\.isEnabled) private var activo
        @Environment(\.colorScheme) private var esquema

        var body: some View {
            let fondo: Color = !activo ? .reglaFuerte
                : destructivo ? .bermellon
                : (configuration.isPressed ? .tinta2 : .tinta)
            let letra: Color = destructivo && activo ? (esquema == .dark ? .papel : .hoja) : .papel
            configuration.label
                .texto(.boton, letra)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(fondo)
                .clipShape(RoundedRectangle(cornerRadius: Medida.radio))
                .contentShape(Rectangle())
        }
    }
}

/// Botón secundario: transparente con borde de 1,5 pt `Tinta`. `elegido` lo invierte
/// (control de dos segmentos de P2 y P5).
struct EstiloBotonSecundario: ButtonStyle {
    var elegido = false
    var altoMinimo: CGFloat = 52

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .texto(.boton, elegido ? Color.papel : Color.tinta)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: altoMinimo)
            .background(elegido ? Color.tinta : (configuration.isPressed ? Color.hundido : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: Medida.radio).strokeBorder(Color.tinta, lineWidth: 1.5))
            .contentShape(Rectangle())
    }
}

/// Botón de texto: `AzulCalco` con subrayado. Variante destructiva en `Bermellon`.
struct EstiloBotonTexto: ButtonStyle {
    var destructivo = false
    /// En la barra, el sistema ya dibuja la cápsula: sin subrayado y con aire a los lados.
    var enBarra = false

    func makeBody(configuration: Configuration) -> some View {
        let color: Color = destructivo ? .bermellon : .azulCalco
        configuration.label
            .texto(.boton, color)
            .padding(.bottom, enBarra ? 0 : 3)
            .overlay(alignment: .bottom) {
                if !enBarra { Rectangle().fill(color).frame(height: 1) }
            }
            .padding(.horizontal, enBarra ? 8 : 0)
            .frame(minHeight: Medida.tactil)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct BotonPrincipal: View {
    let titulo: String
    var id: String = ""
    var destructivo = false
    let accion: () -> Void

    init(_ titulo: String, id: String = "", destructivo: Bool = false, accion: @escaping () -> Void) {
        self.titulo = titulo
        self.id = id
        self.destructivo = destructivo
        self.accion = accion
    }

    var body: some View {
        Button(action: accion) { Text(titulo) }
            .buttonStyle(EstiloBotonPrincipal(destructivo: destructivo))
            .accessibilityIdentifier(id)
    }
}

struct BotonSecundario: View {
    let titulo: String
    var simbolo: String?
    var id: String = ""
    let accion: () -> Void

    init(_ titulo: String, simbolo: String? = nil, id: String = "", accion: @escaping () -> Void) {
        self.titulo = titulo
        self.simbolo = simbolo
        self.id = id
        self.accion = accion
    }

    var body: some View {
        Button(action: accion) {
            if let simbolo {
                VStack(spacing: 6) {
                    Image(systemName: simbolo).accessibilityHidden(true)
                    Text(titulo)
                }
            } else {
                Text(titulo)
            }
        }
        .buttonStyle(EstiloBotonSecundario())
        .accessibilityIdentifier(id)
    }
}

struct BotonTexto: View {
    let titulo: String
    var id: String = ""
    var destructivo = false
    var enBarra = false
    let accion: () -> Void

    init(_ titulo: String, id: String = "", destructivo: Bool = false, enBarra: Bool = false, accion: @escaping () -> Void) {
        self.titulo = titulo
        self.id = id
        self.destructivo = destructivo
        self.enBarra = enBarra
        self.accion = accion
    }

    var body: some View {
        Button(action: accion) { Text(titulo) }
            .buttonStyle(EstiloBotonTexto(destructivo: destructivo, enBarra: enBarra))
            .accessibilityIdentifier(id)
    }
}

/// Control propio de dos (o más) segmentos contiguos: el elegido con fondo `Tinta`.
struct Segmentos<Valor: Hashable>: View {
    let opciones: [(valor: Valor, titulo: String, id: String)]
    @Binding var seleccion: Valor
    var alto: CGFloat = 52

    var body: some View {
        HStack(spacing: -1.5) {
            ForEach(Array(opciones.enumerated()), id: \.offset) { _, opcion in
                Button {
                    seleccion = opcion.valor
                } label: {
                    Text(opcion.titulo)
                }
                .buttonStyle(EstiloBotonSecundario(elegido: seleccion == opcion.valor, altoMinimo: alto))
                .accessibilityAddTraits(seleccion == opcion.valor ? .isSelected : [])
                .accessibilityIdentifier(opcion.id)
            }
        }
    }
}

/// Barra fija inferior para el botón de avance (P0, P2–P5): fondo `Papel` con filete superior.
struct BarraInferior<Contenido: View>: View {
    @ViewBuilder var contenido: Contenido

    /// Con el teclado abierto la barra subiría con él y taparía los campos que quedan debajo:
    /// se esconde y vuelve al cerrarlo (intro, o arrastrando el contenido).
    @State private var tecladoAbierto = false

    var body: some View {
        VStack(spacing: 0) {
            if !tecladoAbierto {
                Filete()
                VStack(spacing: 8) { contenido }
                    .padding(.horizontal, Medida.margen)
                    .padding(.vertical, 12)
            }
        }
        .frame(maxWidth: .infinity)
        .background(Color.papel)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            tecladoAbierto = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            tecladoAbierto = false
        }
    }
}
