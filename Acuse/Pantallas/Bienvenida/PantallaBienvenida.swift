import SwiftUI

/// P0. Qué hace Acuse y qué no, y dónde vive el usuario. Sin sello: el primero se gana con la
/// primera solicitud.
struct PantallaBienvenida: View {
    @Environment(ModeloApp.self) private var modelo
    @State private var pais: Pais?

    var body: some View {
        Lienzo(id: "pantalla.bienvenida") {
            Text(L("bienvenida.rotulo"))
                .texto(.etiqueta, .tinta2)
                .padding(.top, 48)
                .padding(.bottom, 4)
            Text(L("bienvenida.titular"))
                .texto(.titular, .tinta)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            DobleFilete().padding(.top, 12).padding(.bottom, 24)
            ForEach(1...3, id: \.self) { n in
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(verbatim: "\(n)")
                        .texto(.cifraMini, .tinta)
                        .frame(width: 32, alignment: .leading)
                        .accessibilityHidden(true)
                    Text(L("bienvenida.paso\(n)"))
                        .texto(.cuerpo, .tinta)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 12)
                if n < 3 { Filete() }
            }
            Aviso(L("bienvenida.aviso")).padding(.top, 24)
            Rotulo(L("bienvenida.dondeVives"))
            ForEach(Pais.allCases) { opcion in
                FilaOpcion(elegida: pais == opcion, id: "bienvenida.pais.\(opcion.rawValue)", accion: { pais = opcion }) {
                    Text(opcion.nombre).texto(.cuerpo, .tinta)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            BarraInferior {
                BotonPrincipal(L("bienvenida.empezar"), id: "bienvenida.empezar") {
                    if let pais { modelo.terminarBienvenida(pais: pais) }
                }
                .disabled(pais == nil)
            }
        }
    }
}
