import Foundation

// Tipos que usa la interfaz. Los nombres y casos de las enumeraciones siguen PLAN.md 4.1 para
// que `NucleoReal` los convierta a los del paquete `AcuseNucleo` caso a caso.

enum Derecho: String, Codable, CaseIterable, Sendable, Identifiable {
    case acceso, rectificacion, supresion, oposicion

    var id: String { rawValue }

    var articulo: Int {
        switch self {
        case .acceso: 15
        case .rectificacion: 16
        case .supresion: 17
        case .oposicion: 21
        }
    }

    var nombre: String { L("derecho.\(rawValue).nombre") }
    var titulo: String { L("derecho.\(rawValue).titulo") }
    var frase: String { L("derecho.\(rawValue).frase") }
}

enum Regimen: String, Codable, CaseIterable, Sendable {
    case rgpdUE, ukGDPR

    var nombre: String { self == .rgpdUE ? L("regimen.rgpd.corto") : L("regimen.uk.corto") }
}

enum Estado: String, Codable, CaseIterable, Sendable {
    case borrador, enviada, esperandoUsuario, respondida, cerrada
}

enum Canal: String, Codable, CaseIterable, Sendable {
    case correo, formulario, postal, otro

    var nombre: String { L("canal.\(rawValue)") }
}

enum TipoEvento: String, Codable, CaseIterable, Sendable {
    case creada, enviada, pidenIdentificacion, pidenAclaracion, usuarioContesta
    case prorrogaComunicada, respuesta, reiteracionEnviada, reclamacionAnotada, cerrada, reabierta, nota

    var titulo: String { L("evento.\(rawValue)") }
}

enum Resultado: String, Codable, CaseIterable, Sendable {
    case satisfactoria, insatisfactoria, sinRespuesta
}

/// Lo que el usuario puede anotar en «Me han respondido» (P6).
enum TipoRespuesta: String, CaseIterable, Sendable, Identifiable {
    case satisfactoria, insatisfactoria, pidenIdentificacion, pidenAclaracion, prorroga

    var id: String { rawValue }
    var titulo: String { L("respuesta.\(rawValue).titulo") }
    var frase: String { L("respuesta.\(rawValue).frase") }
}

enum EstadoDePlazo: String, Sendable {
    case enPlazo, venceHoy, vencida, sinPlazo
}

/// País elegido en la bienvenida: fija régimen e idioma de carta por defecto.
enum Pais: String, CaseIterable, Sendable, Identifiable {
    case es, gb, ue

    var id: String { rawValue }
    var nombre: String { L("pais.\(rawValue)") }
    var regimen: Regimen { self == .gb ? .ukGDPR : .rgpdUE }
    var idiomaCarta: String { self == .gb ? "en" : "es" }

    /// El país según la región del iPhone, para no preguntarlo en blanco. `nil` si no es ninguno.
    static func sugerido(region: String? = Locale.current.region?.identifier) -> Pais? {
        guard let region else { return nil }
        switch region {
        case "ES": return .es
        case "GB": return .gb
        default: return otrosEEE.contains(region) ? .ue : nil
        }
    }

    private static let otrosEEE: Set<String> = [
        "AT", "BE", "BG", "CY", "CZ", "DE", "DK", "EE", "FI", "FR", "GR", "HR", "HU", "IE", "IS", "IT", "LI",
        "LT", "LU", "LV", "MT", "NL", "NO", "PL", "PT", "RO", "SE", "SI", "SK",
    ]
}

struct FichaEvento: Identifiable, Codable, Sendable, Hashable {
    var id = UUID()
    var fecha: Date
    var tipo: TipoEvento
    var nota: String = ""
}

