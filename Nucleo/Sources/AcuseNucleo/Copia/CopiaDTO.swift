import Foundation

/// Fichero de exportación del usuario (PLAN 4.3): `acuse-copia-AAAA-MM-DD.json`.
public struct CopiaDTO: Codable, Equatable, Sendable {
    public static let versionActual = 1

    public var version: Int
    public var exportado: Date
    public var perfil: Perfil?
    public var solicitudes: [Solicitud]

    public init(version: Int = CopiaDTO.versionActual, exportado: Date, perfil: Perfil?, solicitudes: [Solicitud]) {
        self.version = version
        self.exportado = exportado
        self.perfil = perfil
        self.solicitudes = solicitudes
    }
}

public enum ErrorCopia: Error, Equatable, Sendable {
    /// Más de 10 MB.
    case demasiadoGrande
    case jsonInvalido
    case versionDesconocida(Int)
    case contenidoInvalido(String)
}

public struct ResultadoImportacion: Equatable, Sendable {
    public let anadidas: Int
    /// Ya existían con el mismo `id`; no se tocan.
    public let duplicadas: Int
    /// Importadas con un número de registro nuevo porque el suyo ya estaba en uso.
    public let renumeradas: Int
    public let perfilImportado: Bool

    public init(anadidas: Int, duplicadas: Int, renumeradas: Int, perfilImportado: Bool) {
        self.anadidas = anadidas
        self.duplicadas = duplicadas
        self.renumeradas = renumeradas
        self.perfilImportado = perfilImportado
    }
}

/// Codificación común de los ficheros propios: fechas ISO 8601 y claves ordenadas.
enum Codificacion {
    static func codificador() -> JSONEncoder {
        let c = JSONEncoder()
        c.dateEncodingStrategy = .iso8601
        c.outputFormatting = [.prettyPrinted, .sortedKeys]
        return c
    }

    static func decodificador() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}

public enum Exportador {
    public static func datos(solicitudes: [Solicitud], perfil: Perfil?, fecha: Date) throws -> Data {
        let copia = CopiaDTO(exportado: fecha, perfil: perfil, solicitudes: solicitudes)
        return try Codificacion.codificador().encode(copia)
    }

    public static func nombreFichero(fecha: Date, calendario: Calendar) -> String {
        "acuse-copia-\(FechaTexto.iso(fecha, calendario: calendario)).json"
    }
}

public enum Importador {
    public static let tamanoMaximo = 10 * 1024 * 1024
    public static let maximoSolicitudes = 20_000
    static let maximoEventos = 2_000
    static let maximoCarta = 200_000
    static let maximoCampo = 10_000
    static let maximoNota = 20_000
    /// 1/1/2000 a 1/1/2101.
    static let fechasAdmitidas = Date(timeIntervalSince1970: 946_684_800)...Date(timeIntervalSince1970: 4_133_980_800)
    /// Un número mayor agotaría la numeración de ese año.
    static let maximoNumero = 99_999

    private struct Cabecera: Decodable {
        let version: Int
    }

    /// Valida y decodifica un fichero de copia. No modifica nada.
    public static func leer(_ datos: Data) throws -> CopiaDTO {
        guard datos.count <= tamanoMaximo else { throw ErrorCopia.demasiadoGrande }
        let decodificador = Codificacion.decodificador()
        guard let cabecera = try? decodificador.decode(Cabecera.self, from: datos) else {
            throw ErrorCopia.jsonInvalido
        }
        guard cabecera.version == CopiaDTO.versionActual else {
            throw ErrorCopia.versionDesconocida(cabecera.version)
        }
        var copia: CopiaDTO
        do {
            copia = try decodificador.decode(CopiaDTO.self, from: datos)
        } catch {
            throw ErrorCopia.contenidoInvalido("estructura")
        }
        guard copia.solicitudes.count <= maximoSolicitudes else {
            throw ErrorCopia.contenidoInvalido("solicitudes")
        }
        for solicitud in copia.solicitudes {
            guard solicitud.eventos.count <= maximoEventos else { throw ErrorCopia.contenidoInvalido("eventos") }
            guard solicitud.cuerpo.count <= maximoCarta, solicitud.asunto.count <= 2_000,
                  solicitud.notas.count <= maximoCarta, solicitud.destinatarioNombre.count <= 2_000,
                  (solicitud.destinatarioCorreo?.count ?? 0) <= maximoCampo,
                  (solicitud.destinatarioDireccion?.count ?? 0) <= maximoCampo,
                  solicitud.eventos.allSatisfy({ $0.nota.count <= maximoNota }),
                  cabe(solicitud.remitente), cabe(solicitud.detalles)
            else { throw ErrorCopia.contenidoInvalido("texto") }
            let fechas = [solicitud.fechaCreacion, solicitud.fechaEnvio, solicitud.fechaBase].compactMap { $0 }
                + solicitud.eventos.map(\.fecha)
            guard fechas.allSatisfy({ fechasAdmitidas.contains($0) }) else {
                throw ErrorCopia.contenidoInvalido("fechas")
            }
            // Un estado con plazo y sin fecha de envío no lo produce Acuse y no se podría contar.
            guard solicitud.estado == .borrador || (solicitud.fechaEnvio != nil && solicitud.fechaBase != nil) else {
                throw ErrorCopia.contenidoInvalido("estado")
            }
            if let formulario = solicitud.destinatarioFormulario {
                guard Empresa.url(formulario.absoluteString) != nil else {
                    throw ErrorCopia.contenidoInvalido("formulario")
                }
            }
        }
        // Un destinatario con otra forma no es un correo (podría añadir copias o cabeceras): se
        // descarta. No se rechaza el fichero, porque un borrador a medio escribir puede traerlo.
        for i in copia.solicitudes.indices {
            if let correo = copia.solicitudes[i].destinatarioCorreo, !esCorreo(correo) {
                copia.solicitudes[i].destinatarioCorreo = nil
            }
        }
        guard cabe(copia.perfil) else { throw ErrorCopia.contenidoInvalido("texto") }
        return copia
    }

