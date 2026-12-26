import Foundation

/// Cadena del catálogo `Localizable` por su clave, con argumentos de formato (`%@`, `%lld`).
func L(_ clave: String, _ args: any CVarArg...) -> String {
    let formato = Bundle.main.localizedString(forKey: clave, value: nil, table: nil)
    guard !args.isEmpty else { return formato }
    return String(format: formato, locale: Fechas.localeApp, arguments: args)
}

/// Plural sencillo (es y en solo distinguen uno y otros): usa `clave.uno` o `clave.otros`.
func LP(_ clave: String, _ n: Int) -> String {
    L(n == 1 ? "\(clave).uno" : "\(clave).otros", n)
}

/// Formatos de fecha de la interfaz. Los meses salen en el idioma de la app.
enum Fechas {
    static var localeApp: Locale {
        // El idioma lo pone la app; el orden de día y mes, la región del usuario si coincide.
        let idioma = Bundle.main.preferredLocalizations.first ?? "es"
        if Locale.current.language.languageCode?.identifier == idioma { return .current }
        return Locale(identifier: idioma == "en" ? "en_GB" : "es_ES")
    }

    static var calendario: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = localeApp
        c.timeZone = .current
        return c
    }

    private static func abreviado(_ simbolos: [String], _ indice: Int) -> String {
        guard simbolos.indices.contains(indice) else { return "" }
        let limpio = simbolos[indice].replacingOccurrences(of: ".", with: "")
        return String(limpio.prefix(3)).uppercased(with: localeApp)
    }

    private static func partes(_ fecha: Date) -> (dia: Int, mes: String, ano: Int, semana: String) {
        let c = calendario
        let p = c.dateComponents([.day, .month, .year, .weekday], from: fecha)
        return (
            p.day ?? 1,
            abreviado(c.shortMonthSymbols, (p.month ?? 1) - 1),
            p.year ?? 0,
            abreviado(c.shortWeekdaySymbols, (p.weekday ?? 1) - 1)
        )
    }

    /// «24 DIC 2026»: sello y línea temporal.
    static func sello(_ fecha: Date) -> String {
        let p = partes(fecha)
        return "\(p.dia) \(p.mes) \(p.ano)"
    }

    /// «24 DIC»: fila del registro.
    static func corta(_ fecha: Date) -> String {
        let p = partes(fecha)
        return "\(p.dia) \(p.mes)"
    }

    /// «VIE 15 ENE»: taco.
    static func taco(_ fecha: Date) -> String {
        let p = partes(fecha)
        return "\(p.semana) \(p.dia) \(p.mes)"
    }

    /// «viernes, 15 de enero de 2027»: VoiceOver y texto corrido.
    static func larga(_ fecha: Date) -> String {
        let f = DateFormatter()
        f.calendar = calendario
        f.locale = localeApp
        f.dateStyle = .full
        f.timeStyle = .none
        return f.string(from: fecha)
    }

    /// «15 de enero de 2027».
    static func media(_ fecha: Date) -> String {
        let f = DateFormatter()
        f.calendar = calendario
        f.locale = localeApp
        f.dateStyle = .long
        f.timeStyle = .none
        return f.string(from: fecha)
    }

    /// Año de una fecha (rótulo del libro y número de registro).
    static func ano(_ fecha: Date) -> Int {
        calendario.component(.year, from: fecha)
    }
}
