import SwiftUI
import UniformTypeIdentifiers

/// Lo que ha salido del selector de Archivos; sin dirección, si ha fallado.
struct FicheroElegido: Equatable {
    var id = UUID()
    var url: URL?
}

/// Exportar e importar el registro (PLAN.md 4.3). La copia se valida y se enseña lo que trae antes
/// de mezclarla; nunca sustituye lo que ya hay.
struct FilasCopia: View {
    static let pregunta = "ajustes.copia.pregunta"

    @Environment(ModeloApp.self) private var app
    /// El selector lo presenta la pantalla entera: si lo presenta una fila y la lista cambia mientras
    /// se abre, el selector se queda sin responder.
    @Binding var eligiendo: Bool
    let elegido: FicheroElegido?

    @State private var documento: DocumentoCopia?
    @State private var exportando = false
    @State private var pendiente: Pendiente?
    @State private var mensaje: Mensaje?

    private struct Pendiente {
        var datos: Data
        var resumen: ResumenCopia
    }

    private struct Mensaje: Equatable {
        var texto: String
        var error = false
    }

    var body: some View {
        Button(L("exportar.boton")) { exportar() }
            .accessibilityIdentifier("ajustes.exportar")
            .fileExporter(
                isPresented: $exportando, document: documento, contentType: .json,
                defaultFilename: app.nucleo.nombreDeCopia(fecha: app.hoy)
            ) { resultado in
                documento = nil
                switch resultado {
                case .success: mensaje = Mensaje(texto: L("exportar.hecho"))
                case .failure: mensaje = Mensaje(texto: L("exportar.error"), error: true)
                }
            }
        Button(L("importar.boton")) { eligiendo = true }
            .accessibilityIdentifier("ajustes.importar")
            .onChange(of: elegido) { _, nuevo in
            guard let nuevo else { return }
            if let url = nuevo.url {
                preparar(url)
            } else {
                mensaje = Mensaje(texto: ErrorImportacion.ilegible.texto, error: true)
            }
        }
        // Lo que trae se enseña en la lista y no en un aviso: iOS descarta un aviso que llega mientras
        // el selector todavía se está cerrando, y la copia elegida se quedaba sin respuesta.
        if let copia = pendiente {
            VStack(alignment: .leading, spacing: 4) {
                Text(L("importar.pregunta")).font(.headline)
                Text(LP("importar.resumen", copia.resumen.solicitudes) + " "
                     + (copia.resumen.traePerfil && app.nucleo.perfil() == nil ? L("importar.traePerfil") + " " : "")
                     + L("importar.noSustituye"))
                    .font(.subheadline)
                    .foregroundStyle(Color.secundario)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ajustes.copia.resumen")
            Button(L("importar.confirmar")) { importar(copia.datos) }
                .fontWeight(.semibold)
                .id(Self.pregunta)
                .accessibilityIdentifier("ajustes.copia.confirmar")
            Button(L("comun.cancelar"), role: .cancel) { pendiente = nil }
        }
        if let mensaje {
            Group {
                if mensaje.error {
                    AvisoError(mensaje.texto)
                } else {
                    Label(mensaje.texto, systemImage: "checkmark.circle")
                }
            }
            .accessibilityIdentifier("ajustes.copia.mensaje")
        }
    }

    private func exportar() {
        guard let listo = app.exportar() else {
            mensaje = Mensaje(texto: L("exportar.error"), error: true)
            return
        }
        documento = listo
        exportando = true
    }

    private func preparar(_ url: URL) {
        pendiente = nil
        defer { CopiaTemporal.borrar(url) }
        do {
            let datos = try LectorCopia.leer(url)
            pendiente = Pendiente(datos: datos, resumen: try app.nucleo.leerCopia(datos))
            mensaje = nil
        } catch {
            mensaje = Mensaje(texto: ((error as? ErrorImportacion) ?? .ilegible).texto, error: true)
        }
    }

    private func importar(_ datos: Data) {
        pendiente = nil
        switch app.importar(datos) {
        case let .success(r):
            var partes = [LP("importar.anadidas", r.anadidas)]
            if r.duplicadas > 0 { partes.append(LP("importar.duplicadas", r.duplicadas)) }
            if r.renumeradas > 0 { partes.append(LP("importar.renumeradas", r.renumeradas)) }
            mensaje = Mensaje(texto: partes.joined(separator: " "))
        case let .failure(error):
            mensaje = Mensaje(texto: error.texto, error: true)
        }
    }
}
