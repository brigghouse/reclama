import Foundation

public enum TipoCarta: String, Codable, CaseIterable, Sendable {
    case acceso
    case rectificacion
    case supresion
    case oposicion
    case reiteracion

    public init(_ derecho: Derecho) {
        switch derecho {
        case .acceso: self = .acceso
        case .rectificacion: self = .rectificacion
        case .supresion: self = .supresion
        case .oposicion: self = .oposicion
        }
    }
}

/// Datos con los que se rellena una carta. Los textos vacíos son «sin dato».
public struct ContextoCarta: Equatable, Sendable {
    public var fecha: Date
    public var nombre: String
    public var correo: String
    public var direccion: String
    public var otrosDatos: String
    public var destinatario: String
    public var marcas: [String]
    public var datoIncorrecto: String
    public var datoCorrecto: String
    /// Supresión: vacío significa «todos mis datos».
    public var datosASuprimir: String
    public var publicidadDirecta: Bool
    public var motivo: String
    public var fechaSolicitud: Date?
    public var numeroRegistro: String
    public var derechoOriginal: Derecho?
    /// Reiteración: la empresa comunicó una prórroga, así que lo vencido no es «un mes».
    public var prorrogada = false

    public init(
        fecha: Date,
        nombre: String,
        destinatario: String,
        correo: String = "",
        direccion: String = "",
        otrosDatos: String = "",
        marcas: [String] = [],
        datoIncorrecto: String = "",
        datoCorrecto: String = "",
        datosASuprimir: String = "",
        publicidadDirecta: Bool = false,
        motivo: String = "",
        fechaSolicitud: Date? = nil,
        numeroRegistro: String = "",
        derechoOriginal: Derecho? = nil
    ) {
        self.fecha = fecha
        self.nombre = nombre
        self.destinatario = destinatario
        self.correo = correo
        self.direccion = direccion
        self.otrosDatos = otrosDatos
        self.marcas = marcas
        self.datoIncorrecto = datoIncorrecto
        self.datoCorrecto = datoCorrecto
        self.datosASuprimir = datosASuprimir
        self.publicidadDirecta = publicidadDirecta
        self.motivo = motivo
        self.fechaSolicitud = fechaSolicitud
        self.numeroRegistro = numeroRegistro
        self.derechoOriginal = derechoOriginal
    }

    public init(fecha: Date, perfil: Perfil, empresa: Empresa) {
        self.init(
            fecha: fecha,
            nombre: perfil.nombre,
            destinatario: empresa.nombre,
            correo: perfil.correo,
            direccion: perfil.direccion,
            otrosDatos: perfil.otrosDatos,
            marcas: empresa.marcas
        )
    }

