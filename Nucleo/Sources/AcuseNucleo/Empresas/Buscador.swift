import Foundation

/// Búsqueda de empresas por nombre y marcas, sin distinguir mayúsculas ni tildes (PLAN T07).
/// El índice se construye una vez; cada consulta recorre textos ya normalizados.
public struct Buscador: Sendable {
    private struct Entrada: Sendable {
        let nombre: String
        /// Nombre y marcas normalizados en UTF-8: comparar octetos es mucho más rápido que `String`.
        let nombreUTF8: [UInt8]
        let marcasUTF8: [[UInt8]]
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
            let nombre = Self.normalizar(empresa.nombre)
            return Entrada(
                nombre: nombre,
                nombreUTF8: Array(nombre.utf8),
                marcasUTF8: empresa.marcas.map { Array(Self.normalizar($0).utf8) },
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
        let octetos = Array(q.utf8)

        // (rango de coincidencia, rango de país, calidad, índice)
        var candidatos: [(Int, Int, Int, Int)] = []
        for (i, entrada) in indice.enumerated() {
            let empresa = empresas[i]
            if soloMiPais && !empresa.aplica(a: codigo) { continue }
            guard let coincidencia = Self.rango(de: octetos, en: entrada) else { continue }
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
    private static func rango(de q: [UInt8], en entrada: Entrada) -> Int? {
        let nombre = posicion(de: q, en: entrada.nombreUTF8)
        if nombre == .principio { return 0 }
        var mejor = nombre
        for marca in entrada.marcasUTF8 {
            guard let p = posicion(de: q, en: marca) else { continue }
            if p == .principio { return 1 }
            if mejor != .palabra { mejor = p }
        }
        return mejor.map { $0 == .palabra ? 2 : 3 }
    }

    private enum Posicion { case principio, palabra, dentro }

    /// La mejor posición en que aparece `q`: principio del texto, de una palabra o dentro.
    private static func posicion(de q: [UInt8], en texto: [UInt8]) -> Posicion? {
        texto.withUnsafeBufferPointer { t in
            q.withUnsafeBufferPointer { q in
                let n = q.count, limite = t.count - n
                guard n > 0, limite >= 0 else { return nil }
                let primero = q[0]
                var dentro = false
                var i = 0
                while i <= limite {
                    if t[i] == primero {
                        var j = 1
                        while j < n, t[i + j] == q[j] { j += 1 }
                        if j == n {
                            if i == 0 { return .principio }
                            switch t[i - 1] {
                            case 0x20, 0x2D, 0x28, 0x2F: return .palabra // espacio - ( /
                            default: dentro = true
                            }
                        }
                    }
                    i += 1
                }
                return dentro ? .dentro : nil
            }
        }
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
