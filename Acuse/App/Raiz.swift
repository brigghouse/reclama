import SwiftUI
import UIKit

/// Las tres pestañas de la app (PLAN.md, apartado 3).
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
        case .registro: "envelope"
        case .guias: "book"
        case .ajustes: "gearshape"
        }
    }
}

struct Raiz: View {
    @Environment(ModeloApp.self) private var modelo
    @State private var seleccion: Pestana = .registro

    var body: some View {
        Group {
            if modelo.bienvenidaVista {
                TabView(selection: $seleccion) {
                    ForEach(Pestana.allCases) { pestana in
                        NavigationStack {
                            contenido(pestana)
                        }
                        .tabItem {
                            Label(pestana.titulo, systemImage: pestana.simbolo)
                        }
                        .tag(pestana)
                    }
                }
            } else {
                PantallaBienvenida()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            Cortina.comun.poner()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            Cortina.comun.quitar()
            Task { await modelo.alVolver() }
        }
        .onChange(of: modelo.bienvenidaVista) { _, vista in
            if !vista { seleccion = .registro }
        }
    }

    @ViewBuilder private func contenido(_ pestana: Pestana) -> some View {
        switch pestana {
        case .registro: PantallaSolicitudes()
        case .guias: PantallaGuias()
        case .ajustes: PantallaAjustes()
        }
    }
}
