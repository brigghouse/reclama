import Foundation

public enum TipoCampo: String, Codable, CaseIterable, Sendable {
    case name
    case email
    case address
    case input
    case birthdate
    case textarea

    /// Un tipo desconocido se trata como `input` (PLAN 4.2).
    public init(codigo: String) {
        self = TipoCampo(rawValue: codigo) ?? .input
    }
}

/// Dato que la empresa pide para identificar al solicitante.
public struct CampoRequerido: Equatable, Hashable, Sendable {
    public let desc: String
    public let tipo: TipoCampo
    public let opcional: Bool

    public init(desc: String, tipo: TipoCampo, opcional: Bool = false) {
        self.desc = desc
        self.tipo = tipo
        self.opcional = opcional
    }
}

/// Fiabilidad de la ficha según la base de origen.
public enum Calidad: String, Codable, CaseIterable, Sendable {
    /// `verified`: revisada por una persona contra la fuente.
    case verificada
    /// `tested`: además, alguien recibió respuesta por ese canal.
    case probada
    /// `scraped`: extraída automáticamente, sin revisar.
    case extraida

    init(codigo: String?) {
        switch codigo {
        case "v": self = .verificada
        case "t": self = .probada
        default: self = .extraida
        }
    }

    var codigo: String {
        switch self {
        case .verificada: return "v"
        case .probada: return "t"
        case .extraida: return "s"
        }
    }
}

public enum OrigenEmpresa: String, Codable, CaseIterable, Sendable {
    /// datenanfragen/data (CC0).
    case datenanfragen
    /// Suplemento propio de España y Reino Unido, comprobado en la política oficial.
    case propio
}

/// Ficha de una empresa a la que dirigir una solicitud (PLAN 4.2). Los datos pueden estar
/// desactualizados: la interfaz debe dejar editar el destinatario y recordar al usuario que
/// compruebe la dirección en la política de privacidad de la empresa.
public struct Empresa: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { slug }
    public let slug: String
    public let nombre: String
    public let direccion: String
    public let correo: String?
    public let web: URL?
    public let formulario: URL?
    public let paises: [String]
    public let categorias: [String]
    public let marcas: [String]
    public let canalSugerido: Canal?
    public let necesitaID: Bool
    public let camposRequeridos: [CampoRequerido]
    public let idiomaSolicitud: String?
    public let calidad: Calidad
    public let origen: OrigenEmpresa
    public let fuentes: [URL]
    /// Fecha «AAAA-MM-DD» en que se comprobó la ficha; solo en las propias.
    public let verificado: String?

    public init(
        slug: String,
        nombre: String,
        direccion: String = "",
        correo: String? = nil,
        web: URL? = nil,
        formulario: URL? = nil,
        paises: [String] = ["all"],
        categorias: [String] = [],
        marcas: [String] = [],
        canalSugerido: Canal? = nil,
        necesitaID: Bool = false,
        camposRequeridos: [CampoRequerido] = [],
        idiomaSolicitud: String? = nil,
        calidad: Calidad = .verificada,
        origen: OrigenEmpresa = .datenanfragen,
        fuentes: [URL] = [],
        verificado: String? = nil
    ) {
        self.slug = slug
        self.nombre = nombre
        self.direccion = direccion
        self.correo = correo
        self.web = web
        self.formulario = formulario
        self.paises = paises
        self.categorias = categorias
        self.marcas = marcas
        self.canalSugerido = canalSugerido
        self.necesitaID = necesitaID
        self.camposRequeridos = camposRequeridos
        self.idiomaSolicitud = idiomaSolicitud
        self.calidad = calidad
        self.origen = origen
        self.fuentes = fuentes
        self.verificado = verificado
    }

    /// Canal con el que se abre la carta: el sugerido si la ficha tiene ese dato; si no, el
    /// primero disponible entre correo, formulario y postal.
    public var canalPorDefecto: Canal {
        if let sugerido = canalSugerido {
            switch sugerido {
            case .correo where correo != nil: return .correo
            case .formulario where formulario != nil: return .formulario
            case .postal where !direccion.isEmpty: return .postal
            default: break
            }
        }
        if correo != nil { return .correo }
        if formulario != nil { return .formulario }
        if !direccion.isEmpty { return .postal }
        return .otro
    }

    /// Aplicable a un usuario de ese país: fichas del país y fichas generales (`all`).
    public func aplica(a codigoPais: String?) -> Bool {
        if paises.contains("all") { return true }
        guard let codigoPais else { return false }
        return paises.contains(codigoPais)
    }
}

// MARK: Formato compacto de `empresas.json` (ver herramientas/importar_empresas.py)

