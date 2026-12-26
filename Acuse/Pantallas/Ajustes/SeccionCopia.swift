import SwiftUI
import UniformTypeIdentifiers

/// Exportar e importar el registro (PLAN.md 4.3). La copia se valida y se enseña lo que trae antes
/// de mezclarla; nunca sustituye lo que ya hay.
struct SeccionCopia: View {
    @Environment(ModeloApp.self) private var app

    @State private var documento: DocumentoCopia?
    @State private var exportando = false
    @State private var eligiendo = false
    @State private var pendiente: Pendiente?
    @State private var confirmando = false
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
        VStack(alignment: .leading, spacing: 4) {
            BotonTexto(L("exportar.boton"), id: "ajustes.exportar") { exportar() }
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
            BotonTexto(L("importar.boton"), id: "ajustes.importar") {
                mensaje = nil
                eligiendo = true
            }
            .fileImporter(isPresented: $eligiendo, allowedContentTypes: [.json]) { resultado in
                switch resultado {
                case let .success(url): preparar(url)
                case .failure: mensaje = Mensaje(texto: ErrorImportacion.ilegible.texto, error: true)
                }
            }
            .confirmationDialog(
                L("importar.pregunta"), isPresented: $confirmando, titleVisibility: .visible, presenting: pendiente
            ) { copia in
                Button(L("importar.confirmar")) { importar(copia.datos) }
                Button(L("comun.cancelar"), role: .cancel) { pendiente = nil }
            } message: { copia in
                Text(LP("importar.resumen", copia.resumen.solicitudes) + " "
                     + (copia.resumen.traePerfil && app.nucleo.perfil() == nil ? L("importar.traePerfil") + " " : "")
                     + L("importar.noSustituye"))
            }
            Text(L("exportar.nota"))
                .texto(.nota, .tinta2)
                .fixedSize(horizontal: false, vertical: true)
            if let mensaje {
                Aviso(mensaje.texto, error: mensaje.error)
                    .accessibilityIdentifier("ajustes.copia.mensaje")
                    .padding(.top, 8)
            }
        }
    }

    private func exportar() {
        mensaje = nil
        guard let listo = app.exportar() else {
            mensaje = Mensaje(texto: L("exportar.error"), error: true)
            return
        }
        documento = listo
        exportando = true
    }

    private func preparar(_ url: URL) {
        do {
            let datos = try LectorCopia.leer(url)
            pendiente = Pendiente(datos: datos, resumen: try app.nucleo.leerCopia(datos))
            confirmando = true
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
