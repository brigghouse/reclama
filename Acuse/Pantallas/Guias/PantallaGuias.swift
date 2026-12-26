import SwiftUI

/// Lista de guías verificadas.
struct PantallaGuias: View {
    @State private var guias = Guias.visibles()

    var body: some View {
        List {
            Section {
                ForEach(guias) { guia in
                    NavigationLink(value: guia) {
                        Label(guia.titulo, systemImage: Self.simbolo(guia.id)).padding(.vertical, 4)
                    }
                    .accessibilityIdentifier("guias.fila.\(guia.id)")
                }
            } footer: {
                Pie(L("guias.aviso"))
            }
        }
        .accessibilityIdentifier("pantalla.guias")
        .overlay {
            if guias.isEmpty { ContentUnavailableView(L("guias.vacio"), systemImage: "book") }
        }
        .navigationTitle(L("pestana.guias"))
        .navigationDestination(for: FichaGuia.self) { LectorGuia(guia: $0) }
    }

    private static func simbolo(_ id: String) -> String {
        switch id {
        case "G1": "questionmark.circle"
        case "G2", "G3": "building.columns"
        case "G4": "person.text.rectangle"
        case "G5": "envelope.badge"
        case "G6": "phone.down"
        default: "book"
        }
    }
}

/// Lectura de una guía: texto local, fuentes enlazadas (se abren en Safari) y aviso al pie.
struct LectorGuia: View {
    let guia: FichaGuia

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(guia.titulo)
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 2)
                ForEach(Array(BloqueGuia.analizar(guia.cuerpo).enumerated()), id: \.offset) { _, bloque in
                    vista(bloque)
                }
                if !guia.fuentes.isEmpty { fuentes }
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("guias.aviso"))
                    if guia.verificada { Text(L("guias.revisada", Fechas.conAno(guia.fechaRevision))) }
                }
                .font(.footnote)
                .foregroundStyle(Color.secundario)
                .padding(.top, 12)
            }
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .accessibilityIdentifier("pantalla.guia")
        .navigationTitle(L("guias.una"))
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func vista(_ bloque: BloqueGuia) -> some View {
        switch bloque {
        case let .titulo(texto):
            Text(texto).font(.title3.bold()).accessibilityAddTraits(.isHeader).padding(.top, 14)
        case let .parrafo(texto):
            Text(texto)
        case let .elemento(texto):
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(verbatim: "•").foregroundStyle(Color.secundario).accessibilityHidden(true)
                Text(texto)
            }
        case let .cita(texto):
            Text(texto)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private var fuentes: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L("guias.fuentes")).font(.title3.bold()).accessibilityAddTraits(.isHeader).padding(.top, 14)
            ForEach(guia.fuentes) { fuente in
                Link(destination: fuente.url) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(fuente.titulo).multilineTextAlignment(.leading)
                        Text(fuente.dominio).font(.footnote).foregroundStyle(Color.secundario)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .accessibilityHint(L("guias.fuente.pista"))
            }
        }
    }
}
