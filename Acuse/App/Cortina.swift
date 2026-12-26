import SwiftUI
import UIKit

/// Tapa la app cuando deja de estar activa, para que el conmutador de apps no enseñe a quién se ha
/// escrito ni la carta. Es una ventana aparte porque las hojas y la pantalla de «Nueva solicitud»
/// quedan por encima de cualquier vista de la raíz.
@MainActor
final class Cortina {
    static let comun = Cortina()

    private(set) var ventana: UIWindow?

    func poner() {
        guard ventana == nil,
              let escena = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return }
        let nueva = UIWindow(windowScene: escena)
        nueva.windowLevel = .alert + 1
        nueva.rootViewController = UIHostingController(rootView: VistaCortina())
        nueva.isHidden = false
        ventana = nueva
    }

    func quitar() {
        ventana?.isHidden = true
        ventana = nil
    }
}

private struct VistaCortina: View {
    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            Text(verbatim: "Acuse").font(.title.bold())
        }
        .accessibilityHidden(true)
    }
}
