import SwiftUI

/// Las tres pestañas de la app (PLAN.md, apartado 3). En el esqueleto cada una está vacía.
enum Pestana: String, CaseIterable, Identifiable {
    case registro
    case guias
    case ajustes

    var id: String { rawValue }

    var titulo: LocalizedStringKey {
        switch self {
        case .registro: "pestana.registro"
        case .guias: "pestana.guias"
        case .ajustes: "pestana.ajustes"
        }
    }

    var simbolo: String {
        switch self {
        case .registro: "tray.full"
        case .guias: "book"
        case .ajustes: "gearshape"
        }
    }
}

struct Raiz: View {
    @State private var seleccion: Pestana = .registro

    var body: some View {
        TabView(selection: $seleccion) {
            ForEach(Pestana.allCases) { pestana in
                NavigationStack {
                    PantallaPendiente(pestana: pestana)
                        .navigationTitle(pestana.titulo)
                }
                .tabItem {
                    Label(pestana.titulo, systemImage: pestana.simbolo)
                }
                .tag(pestana)
            }
        }
    }
}

/// Relleno del esqueleto. Cada pantalla real sustituye a esta vista en su tarea del plan.
private struct PantallaPendiente: View {
    let pestana: Pestana

    var body: some View {
        Text("esqueleto.pendiente")
            .font(.body)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("pantalla.\(pestana.rawValue)")
    }
}

#Preview {
    Raiz()
}
