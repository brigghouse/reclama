import SwiftUI

/// Licencias y atribuciones: las dos fuentes (OFL 1.1) y los datos del directorio (CC0).
struct PantallaLicencias: View {
    struct Licencia: Identifiable {
        let id: String
        let nombre: String
        let detalle: String
        let fichero: String
    }

    private var licencias: [Licencia] {
        [
            Licencia(id: "newsreader", nombre: "Newsreader", detalle: L("licencias.newsreader"),
                     fichero: "OFL-Newsreader"),
            Licencia(id: "plex", nombre: "IBM Plex Mono", detalle: L("licencias.plex"),
                     fichero: "OFL-IBMPlexMono"),
            Licencia(id: "datos", nombre: L("licencias.datos.nombre"), detalle: L("licencias.datos"),
                     fichero: "CC0-datenanfragen"),
        ]
    }

    @State private var abierta: String?

    static func texto(_ fichero: String, paquete: Bundle = .main) -> String? {
        guard let url = paquete.url(forResource: fichero, withExtension: "txt", subdirectory: "LICENCIAS") else {
            return nil
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    var body: some View {
        Lienzo(id: "pantalla.licencias") {
            Cabecera(rotulo: L("ajustes.acercaDe"), titulo: L("ajustes.licencias"))
            Text(L("licencias.codigo"))
                .texto(.cuerpo, .tinta2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)
            Text(L("licencias.intro"))
                .texto(.cuerpo, .tinta2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)
            ForEach(licencias) { licencia in
                VStack(alignment: .leading, spacing: 6) {
                    Text(licencia.nombre).texto(.subtitulo, .tinta).accessibilityAddTraits(.isHeader)
                    Text(licencia.detalle)
                        .texto(.cuerpo, .tinta2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let texto = Self.texto(licencia.fichero) {
                        BotonTexto(abierta == licencia.id ? L("licencias.ocultar") : L("licencias.ver"),
                                   id: "licencias.ver.\(licencia.id)") {
                            abierta = abierta == licencia.id ? nil : licencia.id
                        }
                        if abierta == licencia.id {
                            Text(texto)
                                .texto(.dato, .tinta)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.hundido)
                                .textSelection(.enabled)
                        }
                    }
                }
                .padding(.vertical, 12)
                Filete()
            }
        }
        .tituloDeBarra(L("ajustes.licencias"))
    }
}
