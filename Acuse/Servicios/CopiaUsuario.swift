import SwiftUI
import UniformTypeIdentifiers

/// La copia que el usuario guarda donde quiere (Archivos, iCloud Drive…). JSON sin cifrar.
struct DocumentoCopia: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    let datos: Data

    init(datos: Data) {
        self.datos = datos
    }

    init(configuration: ReadConfiguration) throws {
        guard let datos = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.datos = datos
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: datos)
    }
}

/// Lee el fichero elegido sin fiarse de él: ni carpetas ni más de 10 MB en memoria.
enum LectorCopia {
    static let limite = 10 * 1024 * 1024

    static func leer(_ url: URL) throws -> Data {
        let permiso = url.startAccessingSecurityScopedResource()
        defer { if permiso { url.stopAccessingSecurityScopedResource() } }
        guard let valores = try? url.resourceValues(forKeys: [.isRegularFileKey]), valores.isRegularFile == true,
              let fichero = try? FileHandle(forReadingFrom: url)
        else { throw ErrorImportacion.ilegible }
        defer { try? fichero.close() }
        // Un byte de más basta para saber que se pasa, diga lo que diga su tamaño declarado.
        guard let datos = try? fichero.read(upToCount: limite + 1) else { throw ErrorImportacion.noEsCopia }
        guard datos.count <= limite else { throw ErrorImportacion.demasiadoGrande }
        return datos
    }
}
