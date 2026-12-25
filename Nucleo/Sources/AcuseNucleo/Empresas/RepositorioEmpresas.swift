import Foundation

public enum ErrorEmpresas: Error, Equatable, Sendable {
    case recursoNoEncontrado(String)
    case formatoInvalido(String)
}

/// Base de empresas de solo lectura: la de datenanfragen/data más el suplemento propio.
public struct RepositorioEmpresas: Sendable {
    public let empresas: [Empresa]
    public let meta: MetaEmpresas?
    public let buscador: Buscador
    private let porSlug: [String: Int]

    /// - Parameters:
    ///   - datos: contenido de `empresas.json`.
    ///   - propias: contenido de `empresas-propias.json`. Ante un `slug` repetido gana la de
    ///     `datos` (las pruebas garantizan que no hay choques).
    ///   - meta: contenido de `empresas.meta.json`.
    public init(datos: Data, propias: Data? = nil, meta: Data? = nil) throws {
        let decodificador = JSONDecoder()
        var todas: [Empresa]
        do {
            todas = try decodificador.decode([Empresa].self, from: datos)
        } catch {
            throw ErrorEmpresas.formatoInvalido("empresas.json")
        }
        var vistos = Set(todas.map(\.slug))
        if let propias {
            let suplemento: [Empresa]
            do {
                suplemento = try decodificador.decode([Empresa].self, from: propias)
            } catch {
                throw ErrorEmpresas.formatoInvalido("empresas-propias.json")
            }
            for empresa in suplemento where !vistos.contains(empresa.slug) {
                vistos.insert(empresa.slug)
                todas.append(empresa)
            }
        }
        self.init(empresas: todas, meta: meta.flatMap { try? decodificador.decode(MetaEmpresas.self, from: $0) })
    }

    public init(empresas: [Empresa], meta: MetaEmpresas? = nil) {
        self.empresas = empresas
        self.meta = meta
        var indice: [String: Int] = [:]
        indice.reserveCapacity(empresas.count)
        for (i, empresa) in empresas.enumerated() where indice[empresa.slug] == nil {
            indice[empresa.slug] = i
        }
        self.porSlug = indice
        self.buscador = Buscador(empresas: empresas)
    }

    public func empresa(slug: String) -> Empresa? {
        porSlug[slug].map { empresas[$0] }
    }

    public var propias: [Empresa] {
        empresas.filter { $0.origen == .propio }
    }

    /// Lee los tres ficheros de una carpeta, fuera del hilo que llama.
    public static func cargar(directorio: URL) async throws -> RepositorioEmpresas {
        try await Task.detached(priority: .userInitiated) {
            try cargarAhora(directorio: directorio)
        }.value
    }

    /// Lee los recursos del paquete de la app, fuera del hilo principal.
    public static func cargar(bundle: Bundle) async throws -> RepositorioEmpresas {
        guard let url = bundle.url(forResource: "empresas", withExtension: "json") else {
            throw ErrorEmpresas.recursoNoEncontrado("empresas.json")
        }
        let propias = bundle.url(forResource: "empresas-propias", withExtension: "json")
        let meta = bundle.url(forResource: "empresas.meta", withExtension: "json")
        return try await Task.detached(priority: .userInitiated) {
            try RepositorioEmpresas(
                datos: try Data(contentsOf: url),
                propias: propias.flatMap { try? Data(contentsOf: $0) },
                meta: meta.flatMap { try? Data(contentsOf: $0) }
            )
        }.value
    }

    /// Versión síncrona, para pruebas y herramientas.
    public static func cargarAhora(directorio: URL) throws -> RepositorioEmpresas {
        let principal = directorio.appendingPathComponent("empresas.json")
        guard let datos = try? Data(contentsOf: principal) else {
            throw ErrorEmpresas.recursoNoEncontrado("empresas.json")
        }
        return try RepositorioEmpresas(
            datos: datos,
            propias: try? Data(contentsOf: directorio.appendingPathComponent("empresas-propias.json")),
            meta: try? Data(contentsOf: directorio.appendingPathComponent("empresas.meta.json"))
        )
    }
}
