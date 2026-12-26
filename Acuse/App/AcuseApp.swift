import SwiftUI

@main
struct AcuseApp: App {
    @State private var modelo = ModeloApp.deArranque()

    var body: some Scene {
        WindowGroup {
            Raiz()
                .environment(modelo)
                .preferredColorScheme(modelo.entorno.oscuro ? .dark : nil)
                .task {
                    PDFCarta.limpiar()
                    await modelo.refrescarPermisoAvisos()
                    modelo.reprogramarAvisos()
                }
        }
    }
}
