import Foundation

public enum ErrorAlmacen: Error, Equatable, Sendable {
    case noExiste(UUID)
    /// El fichero existe pero no se puede leer. No se sobrescribe.
    case ficheroDanado
    case versionNoCompatible(Int)
}

/// Persistencia local de solicitudes, perfil y numeración en un único fichero JSON.
///
/// Síncrona y no `Sendable`: se crea y se usa desde un solo actor (en la app, el principal).
/// Cada cambio se guarda en el momento con escritura atómica; en iOS el fichero lleva
/// protección completa (cifrado con el dispositivo bloqueado).
public final class AlmacenSolicitudes {
    static let versionFichero = 1

    struct Contenido: Codable, Equatable {
        var version: Int = AlmacenSolicitudes.versionFichero
        var solicitudes: [Solicitud] = []
        var perfil: Perfil?
        var numerador = NumeradorRegistro()
    }

    private struct Cabecera: Decodable {
        let version: Int
    }

    public let url: URL?
    private var contenido = Contenido()

    /// - Parameter url: fichero del almacén; `nil` lo deja en memoria (pruebas).
    public init(url: URL?) throws {
        self.url = url
        guard let url, FileManager.default.fileExists(atPath: url.path) else { return }
        guard let datos = try? Data(contentsOf: url) else { throw ErrorAlmacen.ficheroDanado }
        let decodificador = Codificacion.decodificador()
        guard let cabecera = try? decodificador.decode(Cabecera.self, from: datos) else {
            throw ErrorAlmacen.ficheroDanado
        }
        guard cabecera.version == Self.versionFichero else {
            throw ErrorAlmacen.versionNoCompatible(cabecera.version)
        }
        guard var leido = try? decodificador.decode(Contenido.self, from: datos) else {
            throw ErrorAlmacen.ficheroDanado
        }
        for solicitud in leido.solicitudes {
            leido.numerador.registrar(solicitud.numeroRegistro)
        }
        contenido = leido
    }

