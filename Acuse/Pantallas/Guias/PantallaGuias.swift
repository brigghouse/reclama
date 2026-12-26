import SwiftUI

/// P7. Lista de guías verificadas.
struct PantallaGuias: View {
    @State private var guias: [FichaGuia] = []

    var body: some View {
        Lienzo(id: "pantalla.guias", tapaBarraDeEstado: true) {
            Cabecera(rotulo: L("guias.rotulo"), titulo: L("guias.titulo"))
            if guias.isEmpty {
                Text(L("guias.vacio")).texto(.cuerpo, .tinta2).padding(.top, 24)
            } else {
                ForEach(Array(guias.enumerated()), id: \.element.id) { indice, guia in
                    NavigationLink(value: guia) {
                        VStack(spacing: 0) {
                            HStack(alignment: .firstTextBaseline, spacing: 0) {
                                Text(verbatim: "\(indice + 1)")
                                    .texto(.cifraMini, .tinta)
                                    .frame(width: 40, alignment: .leading)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(guia.titulo).texto(.subtitulo, .tinta)
                                    Text(L("guias.revisada", Fechas.sello(guia.fechaRevision)))
                                        .texto(.etiqueta, .tinta2)
                                }
                                .multilineTextAlignment(.leading)
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(Color.tinta2)
                                    .accessibilityHidden(true)
                            }
                            .padding(.vertical, 12)
                            .frame(minHeight: 72)
                            Filete()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(EstiloFilaPulsable())
                    .accessibilityIdentifier("guias.fila.\(guia.id)")
                }
            }
            Aviso(L("guias.aviso")).padding(.top, 24)
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationTitle(L("guias.titulo"))
        .navigationDestination(for: FichaGuia.self) { guia in
            LectorGuia(guia: guia)
        }
        .onAppear {
            if guias.isEmpty { guias = Guias.visibles() }
        }
    }
}

/// Lectura de una guía: texto local, fuentes enlazadas (se abren en Safari) y aviso al pie.
struct LectorGuia: View {
    let guia: FichaGuia
    @Environment(\.openURL) private var abrirURL

    var body: some View {
        Lienzo(id: "pantalla.guia") {
            Cabecera(
                rotulo: guia.verificada ? L("guias.revisada", Fechas.sello(guia.fechaRevision)) : L("guias.enRevision"),
                titulo: guia.titulo
            )
            ForEach(Array(BloqueGuia.analizar(guia.cuerpo).enumerated()), id: \.offset) { _, bloque in
                switch bloque {
                case let .titulo(texto):
                    Text(texto)
                        .texto(.subtitulo, .tinta)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 24)
                        .padding(.bottom, 4)
                case let .parrafo(texto):
                    Text(texto)
                        .texto(.cuerpo, .tinta)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 6)
                case let .elemento(texto):
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text(verbatim: "—")
                            .texto(.cuerpo, .tinta2)
                            .frame(width: 20, alignment: .leading)
                            .accessibilityHidden(true)
                        Text(texto)
                            .texto(.cuerpo, .tinta)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 4)
                case let .cita(texto):
                    Text(texto)
                        .texto(.cuerpo, .tinta)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.hundido)
                        .padding(.vertical, 6)
                }
            }
            if !guia.fuentes.isEmpty {
                Rotulo(L("guias.fuentes"))
                ForEach(guia.fuentes) { fuente in
                    Button {
                        abrirURL(fuente.url)
                    } label: {
                        VStack(spacing: 0) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(fuente.titulo).texto(.cuerpo, .tinta)
                                    Text(fuente.dominio).texto(.dato, .azulCalco)
                                }
                                .multilineTextAlignment(.leading)
                                Spacer(minLength: 8)
                                Image(systemName: "arrow.up.right")
                                    .foregroundStyle(Color.azulCalco)
                                    .accessibilityHidden(true)
                            }
                            .padding(.vertical, 10)
                            .frame(minHeight: 48)
                            Filete()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(EstiloFilaPulsable())
                    .accessibilityHint(L("guias.fuente.pista"))
                    .accessibilityAddTraits(.isLink)
                }
            }
            Aviso(L("guias.aviso")).padding(.top, 24)
        }
        .tituloDeBarra(guia.titulo)
    }
}
