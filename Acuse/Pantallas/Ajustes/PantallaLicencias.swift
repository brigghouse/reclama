import SwiftUI

/// Licencias y atribuciones: los datos del directorio (CC0) y el símbolo del icono (MIT).
struct PantallaLicencias: View {
    struct Licencia: Identifiable {
        let id: String
        let nombre: String
        let detalle: String
        let fichero: String
    }

    static let licencias = [
        Licencia(id: "datos", nombre: "licencias.datos.nombre", detalle: "licencias.datos", fichero: "CC0-datenanfragen"),
        Licencia(id: "icono", nombre: "licencias.icono.nombre", detalle: "licencias.icono", fichero: "MIT-Phosphor"),
    ]

    static func texto(_ fichero: String, paquete: Bundle = .main) -> String? {
        guard let url = paquete.url(forResource: fichero, withExtension: "txt", subdirectory: "LICENCIAS") else {
            return nil
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    var body: some View {
        List {
            Section {
                ForEach(Self.licencias) { licencia in
                    NavigationLink {
                        PaginaTexto(titulo: L(licencia.nombre), parrafos: [Self.texto(licencia.fichero) ?? ""])
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L(licencia.nombre)).font(.headline)
                            Text(L(licencia.detalle)).font(.subheadline).foregroundStyle(Color.secundario)
                        }
                    }
                    .accessibilityIdentifier("licencias.ver.\(licencia.id)")
                }
            } footer: {
                Pie(L("licencias.codigo"))
            }
        }
        .accessibilityIdentifier("pantalla.licencias")
        .navigationTitle(L("ajustes.licencias"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
