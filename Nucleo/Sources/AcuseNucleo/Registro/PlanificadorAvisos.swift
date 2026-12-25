import Foundation

public enum TipoAviso: String, Codable, CaseIterable, Sendable {
    /// Siete días antes del vencimiento.
    case previo
    /// El día siguiente al vencimiento.
    case vencida
}

/// Un aviso local que la interfaz debe programar. El núcleo solo calcula cuándo.
public struct AvisoPlanificado: Equatable, Sendable {
    /// `acuse.<uuid>.previo` o `acuse.<uuid>.vencida`.
    public let id: String
    public let solicitudID: UUID
    public let tipo: TipoAviso
    /// 09:00 en la zona horaria del calendario.
    public let fecha: Date
    /// Año, mes, día, hora y minuto, para un disparador de calendario.
    public let componentes: DateComponents
    public let destinatarioNombre: String
    public let numeroRegistro: String
}

/// Fechas de los avisos (PLAN 6.4).
public struct PlanificadorAvisos: Sendable {
    public static let prefijo = "acuse."
    public static let diasDeAntelacion = 7
    public static let hora = 9

    public let calculadora: CalculadoraPlazos

    public init(calculadora: CalculadoraPlazos) {
        self.calculadora = calculadora
    }

    public static func identificador(de id: UUID, tipo: TipoAviso) -> String {
        "\(prefijo)\(id.uuidString.lowercased()).\(tipo.rawValue)"
    }

    /// Los dos identificadores posibles de una solicitud, para cancelarlos.
    public static func identificadores(de id: UUID) -> [String] {
        TipoAviso.allCases.map { identificador(de: id, tipo: $0) }
    }

    /// Avisos pendientes, del más próximo al más lejano, con un máximo de `tope`. Solo cuentan
    /// las solicitudes enviadas, con recordatorio activo y con el plazo corriendo; los avisos
    /// cuya hora ya pasó se omiten.
    public func avisos(para solicitudes: [Solicitud], ahora: Date, tope: Int = 60) -> [AvisoPlanificado] {
        var salida: [AvisoPlanificado] = []
        for solicitud in solicitudes {
            guard solicitud.recordatorioActivo, solicitud.estado == .enviada, let base = solicitud.fechaBase else {
                continue
            }
            let vencimiento = calculadora.vencimiento(fechaBase: base, prorrogada: solicitud.prorrogada)
            let dias: [(TipoAviso, Int)] = [(.previo, -Self.diasDeAntelacion), (.vencida, 1)]
            for (tipo, desplazamiento) in dias {
                let dia = calculadora.sumarDias(desplazamiento, a: vencimiento)
                let (anio, mes, numDia) = calculadora.componentes(dia)
                var c = DateComponents()
                c.year = anio
                c.month = mes
                c.day = numDia
                c.hour = Self.hora
                c.minute = 0
                guard let fecha = calculadora.calendario.date(from: c), fecha > ahora else { continue }
                salida.append(AvisoPlanificado(
                    id: Self.identificador(de: solicitud.id, tipo: tipo),
                    solicitudID: solicitud.id,
                    tipo: tipo,
                    fecha: fecha,
                    componentes: c,
                    destinatarioNombre: solicitud.destinatarioNombre,
                    numeroRegistro: solicitud.numeroRegistro
                ))
            }
        }
        salida.sort { a, b in a.fecha != b.fecha ? a.fecha < b.fecha : a.id < b.id }
        return Array(salida.prefix(max(0, tope)))
    }
}
