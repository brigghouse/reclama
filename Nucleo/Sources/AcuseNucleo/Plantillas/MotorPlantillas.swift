import Foundation

public enum ErrorPlantilla: Error, Equatable, Sendable {
    case plantillaNoEncontrada(String)
    /// La primera línea no es `ASUNTO: ...`.
    case sinAsunto
    /// Variable usada fuera de un bloque descartado y sin valor: falta un dato obligatorio.
    case variableSinValor(String)
    case variableDesconocida(String)
    case condicionDesconocida(String)
    case bloqueSinCerrar
    case bloqueAnidado
    case finSinBloque
}

public struct Carta: Equatable, Hashable, Sendable {
    public let asunto: String
    public let cuerpo: String

    public init(asunto: String, cuerpo: String) {
        self.asunto = asunto
        self.cuerpo = cuerpo
    }
}

/// Motor de las plantillas propias (PLAN 7).
///
/// - `{{variable}}`: sustitución.
/// - `[[si condicion]] ... [[fin]]`: bloque condicional, sin anidar.
/// - Primera línea `ASUNTO: ...`; el resto es el cuerpo.
///
/// Los valores del usuario se insertan en una sola pasada y nunca se vuelven a interpretar,
/// así que un nombre que contenga `[[` o `{{` no altera la carta.
public enum MotorPlantillas {
    public static func resolver(
        plantilla: String,
        valores: [String: String],
        condiciones: [String: Bool]
    ) throws -> Carta {
        let texto = plantilla.replacingOccurrences(of: "\r\n", with: "\n")
        let prefijo = "ASUNTO:"
        guard texto.hasPrefix(prefijo) else { throw ErrorPlantilla.sinAsunto }
        let finLinea = texto.firstIndex(of: "\n") ?? texto.endIndex
        let lineaAsunto = String(texto[texto.index(texto.startIndex, offsetBy: prefijo.count)..<finLinea])
        let resto = finLinea < texto.endIndex ? String(texto[texto.index(after: finLinea)...]) : ""

        let asuntoBruto = try sustituir(try aplicarCondiciones(lineaAsunto, condiciones), valores)
        let asunto = asuntoBruto
            .split(whereSeparator: { $0 == "\n" || $0 == " " || $0 == "\t" })
            .joined(separator: " ")
        guard !asunto.isEmpty else { throw ErrorPlantilla.sinAsunto }

        let cuerpo = limpiar(try sustituir(try aplicarCondiciones(resto, condiciones), valores))
        return Carta(asunto: asunto, cuerpo: cuerpo)
    }

    // MARK: Condicionales

    static func aplicarCondiciones(_ texto: String, _ condiciones: [String: Bool]) throws -> String {
        var salida = ""
        var resto = Substring(texto)
        var dentro = false
        var incluir = true

        while let apertura = resto.range(of: "[[") {
            if incluir { salida += resto[..<apertura.lowerBound] }
            guard let cierre = resto.range(of: "]]", range: apertura.upperBound..<resto.endIndex) else {
                throw ErrorPlantilla.bloqueSinCerrar
            }
            let etiqueta = resto[apertura.upperBound..<cierre.lowerBound].trimmingCharacters(in: .whitespaces)
            if etiqueta == "fin" {
                guard dentro else { throw ErrorPlantilla.finSinBloque }
                dentro = false
                incluir = true
            } else if etiqueta.hasPrefix("si ") {
                guard !dentro else { throw ErrorPlantilla.bloqueAnidado }
                let nombre = etiqueta.dropFirst(3).trimmingCharacters(in: .whitespaces)
                guard let valor = condiciones[nombre] else {
                    throw ErrorPlantilla.condicionDesconocida(nombre)
                }
                dentro = true
                incluir = valor
            } else {
                throw ErrorPlantilla.condicionDesconocida(etiqueta)
            }
            resto = resto[cierre.upperBound...]
            // Una marca sola en su línea no deja una línea en blanco.
            if (salida.isEmpty || salida.hasSuffix("\n")), resto.hasPrefix("\n") {
                resto = resto.dropFirst()
            }
        }
        guard !dentro else { throw ErrorPlantilla.bloqueSinCerrar }
        salida += resto
        return salida
    }

    // MARK: Variables

    static func sustituir(_ texto: String, _ valores: [String: String]) throws -> String {
        var salida = ""
        var resto = Substring(texto)
        while let apertura = resto.range(of: "{{") {
            salida += resto[..<apertura.lowerBound]
            guard let cierre = resto.range(of: "}}", range: apertura.upperBound..<resto.endIndex) else {
                throw ErrorPlantilla.variableDesconocida(String(resto[apertura.upperBound...].prefix(30)))
            }
            let nombre = resto[apertura.upperBound..<cierre.lowerBound].trimmingCharacters(in: .whitespaces)
            guard let valor = valores[nombre] else { throw ErrorPlantilla.variableDesconocida(nombre) }
            let limpio = valor.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !limpio.isEmpty else { throw ErrorPlantilla.variableSinValor(nombre) }
            salida += limpio
            resto = resto[cierre.upperBound...]
        }
        salida += resto
        return salida
    }

    /// Quita espacios al final de línea, líneas en blanco repetidas y blancos en los extremos.
    static func limpiar(_ texto: String) -> String {
        var lineas: [String] = []
        var blancoPrevio = true
        for linea in texto.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false) {
            var l = String(linea)
            while let ultimo = l.last, ultimo == " " || ultimo == "\t" { l.removeLast() }
            if l.isEmpty {
                if blancoPrevio { continue }
                blancoPrevio = true
            } else {
                blancoPrevio = false
            }
            lineas.append(l)
        }
        while let ultima = lineas.last, ultima.isEmpty { lineas.removeLast() }
        return lineas.joined(separator: "\n")
    }
}

/// Fechas en texto para las cartas, sin depender de los datos de idioma del sistema.
public enum FechaTexto {
    static let mesesES = [
        "enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre",
        "octubre", "noviembre", "diciembre",
    ]
    static let mesesEN = [
        "January", "February", "March", "April", "May", "June", "July", "August", "September",
        "October", "November", "December",
    ]

    /// «15 de enero de 2026» o «15 January 2026», según el día que marca el calendario.
    public static func larga(_ fecha: Date, idioma: IdiomaCarta, calendario: Calendar) -> String {
        var gregoriano = Calendar(identifier: .gregorian)
        gregoriano.timeZone = calendario.timeZone
        let c = gregoriano.dateComponents([.year, .month, .day], from: fecha)
        let dia = c.day ?? 1
        let mes = min(max((c.month ?? 1) - 1, 0), 11)
        let anio = c.year ?? 1970
        switch idioma {
        case .es: return "\(dia) de \(mesesES[mes]) de \(anio)"
        case .en: return "\(dia) \(mesesEN[mes]) \(anio)"
        }
    }

    /// «2026-01-15», para nombres de fichero.
    public static func iso(_ fecha: Date, calendario: Calendar) -> String {
        var gregoriano = Calendar(identifier: .gregorian)
        gregoriano.timeZone = calendario.timeZone
        let c = gregoriano.dateComponents([.year, .month, .day], from: fecha)
        func dos(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        return "\(c.year ?? 1970)-\(dos(c.month ?? 1))-\(dos(c.day ?? 1))"
    }
}