extension Empresa: Codable {
    enum Claves: String, CodingKey {
        case s, n, a, e, w, f, p, c, m, t, i, r, l, q, u, o, v
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Claves.self)
        slug = try c.decode(String.self, forKey: .s)
        nombre = try c.decode(String.self, forKey: .n)
        direccion = try c.decodeIfPresent(String.self, forKey: .a) ?? ""
        correo = try c.decodeIfPresent(String.self, forKey: .e)
        web = Self.url(try c.decodeIfPresent(String.self, forKey: .w))
        formulario = Self.url(try c.decodeIfPresent(String.self, forKey: .f))
        paises = try c.decodeIfPresent([String].self, forKey: .p) ?? []
        categorias = try c.decodeIfPresent([String].self, forKey: .c) ?? []
        marcas = try c.decodeIfPresent([String].self, forKey: .m) ?? []
        switch try c.decodeIfPresent(String.self, forKey: .t) {
        case "e": canalSugerido = .correo
        case "f": canalSugerido = .formulario
        case "l": canalSugerido = .postal
        default: canalSugerido = nil
        }
        necesitaID = try c.decodeIfPresent(Bool.self, forKey: .i) ?? false
        var campos: [CampoRequerido] = []
        if var lista = try? c.nestedUnkeyedContainer(forKey: .r) {
            while !lista.isAtEnd {
                var campo = try lista.nestedUnkeyedContainer()
                let desc = try campo.decode(String.self)
                let tipo = try campo.decode(String.self)
                let opcional = campo.isAtEnd ? 0 : try campo.decode(Int.self)
                campos.append(CampoRequerido(desc: desc, tipo: TipoCampo(codigo: tipo), opcional: opcional != 0))
            }
        }
        camposRequeridos = campos
        idiomaSolicitud = try c.decodeIfPresent(String.self, forKey: .l)
        calidad = Calidad(codigo: try c.decodeIfPresent(String.self, forKey: .q))
        origen = (try c.decodeIfPresent(String.self, forKey: .o)) == "p" ? .propio : .datenanfragen
        fuentes = (try c.decodeIfPresent([String].self, forKey: .u) ?? []).compactMap { Self.url($0) }
        verificado = try c.decodeIfPresent(String.self, forKey: .v)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Claves.self)
        try c.encode(slug, forKey: .s)
        try c.encode(nombre, forKey: .n)
        try c.encode(direccion, forKey: .a)
        try c.encodeIfPresent(correo, forKey: .e)
        try c.encodeIfPresent(web?.absoluteString, forKey: .w)
        try c.encodeIfPresent(formulario?.absoluteString, forKey: .f)
        try c.encode(paises, forKey: .p)
        if !categorias.isEmpty { try c.encode(categorias, forKey: .c) }
        if !marcas.isEmpty { try c.encode(marcas, forKey: .m) }
        switch canalSugerido {
        case .correo: try c.encode("e", forKey: .t)
        case .formulario: try c.encode("f", forKey: .t)
        case .postal: try c.encode("l", forKey: .t)
        default: break
        }
        if necesitaID { try c.encode(true, forKey: .i) }
        if !camposRequeridos.isEmpty {
            var lista = c.nestedUnkeyedContainer(forKey: .r)
            for campo in camposRequeridos {
                var trio = lista.nestedUnkeyedContainer()
                try trio.encode(campo.desc)
                try trio.encode(campo.tipo.rawValue)
                try trio.encode(campo.opcional ? 1 : 0)
            }
        }
        try c.encodeIfPresent(idiomaSolicitud, forKey: .l)
        try c.encode(calidad.codigo, forKey: .q)
        if origen == .propio { try c.encode("p", forKey: .o) }
        if !fuentes.isEmpty { try c.encode(fuentes.map(\.absoluteString), forKey: .u) }
        try c.encodeIfPresent(verificado, forKey: .v)
    }

    /// Solo `http` y `https` con anfitrión: un enlace de la base nunca abre otro esquema.
    static func url(_ texto: String?) -> URL? {
        guard let texto, let componentes = URLComponents(string: texto),
              let esquema = componentes.scheme?.lowercased(), esquema == "https" || esquema == "http",
              let anfitrion = componentes.host, !anfitrion.isEmpty
        else { return nil }
        return componentes.url
    }
}

/// Datos de `empresas.meta.json`: de dónde sale la base y cuándo.
public struct MetaEmpresas: Codable, Equatable, Sendable {
    public let commit: String
    public let fechaCommit: String
    public let generado: String
    public let total: Int

    public init(commit: String, fechaCommit: String, generado: String, total: Int) {
        self.commit = commit
        self.fechaCommit = fechaCommit
        self.generado = generado
        self.total = total
    }
}
