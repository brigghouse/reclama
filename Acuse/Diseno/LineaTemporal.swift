import SwiftUI

/// Un punto de la línea temporal de P6 (DISENO.md 9).
struct PuntoTemporal: Identifiable, Equatable, Sendable {
    enum Nodo: Sendable { case usuario, empresa, envio, futuro }

    let id: String
    let fecha: Date
    let titulo: String
    var nota: String = ""
    let nodo: Nodo
}

struct LineaTemporal: View {
    let puntos: [PuntoTemporal]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(puntos.enumerated()), id: \.element.id) { indice, punto in
                fila(punto, primero: indice == 0, ultimo: indice == puntos.count - 1,
                     siguienteFuturo: indice + 1 < puntos.count && puntos[indice + 1].nodo == .futuro)
            }
        }
    }

    private func fila(_ punto: PuntoTemporal, primero: Bool, ultimo: Bool, siguienteFuturo: Bool) -> some View {
        HStack(alignment: .top, spacing: 15) {
            // Eje y nodo cuadrado de 9 pt.
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    tramo(visible: !primero, discontinuo: punto.nodo == .futuro).frame(height: 6)
                    tramo(visible: !ultimo, discontinuo: siguienteFuturo)
                }
                nodo(punto.nodo).padding(.top, 5)
            }
            .frame(width: 9)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(Fechas.sello(punto.fecha)).texto(.dato, .tinta2)
                Text(punto.titulo).texto(.cuerpoFuerte, .tinta)
                if !punto.nota.isEmpty {
                    Text(punto.nota).texto(.cuerpo, .tinta2)
                }
            }
            .padding(.bottom, ultimo ? 0 : 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            punto.nota.isEmpty
                ? L("historial.accesible", Fechas.media(punto.fecha), punto.titulo)
                : L("historial.accesibleNota", Fechas.media(punto.fecha), punto.titulo, punto.nota)
        )
    }

    @ViewBuilder private func tramo(visible: Bool, discontinuo: Bool) -> some View {
        if visible {
            LineaVertical()
                .stroke(
                    discontinuo ? Color.reglaFuerte : Color.tinta,
                    style: StrokeStyle(lineWidth: 1, dash: discontinuo ? [3, 3] : [])
                )
                .frame(width: 1)
        } else {
            Color.clear.frame(width: 1)
        }
    }

    @ViewBuilder private func nodo(_ nodo: PuntoTemporal.Nodo) -> some View {
        switch nodo {
        case .usuario: Rectangle().fill(Color.tinta).frame(width: 9, height: 9)
        case .empresa: Rectangle().fill(Color.azulCalco).frame(width: 9, height: 9)
        case .envio: Rectangle().fill(Color.bermellon).frame(width: 9, height: 9)
        case .futuro:
            Rectangle().fill(Color.papel).frame(width: 9, height: 9)
                .overlay(Rectangle().strokeBorder(Color.tinta, lineWidth: 1.5))
        }
    }
}

private struct LineaVertical: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return p
    }
}