    /// `Application Support/Acuse/almacen.json`. Crea la carpeta si falta.
    public static func urlPorDefecto() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        let carpeta = base.appendingPathComponent("Acuse", isDirectory: true)
        try crearCarpeta(carpeta)
        return carpeta.appendingPathComponent("almacen.json")
    }

    private static func crearCarpeta(_ carpeta: URL) throws {
        #if os(iOS)
        try FileManager.default.createDirectory(
            at: carpeta, withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.complete]
        )
        #else
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        #endif
    }

    // MARK: Lectura

    public var solicitudes: [Solicitud] { contenido.solicitudes }

    public var perfil: Perfil? { contenido.perfil }

    public func solicitud(id: UUID) -> Solicitud? {
        contenido.solicitudes.first { $0.id == id }
    }

    /// Orden del Registro: borradores (el más reciente arriba), después las que tienen el
    /// plazo corriendo por vencimiento, y al final el resto por su último evento.
    public func ordenadasParaRegistro(hoy: Date, calculadora: CalculadoraPlazos) -> [Solicitud] {
        var borradores: [Solicitud] = []
        var conPlazo: [(Solicitud, Date)] = []
        var resto: [(Solicitud, Date)] = []
        for solicitud in contenido.solicitudes {
            if solicitud.estado == .borrador {
                borradores.append(solicitud)
            } else if let plazo = calculadora.plazo(de: solicitud, hoy: hoy) {
                conPlazo.append((solicitud, plazo.vencimiento))
            } else {
                resto.append((solicitud, solicitud.eventos.map(\.fecha).max() ?? solicitud.fechaCreacion))
            }
        }
        borradores.sort { ($0.fechaCreacion, $0.numeroRegistro) > ($1.fechaCreacion, $1.numeroRegistro) }
        conPlazo.sort { ($0.1, $0.0.numeroRegistro) < ($1.1, $1.0.numeroRegistro) }
        resto.sort { a, b in
            let pa = a.0.estado == .cerrada ? 1 : 0, pb = b.0.estado == .cerrada ? 1 : 0
            if pa != pb { return pa < pb }
            if a.1 != b.1 { return a.1 > b.1 }
            return a.0.numeroRegistro < b.0.numeroRegistro
        }
        return borradores + conPlazo.map(\.0) + resto.map(\.0)
    }

    // MARK: Escritura

    /// Crea un borrador: asigna el número de registro y anota el evento «creada».
    @discardableResult
    public func crearBorrador(
        _ nueva: NuevaSolicitud, fecha: Date, calendario: Calendar, id: UUID = UUID()
    ) throws -> Solicitud {
        var copia = contenido
        let numero = copia.numerador.siguiente(fecha: fecha, calendario: calendario)
        let solicitud = Solicitud(
            id: id,
            numeroRegistro: numero,
            derecho: nueva.derecho,
            regimen: nueva.regimen,
            estado: .borrador,
            destinatarioSlug: nueva.destinatarioSlug,
            destinatarioNombre: nueva.destinatarioNombre,
            destinatarioCorreo: nueva.destinatarioCorreo,
            destinatarioDireccion: nueva.destinatarioDireccion,
            destinatarioFormulario: nueva.destinatarioFormulario,
            canal: nueva.canal,
            idiomaCarta: nueva.idiomaCarta,
            asunto: nueva.asunto,
            cuerpo: nueva.cuerpo,
            cuerpoEditado: nueva.cuerpoEditado,
            fechaCreacion: fecha,
            eventos: [Evento(fecha: fecha, tipo: .creada)]
        )
        copia.solicitudes.append(solicitud)
        try confirmar(copia)
        return solicitud
    }

    /// Sustituye la solicitud con el mismo `id`. No cambia su número de registro.
    public func guardar(_ solicitud: Solicitud) throws {
        guard let i = contenido.solicitudes.firstIndex(where: { $0.id == solicitud.id }) else {
            throw ErrorAlmacen.noExiste(solicitud.id)
        }
        var copia = contenido
        var nueva = solicitud
        nueva.numeroRegistro = copia.solicitudes[i].numeroRegistro
        copia.solicitudes[i] = nueva
        try confirmar(copia)
    }

    /// Aplica una acción de `MaquinaEstados` y guarda el resultado.
    @discardableResult
    public func aplicar(_ accion: Accion, a id: UUID, nota: String = "") throws -> Solicitud {
        guard let i = contenido.solicitudes.firstIndex(where: { $0.id == id }) else {
            throw ErrorAlmacen.noExiste(id)
        }
        let nueva = try MaquinaEstados.aplicar(accion, a: contenido.solicitudes[i], nota: nota)
        var copia = contenido
        copia.solicitudes[i] = nueva
        try confirmar(copia)
        return nueva
    }

    /// Borra la solicitud y sus eventos. Su número no se vuelve a usar.
    public func eliminar(id: UUID) throws {
        guard contenido.solicitudes.contains(where: { $0.id == id }) else {
            throw ErrorAlmacen.noExiste(id)
        }
        var copia = contenido
        copia.solicitudes.removeAll { $0.id == id }
        try confirmar(copia)
    }

    /// `nil` o un perfil vacío borran «Mis datos».
    public func guardarPerfil(_ perfil: Perfil?) throws {
        var copia = contenido
        copia.perfil = (perfil?.estaVacio ?? true) ? nil : perfil
        try confirmar(copia)
    }

    /// Deja el almacén como recién instalado: sin solicitudes, sin perfil y con la numeración a cero.
    public func borrarTodo() throws {
        try confirmar(Contenido())
    }

    // MARK: Copia

    public func exportar(fecha: Date) throws -> Data {
        try Exportador.datos(solicitudes: contenido.solicitudes, perfil: contenido.perfil, fecha: fecha)
    }

    /// Importa una copia exportada. Si el fichero no es válido no cambia nada.
    @discardableResult
    public func importar(_ datos: Data, calendario: Calendar) throws -> ResultadoImportacion {
        let copia = try Importador.leer(datos)
        var nuevo = contenido
        let resultado = Importador.mezclar(
            copia, en: &nuevo.solicitudes, perfil: &nuevo.perfil, numerador: &nuevo.numerador, calendario: calendario
        )
        try confirmar(nuevo)
        return resultado
    }

    /// Incluye o excluye el almacén de la copia de seguridad del iPhone. Se aplica a la carpeta,
    /// porque la escritura atómica sustituye el fichero. Sin efecto en memoria o fuera de Apple.
    public func excluirDeCopiaDeSeguridad(_ excluir: Bool) throws {
        #if canImport(Darwin)
        guard let url else { return }
        var carpeta = url.deletingLastPathComponent()
        var valores = URLResourceValues()
        valores.isExcludedFromBackup = excluir
        try carpeta.setResourceValues(valores)
        #endif
    }

    // MARK: Disco

    /// Escribe primero y solo si sale bien cambia el estado en memoria.
    private func confirmar(_ nuevo: Contenido) throws {
        if let url {
            let datos = try Codificacion.codificador().encode(nuevo)
            try Self.crearCarpeta(url.deletingLastPathComponent())
            #if os(iOS)
            try datos.write(to: url, options: [.atomic, .completeFileProtection])
            #else
            try datos.write(to: url, options: [.atomic])
            #endif
        }
        contenido = nuevo
    }
}
