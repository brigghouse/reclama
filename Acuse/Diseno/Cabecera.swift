import SwiftUI

/// Cabecera de pantalla: rótulo, titular y doble filete (DISENO.md 6).
struct Cabecera<Lateral: View>: View {
    let rotulo: String
    let titulo: String
    var subtitulo: String?
    @ViewBuilder var lateral: Lateral

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(rotulo)
                .texto(.etiqueta, .tinta2)
                .padding(.bottom, 4)
            HStack(alignment: .lastTextBaseline, spacing: 12) {
                Text(titulo)
                    .texto(.titular, .tinta)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                lateral
            }
            if let subtitulo {
                Text(subtitulo)
                    .texto(.cuerpo, .tinta2)
                    .padding(.top, 2)
            }
            DobleFilete().padding(.top, 12)
        }
        .padding(.top, 8)
        .padding(.bottom, 16)
    }
}

extension Cabecera where Lateral == EmptyView {
    init(rotulo: String, titulo: String, subtitulo: String? = nil) {
        self.rotulo = rotulo
        self.titulo = titulo
        self.subtitulo = subtitulo
        self.lateral = EmptyView()
    }
}

/// Rótulo de sección: etiqueta y filete fuerte debajo.
struct Rotulo: View {
    let texto: String
    var separacion: CGFloat = 32

    init(_ texto: String, separacion: CGFloat = 32) {
        self.texto = texto
        self.separacion = separacion
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(texto)
                .texto(.etiqueta, .tinta2)
                .accessibilityAddTraits(.isHeader)
            Filete(fuerte: true)
        }
        .padding(.top, separacion)
        .padding(.bottom, 4)
    }
}

/// Etiqueta de estado: texto en mayúsculas con borde del mismo color. «Borrador» va con borde
/// discontinuo.
struct EtiquetaEstado: View {
    let texto: String
    var color: Color = .tinta2
    var discontinua = false

    var body: some View {
        Text(texto)
            .texto(.etiqueta, color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .overlay(
                Rectangle().strokeBorder(
                    color,
                    style: StrokeStyle(lineWidth: 1, dash: discontinua ? [4, 3] : [])
                )
            )
    }
}

/// Paginador de formulario: «PASO 2 DE 4 · DESTINATARIO» y cuatro segmentos.
struct Paginador: View {
    let paso: Int
    let total: Int
    let nombre: String

    @Environment(\.colorSchemeContrast) private var contraste

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("paginador.rotulo", paso, total, nombre))
                .texto(.etiqueta, .tinta2)
            HStack(spacing: 4) {
                ForEach(1...max(total, 1), id: \.self) { i in
                    Rectangle()
                        .fill(i <= paso ? Color.tinta : (contraste == .increased ? Color.reglaFuerte : Color.regla))
                        .frame(height: 4)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("paginador.accesible", paso, total, nombre))
        .padding(.bottom, 16)
    }
}

/// Marco común de pantalla: `ScrollView` sobre `Papel` con el margen lateral de la retícula.
struct Lienzo<Contenido: View>: View {
    var id: String = ""
    /// En las pestañas no hay barra de navegación: sin esto el texto pasa por debajo del reloj.
    var tapaBarraDeEstado = false
    @ViewBuilder var contenido: Contenido

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                contenido
            }
            .padding(.horizontal, Medida.margen)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .top, spacing: 0) {
            if tapaBarraDeEstado {
                Color.papel.frame(height: 1).background(Color.papel.ignoresSafeArea(edges: .top))
                    .accessibilityHidden(true)
            }
        }
        .background(Color.papel.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }
}
