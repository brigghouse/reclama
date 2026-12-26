import Foundation
@preconcurrency import UserNotifications

enum PermisoAvisos: Sendable, Equatable {
    case noPedido, concedido, denegado
}

/// Un aviso local por programar (PLAN.md 6.4).
struct AvisoProgramado: Sendable, Equatable {
    var id: String
    var fecha: Date
    var titulo: String
    var cuerpo: String
}

@MainActor
protocol ServicioAvisos: AnyObject {
    func permiso() async -> PermisoAvisos
    /// Pide el permiso al sistema. Solo se llama cuando el usuario activa un recordatorio.
    func pedirPermiso() async -> Bool
    /// Sustituye todos los avisos pendientes de la app por estos.
    func reprogramar(_ avisos: [AvisoProgramado]) async
}

/// Decide qué avisos tocan: uno 7 días antes del vencimiento y otro el día siguiente, a las
/// 09:00 locales; se omiten los pasados; tope de 60, los más próximos primero.
enum PlanificadorAvisos {
    static let tope = 60

    static func planificar(
        _ solicitudes: [(solicitud: FichaSolicitud, plazo: InfoPlazo)],
        ahora: Date, conNombre: Bool, calendario: Calendar
    ) -> [AvisoProgramado] {
        var avisos: [AvisoProgramado] = []
        for (s, plazo) in solicitudes {
            guard s.recordatorioActivo, s.estado == .enviada, let vence = plazo.vencimiento else { continue }
            let dia = calendario.startOfDay(for: vence)
            let momentos: [(sufijo: String, dias: Int)] = [("previo", -7), ("vencida", 1)]
            for momento in momentos {
                guard let otroDia = calendario.date(byAdding: .day, value: momento.dias, to: dia),
                      let fecha = calendario.date(bySettingHour: 9, minute: 0, second: 0, of: otroDia),
                      fecha > ahora
                else { continue }
                let previo = momento.sufijo == "previo"
                let cuerpo: String
                if conNombre {
                    cuerpo = previo ? L("aviso.previo.conNombre", s.destinatarioNombre)
                                    : L("aviso.vencida.conNombre", s.destinatarioNombre)
                } else {
                    cuerpo = previo ? L("aviso.previo") : L("aviso.vencida")
                }
                avisos.append(AvisoProgramado(
                    id: "acuse.\(s.id.uuidString).\(momento.sufijo)",
                    fecha: fecha, titulo: L("aviso.titulo"), cuerpo: cuerpo
                ))
            }
        }
        return Array(avisos.sorted { $0.fecha < $1.fecha }.prefix(tope))
    }
}

/// Avisos locales reales con `UserNotifications`. No hay notificaciones remotas ni red.
@MainActor
final class AvisosDelSistema: ServicioAvisos {
    private let centro = UNUserNotificationCenter.current()

    func permiso() async -> PermisoAvisos {
        let ajustes = await centro.notificationSettings()
        switch ajustes.authorizationStatus {
        case .notDetermined: return .noPedido
        case .denied: return .denegado
        default: return .concedido
        }
    }

    func pedirPermiso() async -> Bool {
        (try? await centro.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func reprogramar(_ avisos: [AvisoProgramado]) async {
        let pendientes = await centro.pendingNotificationRequests()
        let propios = pendientes.map(\.identifier).filter { $0.hasPrefix("acuse.") }
        centro.removePendingNotificationRequests(withIdentifiers: propios)
        // Los ya mostrados pueden llevar el nombre de una empresa que se acaba de borrar.
        centro.removeAllDeliveredNotifications()
        guard await permiso() == .concedido else { return }
        let calendario = Calendar.current
        for aviso in avisos {
            let contenido = UNMutableNotificationContent()
            contenido.title = aviso.titulo
            contenido.body = aviso.cuerpo
            contenido.sound = .default
            let partes = calendario.dateComponents([.year, .month, .day, .hour, .minute], from: aviso.fecha)
            let disparador = UNCalendarNotificationTrigger(dateMatching: partes, repeats: false)
            let peticion = UNNotificationRequest(identifier: aviso.id, content: contenido, trigger: disparador)
            try? await centro.add(peticion)
        }
    }
}

/// Avisos simulados para pruebas: no pide nada al sistema y recuerda lo programado.
@MainActor
final class AvisosSimulados: ServicioAvisos {
    var estado: PermisoAvisos
    private(set) var programados: [AvisoProgramado] = []
    private(set) var vecesPedido = 0

    init(estado: PermisoAvisos = .noPedido) {
        self.estado = estado
    }

    func permiso() async -> PermisoAvisos { estado }

    func pedirPermiso() async -> Bool {
        vecesPedido += 1
        if estado == .noPedido { estado = .concedido }
        return estado == .concedido
    }

    func reprogramar(_ avisos: [AvisoProgramado]) async {
        programados = estado == .concedido ? avisos : []
    }
}
