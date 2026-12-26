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

    private static func plantilla(_ fecha: Date, _ formato: String) -> String {
        let f = DateFormatter()
        f.calendar = calendario
        f.locale = localeApp
        f.setLocalizedDateFormatFromTemplate(formato)
        return f.string(from: fecha)
    }

    /// «24 dic»: filas de la lista.
    static func corta(_ fecha: Date) -> String { plantilla(fecha, "dMMM") }

    /// «24 dic 2026»: historial y datos.
    static func conAno(_ fecha: Date) -> String { plantilla(fecha, "dMMMy") }

    /// «viernes, 15 de enero de 2027»: VoiceOver y texto corrido.
    static func larga(_ fecha: Date) -> String {
        let f = DateFormatter()
        f.calendar = calendario
        f.locale = localeApp
        f.dateStyle = .full
        f.timeStyle = .none
        return f.string(from: fecha)
    }
}
