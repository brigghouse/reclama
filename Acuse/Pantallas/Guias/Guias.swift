import Foundation

/// Carga de las guías locales (`guias.json`, PLAN.md 3). Solo se enseñan las verificadas.
enum Guias {
    private struct Texto: Decodable {
        var titulo: String
        var cuerpo: String
    }

    private struct Entrada: Decodable {
        var id: String
        var verificada: Bool
        var revisada: String
        var fuentes: [FuenteGuia]
        var es: Texto
        var en: Texto
    }

    static var idioma: String {
        Bundle.main.preferredLocalizations.first == "en" ? "en" : "es"
    }

    /// Todas las guías del paquete, verificadas o no, en el idioma de la app.
    static func todas(paquete: Bundle = .main, idioma: String = Guias.idioma) -> [FichaGuia] {
        guard let url = paquete.url(forResource: "guias", withExtension: "json"),
              let datos = try? Data(contentsOf: url),
              let entradas = try? JSONDecoder().decode([Entrada].self, from: datos)
        else { return [] }
        return entradas.map { e in
            let texto = idioma == "en" ? e.en : e.es
            return FichaGuia(
                id: e.id, titulo: texto.titulo, cuerpo: texto.cuerpo, fuentes: e.fuentes,
                fechaRevision: Entorno.fecha(e.revisada) ?? Date(timeIntervalSince1970: 0),
                verificada: e.verificada
            )
        }
    }

    static func visibles() -> [FichaGuia] {
        todas().filter(\.verificada)
    }

    /// Guía de reclamación ante la autoridad según el régimen: G2 (AEPD) o G3 (Reino Unido). Si la guía
    /// no está verificada todavía, se enseña solo el enlace oficial, sin explicar el
    /// procedimiento.
    static func reclamar(regimen: Regimen) -> FichaGuia {
        let id = regimen == .ukGDPR ? "G3" : "G2"
        let guia = todas().first { $0.id == id }
        if let guia, guia.verificada { return guia }
        return FichaGuia(
            id: id + "-enlace",
            titulo: guia?.titulo ?? L("guias.reclamar.titulo"),
            cuerpo: L("guias.enRevision.texto"),
            fuentes: guia?.fuentes ?? [],
            fechaRevision: guia?.fechaRevision ?? Date(timeIntervalSince1970: 0),
            verificada: false
        )
    }
}

/// Bloques de un texto en Markdown sencillo: `## título`, `- elemento`, `> cita` y párrafos.
enum BloqueGuia: Equatable, Sendable {
    case titulo(String)
    case parrafo(String)
    case elemento(String)
    case cita(String)

    static func analizar(_ markdown: String) -> [BloqueGuia] {
        var bloques: [BloqueGuia] = []
        var parrafo: [String] = []
        func cerrar() {
            if !parrafo.isEmpty {
                bloques.append(.parrafo(parrafo.joined(separator: " ")))
                parrafo = []
            }
        }
        for cruda in markdown.components(separatedBy: "\n") {
            let linea = cruda.trimmingCharacters(in: .whitespaces)
            if linea.isEmpty {
                cerrar()
            } else if linea.hasPrefix("## ") {
                cerrar()
                bloques.append(.titulo(String(linea.dropFirst(3))))
            } else if linea.hasPrefix("- ") {
                cerrar()
                bloques.append(.elemento(String(linea.dropFirst(2))))
            } else if linea.hasPrefix("> ") {
                cerrar()
                bloques.append(.cita(String(linea.dropFirst(2))))
            } else {
                parrafo.append(linea)
            }
        }
        cerrar()
        return bloques
    }
}