    private static func cabe(_ p: Perfil?) -> Bool {
        guard let p else { return true }
        return [p.nombre, p.correo, p.direccion, p.otrosDatos].allSatisfy { $0.count <= maximoCampo }
    }

    private static func cabe(_ d: DetallesCarta?) -> Bool {
        guard let d else { return true }
        return d.marcas.count <= 500 && d.marcas.allSatisfy { $0.count <= maximoCampo }
            && [d.datoIncorrecto, d.datoCorrecto, d.datosASuprimir, d.motivo].allSatisfy { $0.count <= maximoNota }
    }

    /// Una sola dirección, sin separadores ni parámetros.
    public static func esCorreo(_ texto: String) -> Bool {
        let partes = texto.split(separator: "@", omittingEmptySubsequences: false)
        guard partes.count == 2, !partes[0].isEmpty, partes[1].contains("."),
              !partes[1].hasPrefix("."), !partes[1].hasSuffix(".")
        else { return false }
        return !texto.unicodeScalars.contains {
            CharacterSet.whitespacesAndNewlines.contains($0) || CharacterSet.controlCharacters.contains($0)
                || ",;:<>()[]\\\"?&".unicodeScalars.contains($0)
        }
    }

    /// Mezcla una copia con lo que ya hay: no duplica por `id`; ante un choque de número de
    /// registro conserva el local y renumera el importado.
    static func mezclar(
        _ copia: CopiaDTO,
        en solicitudes: inout [Solicitud],
        perfil: inout Perfil?,
        numerador: inout NumeradorRegistro,
        calendario: Calendar
    ) -> ResultadoImportacion {
        var ids = Set(solicitudes.map(\.id))
        var numeros = Set(solicitudes.map(\.numeroRegistro))
        var duplicadas = 0

        // Primera pasada: las que conservan su número lo reservan, para que las renumeradas
        // no se lo quiten.
        var nuevas: [(solicitud: Solicitud, conservaNumero: Bool)] = []
        for importada in copia.solicitudes {
            if ids.contains(importada.id) {
                duplicadas += 1
                continue
            }
            ids.insert(importada.id)
            let partes = NumeradorRegistro.partes(de: importada.numeroRegistro)
            let valido = partes.map { (2000...2100).contains($0.anio) && $0.numero <= maximoNumero } ?? false
            let conserva = valido && !numeros.contains(importada.numeroRegistro)
            if conserva {
                numeros.insert(importada.numeroRegistro)
                numerador.registrar(importada.numeroRegistro)
            }
            nuevas.append((importada, conserva))
        }

        // Segunda pasada: número nuevo para las que chocan o traen uno sin la forma AAAA/NNNN.
        var renumeradas = 0
        for (importada, conserva) in nuevas {
            var solicitud = importada
            // Identificadores de evento repetidos descolocan el historial.
            var vistos = Set<UUID>()
            for i in solicitud.eventos.indices where !vistos.insert(solicitud.eventos[i].id).inserted {
                solicitud.eventos[i].id = UUID()
            }
            if solicitud.estado != .borrador { solicitud.detalles = nil }
            if !conserva {
                repeat {
                    solicitud.numeroRegistro = numerador.siguiente(fecha: solicitud.fechaCreacion, calendario: calendario)
                } while numeros.contains(solicitud.numeroRegistro)
                numeros.insert(solicitud.numeroRegistro)
                renumeradas += 1
            }
            solicitudes.append(solicitud)
        }
        let anadidas = nuevas.count

        var perfilImportado = false
        if perfil == nil, let nuevo = copia.perfil, !nuevo.estaVacio {
            perfil = nuevo
            perfilImportado = true
        }
        return ResultadoImportacion(anadidas: anadidas, duplicadas: duplicadas, renumeradas: renumeradas, perfilImportado: perfilImportado)
    }
}
