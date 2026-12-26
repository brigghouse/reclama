import Foundation

/// Argumentos de lanzamiento para pruebas (PLAN.md 5) y reloj de la app. Solo existen en Debug:
/// la app de la tienda (Release) no mira los argumentos con los que la abren.
struct Entorno: Sendable {
    /// Almacén en memoria, avisos simulados, preferencias sin guardar.
    var pruebasUI = false
    var saltarBienvenida = false
    /// El servicio de correo se da por presentado sin abrir Mail.
    var correoSimulado = false
    /// Reloj fijo (`-fechaFija 2026-01-15`).
    var fechaFija: Date?
    var oscuro = false
    /// Datos de ejemplo en el registro.
    var sembrar = false
    /// Reino Unido en vez de España al saltar la bienvenida.
    var paisReinoUnido = false

    static func actual() -> Entorno {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        var e = Entorno()
        e.pruebasUI = args.contains("-pruebasUI")
        e.saltarBienvenida = args.contains("-saltarBienvenida")
        e.correoSimulado = args.contains("-correoSimulado")
        e.oscuro = e.pruebasUI && args.contains("-oscuro")
        e.sembrar = args.contains("-sembrar")
        e.paisReinoUnido = args.contains("-paisReinoUnido")
        if let i = args.firstIndex(of: "-fechaFija"), args.indices.contains(i + 1) {
            e.fechaFija = Entorno.fecha(args[i + 1])
        }
        return e
        #else
        return Entorno()
        #endif
    }

    static func fecha(_ texto: String) -> Date? {
        let partes = texto.split(separator: "-").compactMap { Int($0) }
        guard partes.count == 3 else { return nil }
        var c = DateComponents()
        c.year = partes[0]
        c.month = partes[1]
        c.day = partes[2]
        c.hour = 10
        return Fechas.calendario.date(from: c)
    }

    /// «Ahora» para toda la app.
    var hoy: Date { fechaFija ?? Date() }
}
