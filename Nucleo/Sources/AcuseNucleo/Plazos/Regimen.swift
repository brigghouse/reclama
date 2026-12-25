import Foundation

/// Norma que se cita en la carta y que fija la autoridad de control.
public enum Regimen: String, Codable, CaseIterable, Sendable {
    /// Reglamento (UE) 2016/679.
    case rgpdUE
    /// UK GDPR (Reino Unido).
    case ukGDPR

    /// Parte del nombre de fichero de las plantillas: `acceso.rgpd.es.txt`, `acceso.uk.en.txt`.
    public var codigoPlantilla: String {
        switch self {
        case .rgpdUE: return "rgpd"
        case .ukGDPR: return "uk"
        }
    }
}

/// Derechos que cubre el MVP (PLAN, apartado 0).
public enum Derecho: String, Codable, CaseIterable, Sendable {
    case acceso
    case rectificacion
    case supresion
    case oposicion

    /// Artículo que lo regula; coincide en el RGPD y en el UK GDPR.
    public var articulo: Int {
        switch self {
        case .acceso: return 15
        case .rectificacion: return 16
        case .supresion: return 17
        case .oposicion: return 21
        }
    }
}

/// Respuesta a «¿Dónde vives?» de la bienvenida.
public enum PaisUsuario: String, Codable, CaseIterable, Sendable {
    case espana
    case reinoUnido
    case otroUE

    public var regimenPorDefecto: Regimen {
        self == .reinoUnido ? .ukGDPR : .rgpdUE
    }

    public var idiomaCartaPorDefecto: IdiomaCarta {
        self == .espana ? .es : .en
    }

    /// Código de `relevant-countries` de la base de empresas; `nil` si no hay uno propio.
    public var codigoPais: String? {
        switch self {
        case .espana: return "es"
        case .reinoUnido: return "gb"
        case .otroUE: return nil
        }
    }
}

/// Idioma en que se redacta la carta (independiente del idioma de la interfaz).
public enum IdiomaCarta: String, Codable, CaseIterable, Sendable {
    case es
    case en
}
