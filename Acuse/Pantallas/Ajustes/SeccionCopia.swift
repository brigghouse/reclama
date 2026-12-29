import SwiftUI
import UniformTypeIdentifiers

/// Lo que ha salido del selector de Archivos; sin dirección, si ha fallado.
struct FicheroElegido: Equatable {
    var id = UUID()
    var url: URL?
}

/// Lo que está a medias al exportar o importar. Vive en la pantalla y no en las filas: con letra grande la
/// lista descarta las filas que salen de la vista, y con ellas se perdía la copia que esperaba respuesta.
@MainActor @Observable
final class EstadoCopia {
    struct Pendiente {
        var datos: Data
        var resumen: ResumenCopia
    }

    struct Mensaje: Equatable {
        var texto: String
        var error = false
    }

    var documento: DocumentoCopia?
    var exportando = false
    var pendiente: Pendiente?
    var mensaje: Mensaje?

    func exportar(_ app: ModeloApp) {
        guard let listo = app.exportar() else {
            mensaje = Mensaje(texto: L("exportar.error"), error: true)
            return
        }
        documento = listo
        exportando = true
    }

    func exportada(_ bien: Bool) {
        documento = nil
        mensaje = bien ? Mensaje(texto: L("exportar.hecho")) : Mensaje(texto: L("exportar.error"), error: true)
    }

    func preparar(_ elegido: FicheroElegido, _ app: ModeloApp) {
        pendiente = nil
        guard let url = elegido.url else {
            mensaje = Mensaje(texto: ErrorImportacion.ilegible.texto, error: true)
            return
        }
        defer { CopiaTemporal.borrar(url) }
        do {
            let datos = try LectorCopia.leer(url)
            pendiente = Pendiente(datos: datos, resumen: try app.nucleo.leerCopia(datos))
            mensaje = nil
        } catch {
            mensaje = Mensaje(texto: ((error as? ErrorImportacion) ?? .ilegible).texto, error: true)
        }
    }

    func importar(_ app: ModeloApp) {
        guard let datos = pendiente?.datos else { return }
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

/// Exportar e importar el registro (PLAN.md 4.3). La copia se valida y se enseña lo que trae antes
/// de mezclarla; nunca sustituye lo que ya hay.
struct FilasCopia: View {
    static let pregunta = "ajustes.copia.pregunta"

    @Environment(ModeloApp.self) private var app
    /// El selector lo presenta la pantalla entera: si lo presenta una fila y la lista cambia mientras
    /// se abre, el selector se queda sin responder.
    @Binding var eligiendo: Bool
    let copia: EstadoCopia

    var body: some View {
        Button(L("exportar.boton")) { copia.exportar(app) }
            .accessibilityIdentifier("ajustes.exportar")
        Button(L("importar.boton")) { eligiendo = true }
            .accessibilityIdentifier("ajustes.importar")
        // Lo que trae se enseña en la lista y no en un aviso: iOS descarta un aviso que llega mientras
        // el selector todavía se está cerrando, y la copia elegida se quedaba sin respuesta.
        if let pendiente = copia.pendiente {
            VStack(alignment: .leading, spacing: 4) {
                Text(L("importar.pregunta")).font(.headline)
                Text(LP("importar.resumen", pendiente.resumen.solicitudes) + " "
                     + (pendiente.resumen.traePerfil && app.nucleo.perfil() == nil ? L("importar.traePerfil") + " " : "")
                     + L("importar.noSustituye"))
                    .font(.subheadline)
                    .foregroundStyle(Color.secundario)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ajustes.copia.resumen")
            Button(L("importar.confirmar")) { copia.importar(app) }
                .fontWeight(.semibold)
                .id(Self.pregunta)
                .accessibilityIdentifier("ajustes.copia.confirmar")
            Button(L("comun.cancelar"), role: .cancel) { copia.pendiente = nil }
        }
        if let mensaje = copia.mensaje {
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
}
