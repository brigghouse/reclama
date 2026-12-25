import Foundation

/// Número de registro `AAAA/NNNN` (PLAN 6.3): correlativo que empieza en 0001 cada año.
/// Guarda el último número dado por año, así que borrar una solicitud no libera el suyo.
public struct NumeradorRegistro: Codable, Equatable, Sendable {
    /// Último correlativo asignado por año. Clave en texto para que el JSON sea un objeto.
    public private(set) var ultimoPorAnio: [String: Int]

    public init(ultimoPorAnio: [String: Int] = [:]) {
        self.ultimoPorAnio = ultimoPorAnio
    }

    public static func formato(anio: Int, numero: Int) -> String {
        let n = String(numero)
        let relleno = String(repeating: "0", count: max(0, 4 - n.count))
        return "\(anio)/\(relleno)\(n)"
    }

    /// Descompone «2026/0001». `nil` si no tiene esa forma.
    public static func partes(de numeroRegistro: String) -> (anio: Int, numero: Int)? {
        let trozos = numeroRegistro.split(separator: "/", omittingEmptySubsequences: false)
        guard trozos.count == 2, trozos[0].count == 4, (4...9).contains(trozos[1].count),
              trozos[0].allSatisfy({ $0.isASCII && $0.isNumber }),
              trozos[1].allSatisfy({ $0.isASCII && $0.isNumber }),
              let anio = Int(trozos[0]), let numero = Int(trozos[1]), numero > 0
        else { return nil }
        return (anio, numero)
    }

    public func ultimo(anio: Int) -> Int {
        ultimoPorAnio[String(anio)] ?? 0
    }

    /// Asigna el siguiente número del año.
    public mutating func siguiente(anio: Int) -> String {
        let numero = ultimo(anio: anio) + 1
        ultimoPorAnio[String(anio)] = numero
        return Self.formato(anio: anio, numero: numero)
    }

    /// Siguiente número para una fecha de creación, con el año que marca el calendario.
    public mutating func siguiente(fecha: Date, calendario: Calendar) -> String {
        siguiente(anio: calendario.component(.year, from: fecha))
    }

    /// Hace que el numerador no vuelva a dar un número ya usado (al cargar o importar).
    public mutating func registrar(_ numeroRegistro: String) {
        guard let (anio, numero) = Self.partes(de: numeroRegistro) else { return }
        if numero > ultimo(anio: anio) {
            ultimoPorAnio[String(anio)] = numero
        }
    }
}
