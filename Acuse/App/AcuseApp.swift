import SwiftUI

@main
struct AcuseApp: App {
    @State private var modelo = ModeloApp.deArranque()

    var body: some Scene {
        WindowGroup {
            Raiz()
                .environment(modelo)
                .task {
                    await modelo.refrescarPermisoAvisos()
                    modelo.reprogramarAvisos()
                }
        }
    }
}