    private static func limpio(_ texto: String) -> String {
        texto.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Texto con que se cita un derecho en la carta de reiteración.
    public static func derechoCitado(_ derecho: Derecho, regimen: Regimen, idioma: IdiomaCarta) -> String {
        switch idioma {
        case .es:
            let norma = regimen == .ukGDPR ? "UK GDPR" : "RGPD"
            let nombre: String
            switch derecho {
            case .acceso: nombre = "derecho de acceso"
            case .rectificacion: nombre = "derecho de rectificación"
            case .supresion: nombre = "derecho de supresión"
            case .oposicion: nombre = "derecho de oposición"
            }
            return "\(nombre) (artículo \(derecho.articulo) del \(norma))"
        case .en:
            let norma = regimen == .ukGDPR ? "UK GDPR" : "GDPR"
            let nombre: String
            switch derecho {
            case .acceso: nombre = "right of access"
            case .rectificacion: nombre = "right to rectification"
            case .supresion: nombre = "right to erasure"
            case .oposicion: nombre = "right to object"
            }
            return "\(nombre) (Article \(derecho.articulo) \(norma))"
        }
    }

    /// Valores de las variables `{{...}}` de las plantillas.
    public func valores(regimen: Regimen, idioma: IdiomaCarta, calendario: Calendar) -> [String: String] {
        let direccionLimpia = Self.limpio(direccion)
        let enUnaLinea = direccionLimpia
            .split(whereSeparator: { $0 == "\n" || $0 == "\r" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
        return [
            "fecha": FechaTexto.larga(fecha, idioma: idioma, calendario: calendario),
            "nombre": Self.limpio(nombre),
            "correo": Self.limpio(correo),
            "direccion": direccionLimpia,
            "direccion_linea": enUnaLinea,
            "otros_datos": Self.limpio(otrosDatos),
            "destinatario": Self.limpio(destinatario),
            "marcas": marcas.map(Self.limpio).filter { !$0.isEmpty }.joined(separator: ", "),
            "dato_incorrecto": Self.limpio(datoIncorrecto),
            "dato_correcto": Self.limpio(datoCorrecto),
            "datos_a_suprimir": Self.limpio(datosASuprimir),
            "motivo": Self.limpio(motivo),
            "fecha_solicitud": fechaSolicitud.map { FechaTexto.larga($0, idioma: idioma, calendario: calendario) } ?? "",
            "numero_registro": Self.limpio(numeroRegistro),
            "derecho_citado": derechoOriginal.map { Self.derechoCitado($0, regimen: regimen, idioma: idioma) } ?? "",
        ]
    }

    /// Valores de las condiciones `[[si ...]]`.
    public var condiciones: [String: Bool] {
        let hayMotivo = !Self.limpio(motivo).isEmpty
        let suprimirTodo = Self.limpio(datosASuprimir).isEmpty
        return [
            "tiene_marcas": marcas.contains { !Self.limpio($0).isEmpty },
            "tiene_otros_datos": !Self.limpio(otrosDatos).isEmpty,
            "tiene_direccion": !Self.limpio(direccion).isEmpty,
            "tiene_correo": !Self.limpio(correo).isEmpty,
            "suprimir_todo": suprimirTodo,
            "suprimir_parte": !suprimirTodo,
            "publicidad_directa": publicidadDirecta,
            "oposicion_general": !publicidadDirecta,
            "tiene_motivo": !publicidadDirecta && hayMotivo,
            "prorrogada": prorrogada,
            "sin_prorroga": !prorrogada,
        ]
    }
}

/// Acceso a los 20 ficheros de plantilla: `<tipo>.<rgpd|uk>.<es|en>.txt`.
public struct Plantillas: Sendable {
    private let directorio: URL?
    private let rutaBundle: URL?

    /// Plantillas en una carpeta (pruebas y herramientas).
    public init(directorio: URL) {
        self.directorio = directorio
        self.rutaBundle = nil
    }

    /// Plantillas en la raíz de recursos de un paquete (la app).
    public init(bundle: Bundle) {
        self.directorio = nil
        self.rutaBundle = bundle.resourceURL
    }

    public static func nombreFichero(_ tipo: TipoCarta, regimen: Regimen, idioma: IdiomaCarta) -> String {
        "\(tipo.rawValue).\(regimen.codigoPlantilla).\(idioma.rawValue).txt"
    }

    public func texto(_ tipo: TipoCarta, regimen: Regimen, idioma: IdiomaCarta) throws -> String {
        let nombre = Self.nombreFichero(tipo, regimen: regimen, idioma: idioma)
        var candidatas: [URL] = []
        if let directorio { candidatas.append(directorio.appendingPathComponent(nombre)) }
        if let rutaBundle {
            candidatas.append(rutaBundle.appendingPathComponent(nombre))
            candidatas.append(rutaBundle.appendingPathComponent("plantillas").appendingPathComponent(nombre))
        }
        for url in candidatas {
            if let datos = try? Data(contentsOf: url), let texto = String(data: datos, encoding: .utf8) {
                return texto
            }
        }
        throw ErrorPlantilla.plantillaNoEncontrada(nombre)
    }

    public func carta(
        _ tipo: TipoCarta,
        regimen: Regimen,
        idioma: IdiomaCarta,
        contexto: ContextoCarta,
        calendario: Calendar
    ) throws -> Carta {
        try MotorPlantillas.resolver(
            plantilla: try texto(tipo, regimen: regimen, idioma: idioma),
            valores: contexto.valores(regimen: regimen, idioma: idioma, calendario: calendario),
            condiciones: contexto.condiciones
        )
    }

    /// Carta de reiteración de una solicitud ya enviada, en su mismo régimen e idioma. Firma quien
    /// firmó la original; `perfil` solo se usa si la solicitud no lo guarda.
    public func reiteracion(de solicitud: Solicitud, perfil: Perfil, fecha: Date, calendario: Calendar) throws -> Carta {
        let perfil = solicitud.remitente ?? perfil
        var contexto = ContextoCarta(
            fecha: fecha,
            nombre: perfil.nombre,
            destinatario: solicitud.destinatarioNombre,
            correo: perfil.correo,
            direccion: perfil.direccion,
            otrosDatos: perfil.otrosDatos
        )
        contexto.fechaSolicitud = solicitud.fechaEnvio ?? solicitud.fechaCreacion
        contexto.numeroRegistro = solicitud.numeroRegistro
        contexto.derechoOriginal = solicitud.derecho
        contexto.prorrogada = solicitud.prorrogada
        return try carta(.reiteracion, regimen: solicitud.regimen, idioma: solicitud.idiomaCarta, contexto: contexto, calendario: calendario)
    }
}
