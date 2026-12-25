import Foundation
import XCTest
@testable import AcuseNucleo

enum Apoyo {
    static let madrid = TimeZone(identifier: "Europe/Madrid")!
    static let londres = TimeZone(identifier: "Europe/London")!
    static let utc = TimeZone(identifier: "UTC")!

    static func calendario(_ zona: TimeZone = madrid) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zona
        return c
    }

    static func fecha(_ anio: Int, _ mes: Int, _ dia: Int, _ hora: Int = 12, _ minuto: Int = 0, zona: TimeZone = madrid) -> Date {
        var c = DateComponents()
        c.year = anio; c.month = mes; c.day = dia; c.hour = hora; c.minute = minuto
        return calendario(zona).date(from: c)!
    }

    /// «2026-02-15» del día que marca el calendario de la zona.
    static func dia(_ fecha: Date, zona: TimeZone = madrid) -> String {
        FechaTexto.iso(fecha, calendario: calendario(zona))
    }

    /// Raíz del repositorio a partir de la ruta de este fichero.
    static var raiz: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    static var recursos: URL { raiz.appendingPathComponent("Acuse/Recursos") }
    static var plantillas: URL { recursos.appendingPathComponent("plantillas") }

    static func nueva(_ derecho: Derecho = .acceso, regimen: Regimen = .rgpdUE, nombre: String = "Empresa de Prueba, S.A.") -> NuevaSolicitud {
        NuevaSolicitud(
            derecho: derecho, regimen: regimen, destinatarioNombre: nombre,
            destinatarioCorreo: "privacidad@example.com", canal: .correo, idiomaCarta: .es,
            asunto: "Asunto", cuerpo: "Cuerpo de la carta"
        )
    }

    static func solicitud(
        estado: Estado = .borrador, numero: String = "2026/0001", creada: Date = fecha(2026, 1, 10),
        enviada: Date? = nil, base: Date? = nil, prorrogada: Bool = false, recordatorio: Bool = false
    ) -> Solicitud {
        Solicitud(
            numeroRegistro: numero, derecho: .acceso, regimen: .rgpdUE, estado: estado,
            destinatarioNombre: "Empresa de Prueba, S.A.", destinatarioCorreo: "privacidad@example.com",
            asunto: "Asunto", cuerpo: "Cuerpo", fechaCreacion: creada, fechaEnvio: enviada,
            fechaBase: base ?? enviada, prorrogada: prorrogada, recordatorioActivo: recordatorio,
            eventos: [Evento(fecha: creada, tipo: .creada)]
        )
    }

    static func ficheroTemporal(_ nombre: String = "almacen.json") -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("acuse-pruebas-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent(nombre)
    }
}