/// Copia de valor de una solicitud, con los campos de PLAN.md 4.1.
struct FichaSolicitud: Identifiable, Codable, Sendable, Hashable {
    var id = UUID()
    var numeroRegistro: String
    var derecho: Derecho
    var regimen: Regimen
    var estado: Estado = .borrador
    var destinatarioSlug: String?
    var destinatarioNombre: String = ""
    var destinatarioCorreo: String?
    var destinatarioDireccion: String?
    var destinatarioFormulario: URL?
    var canal: Canal = .correo
    var idiomaCarta: String = "es"
    var asunto: String = ""
    var cuerpo: String = ""
    var cuerpoEditado = false
    var fechaCreacion: Date
    var fechaEnvio: Date?
    var fechaBase: Date?
    var prorrogada = false
    var recordatorioActivo = false
    var resultado: Resultado?
    var notas: String = ""
    var eventos: [FichaEvento] = []
    /// Quién firma la carta: sirve para reiterarla aunque no se recuerden «Mis datos».
    var remitente: FichaPerfil?
    /// Solo en borradores: lo elegido para redactar la carta.
    var detalles: FichaDetalles?

    var nombreVisible: String { destinatarioNombre.isEmpty ? L("registro.sinDestinatario") : destinatarioNombre }
}

/// Plazo calculado de una solicitud en un día dado. No se guarda.
struct InfoPlazo: Sendable, Equatable {
    var estado: EstadoDePlazo
    var vencimiento: Date?
    /// Días que quedan (en plazo) o días de retraso (vencida).
    var dias: Int = 0
}

struct FichaEmpresa: Identifiable, Sendable, Hashable {
    var slug: String
    var nombre: String
    var marcas: [String] = []
    var correo: String?
    var direccion: String?
    var formulario: URL?
    var canalSugerido: Canal = .correo
    var necesitaID = false
    var camposRequeridos: [String] = []

    var id: String { slug }
}

struct FichaPerfil: Codable, Sendable, Hashable {
    var nombre = ""
    var correo = ""
    var direccion = ""
    var otrosDatos = ""

    var vacio: Bool { nombre.isEmpty && correo.isEmpty && direccion.isEmpty && otrosDatos.isEmpty }
}

/// Lo que hace falta para redactar una carta.
struct ContextoCarta: Sendable, Equatable {
    var derecho: Derecho = .acceso
    var regimen: Regimen = .rgpdUE
    var idioma: String = "es"
    var fecha = Date()
    var remitente = FichaPerfil()
    var destinatarioNombre = ""
    var destinatarioDireccion = ""
    var marcas: [String] = []
    var datoIncorrecto = ""
    var datoCorrecto = ""
    var suprimirTodo = true
    var datosASuprimir = ""
    var publicidadDirecta = true
    var motivo = ""
}

struct Carta: Sendable, Equatable {
    var asunto: String
    var cuerpo: String
}

struct FuenteGuia: Codable, Sendable, Hashable, Identifiable {
    var titulo: String
    var url: URL
    var id: URL { url }
    var dominio: String { url.host ?? url.absoluteString }
}

struct FichaGuia: Identifiable, Sendable, Hashable {
    var id: String
    var titulo: String
    var cuerpo: String
    var fuentes: [FuenteGuia]
    var fechaRevision: Date
    var verificada: Bool
}

struct MetaDirectorio: Sendable, Equatable {
    var commit: String
    var fecha: String
    var total: Int
}

enum ErrorAcuse: Error, Sendable, Equatable {
    case transicionInvalida
    case noExiste
    case almacen(String)
    case plantilla(String)
}

/// Lo que se eligió al redactar un borrador; hace falta para volver a redactarlo igual.
struct FichaDetalles: Codable, Sendable, Hashable {
    var marcas: [String] = []
    var datoIncorrecto = ""
    var datoCorrecto = ""
    var suprimirTodo = true
    var datosASuprimir = ""
    var publicidadDirecta = true
    var motivo = ""
    var cartaAnterior = false
}

/// Lo que trae una copia, para enseñarlo antes de importarla.
struct ResumenCopia: Sendable, Equatable {
    var fecha: Date
    var solicitudes: Int
    var traePerfil: Bool
}

struct ResumenImportacion: Sendable, Equatable {
    var anadidas: Int
    var duplicadas: Int
    var renumeradas: Int
    var perfilImportado: Bool
}

/// Por qué no se puede importar un fichero. Cada caso tiene su texto.
enum ErrorImportacion: String, Error, Equatable, Sendable {
    case demasiadoGrande, noEsCopia, versionNueva, danada, ilegible

    var texto: String { L("importar.error.\(rawValue)") }
}
