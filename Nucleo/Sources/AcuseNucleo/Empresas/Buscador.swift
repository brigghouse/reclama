import Foundation

/// Búsqueda de empresas por nombre y marcas, sin distinguir mayúsculas ni tildes (PLAN T07).
/// El índice se construye una vez; cada consulta recorre textos ya normalizados.
public struct Buscador: Sendable {
    private struct Entrada: Sendable {
        let nombre: String
        let marcas: [String]
        /// 0 = probada, 1 = verificada, 2 = extraída sin revisar.
        let rangoCalidad: Int
        let propia: Bool
    }

    private let empresas: [Empresa]
    private let indice: [Entrada]
    private let porSlug: [String: Int]

    public init(empresas: [Empresa]) {
        self.empresas = empresas
        self.indice = empresas.map { empresa in
            Entrada(
                nombre: Self.normalizar(empresa.nombre),
                marcas: empresa.marcas.map(Self.normalizar),
                rangoCalidad: empresa.calidad == .probada ? 0 : (empresa.calidad == .verificada ? 1 : 2),
                propia: empresa.origen == .propio
            )
        }
        var mapa: [String: Int] = [:]
        for (i, empresa) in empresas.enumerated() where mapa[empresa.slug] == nil {
            mapa[empresa.slug] = i
        }
        self.porSlug = mapa
    }

    /// Minúsculas, sin diacríticos, sin espacios sobrantes. «Zára» → «zara».
    public static func normalizar(_ texto: String) -> String {
        var salida = String.UnicodeScalarView()
        for escalar in texto.decomposedStringWithCanonicalMapping.unicodeScalars {
            let p = escalar.properties
            if p.canonicalCombiningClass != .notReordered { continue }
            if p.generalCategory == .nonspacingMark || p.generalCategory == .enclosingMark { continue }
            salida.append(escalar)
        }
        return String(salida)
            .lowercased()
            .split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" })
            .joined(separator: " ")
    }

    /// - Parameters:
    ///   - consulta: texto del buscador. Vacío devuelve las sugeridas del país.
    ///   - pais: país del usuario; con `soloMiPais` deja las fichas de ese país y las generales.
    ///   - soloMiPais: conmutador «Solo empresas de mi país».
    public func buscar(_ consulta: String, pais: PaisUsuario?, soloMiPais: Bool = true, limite: Int = 60) -> [Empresa] {
        let q = Self.normalizar(consulta)
        guard !q.isEmpty else { return sugeridas(pais: pais, limite: min(limite, 12)) }
        let codigo = pais?.codigoPais

        // (rango de coincidencia, rango de país, calidad, índice)
        var candidatos: [(Int, Int, Int, Int)] = []
        for (i, entrada) in indice.enumerated() {
            let empresa = empresas[i]
            if soloMiPais && !empresa.aplica(a: codigo) { continue }
            guard let coincidencia = Self.rango(de: q, en: entrada) else { continue }
            let delPais = codigo != nil && empresa.paises.contains(codigo!)
            let rangoPais = delPais ? 0 : (empresa.paises.contains("all") ? 1 : 2)
            candidatos.append((coincidencia, rangoPais, entrada.rangoCalidad, i))
        }
        candidatos.sort { a, b in
            if a.0 != b.0 { return a.0 < b.0 }
            if a.1 != b.1 { return a.1 < b.1 }
            if a.2 != b.2 { return a.2 < b.2 }
            let na = indice[a.3].nombre, nb = indice[b.3].nombre
            if na.count != nb.count { return na.count < nb.count }
            if na != nb { return na < nb }
            return empresas[a.3].slug < empresas[b.3].slug
        }
        return candidatos.prefix(max(0, limite)).map { empresas[$0.3] }
    }

    /// 0 nombre empieza por la consulta; 1 una marca empieza; 2 una palabra del nombre o de una
    /// marca empieza; 3 la contiene. `nil` si no coincide.
    private static func rango(de q: String, en entrada: Entrada) -> Int? {
        if entrada.nombre.hasPrefix(q) { return 0 }
        var mejor: Int?
        for marca in entrada.marcas {
            if marca.hasPrefix(q) { return 1 }
            if mejor != 2, empiezaPalabra(q, en: marca) { mejor = 2 } else if mejor == nil, marca.contains(q) { mejor = 3 }
        }
        if empiezaPalabra(q, en: entrada.nombre) { return 2 }
        if mejor == 2 { return 2 }
        if entrada.nombre.contains(q) { return 3 }
        return mejor
    }

    private static func empiezaPalabra(_ q: String, en texto: String) -> Bool {
        texto.contains(" " + q) || texto.contains("-" + q) || texto.contains("(" + q) || texto.contains("/" + q)
    }

    // MARK: Sugeridas

    /// Fichas conocidas de la base general que se proponen con el buscador vacío.
    static let sugeridasGenerales = [
        "google", "facebook", "instagram", "whatsapp", "amazon-es", "amazon-gb", "apple", "microsoft",
        "tiktok", "spotify", "netflix", "twitter", "linkedin", "paypal", "airbnb", "booking-com", "uber",
    ]

    /// Con el buscador vacío: primero el suplemento propio del país, luego fichas del país y
    /// después las generales más conocidas.
    public func sugeridas(pais: PaisUsuario?, limite: Int = 12) -> [Empresa] {
        let codigo = pais?.codigoPais
        var salida: [Empresa] = []
        var vistos = Set<String>()
        func anadir(_ empresa: Empresa) {
            guard salida.count < limite, !vistos.contains(empresa.slug) else { return }
            vistos.insert(empresa.slug)
            salida.append(empresa)
        }
        if let codigo {
            for (i, entrada) in indice.enumerated() where entrada.propia && empresas[i].paises.contains(codigo) {
                if salida.count >= max(0, limite / 2) { break }
                anadir(empresas[i])
            }
        }
        for slug in Self.sugeridasGenerales {
            guard let i = porSlug[slug] else { continue }
            let empresa = empresas[i]
            if empresa.aplica(a: codigo) { anadir(empresa) }
        }
        if salida.count < limite, let codigo {
            for empresa in empresas where empresa.paises.contains(codigo) { anadir(empresa) }
        }
        return salida
    }
}
