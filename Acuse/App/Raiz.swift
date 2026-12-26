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
        case .registro: "tray.full"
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
                .tint(Color.tinta)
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
        case .registro: PantallaRegistro()
        case .guias: PantallaGuias()
        case .ajustes: PantallaAjustes()
        }
    }
}

extension View {
    /// Barra de navegación del sistema en modo `inline` sin título visible: el título que se
    /// ve es la `Cabecera` propia; este se rellena para VoiceOver y para el botón atrás.
    func tituloDeBarra(_ titulo: String) -> some View {
        navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(verbatim: "").accessibilityHidden(true)
                }
            }
            .toolbarBackground(Color.papel, for: .navigationBar)
    }
}
