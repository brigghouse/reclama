import Foundation

/// Lo que el usuario puede anotar sobre una solicitud (PLAN 6.1 y 6.2).
public enum Accion: Equatable, Sendable {
    case marcarEnviada(fecha: Date)
    case pidenIdentificacion(fecha: Date)
    case pidenAclaracion(fecha: Date)
    case usuarioContesta(fecha: Date)
    case prorrogaComunicada(fecha: Date)
    case respuesta(fecha: Date, resultado: Resultado)
    case reiteracionEnviada(fecha: Date)
    case reclamacionAnotada(fecha: Date)
    case cerrar(fecha: Date)
    case reabrir(fecha: Date)
    case nota(fecha: Date, texto: String)

    /// Nombre estable de la acción, sin sus valores.
    public var nombre: String {
        switch self {
        case .marcarEnviada: return "marcarEnviada"
        case .pidenIdentificacion: return "pidenIdentificacion"
        case .pidenAclaracion: return "pidenAclaracion"
        case .usuarioContesta: return "usuarioContesta"
        case .prorrogaComunicada: return "prorrogaComunicada"
        case .respuesta: return "respuesta"
        case .reiteracionEnviada: return "reiteracionEnviada"
        case .reclamacionAnotada: return "reclamacionAnotada"
        case .cerrar: return "cerrar"
        case .reabrir: return "reabrir"
        case .nota: return "nota"
        }
    }

    public var fecha: Date {
        switch self {
        case .marcarEnviada(let f), .pidenIdentificacion(let f), .pidenAclaracion(let f),
             .usuarioContesta(let f), .prorrogaComunicada(let f), .reiteracionEnviada(let f),
             .reclamacionAnotada(let f), .cerrar(let f), .reabrir(let f):
            return f
        case .respuesta(let f, _):
            return f
        case .nota(let f, _):
            return f
        }
    }
}

public enum ErrorTransicion: Error, Equatable, Sendable {
    case transicionInvalida(desde: Estado, accion: String)
    /// Un evento posterior al envío lleva una fecha anterior al día de envío.
    case fechaAnteriorAlEnvio
    case prorrogaYaComunicada
    /// `respuesta` solo admite satisfactoria o insatisfactoria.
    case resultadoNoValido
}

/// Reglas de transición. No guarda nada: recibe una solicitud y devuelve la copia modificada
/// con su evento, o un error. Nunca aborta la app.
public enum MaquinaEstados {
    private static let tabla: [Estado: Set<String>] = [
        .borrador: ["marcarEnviada", "nota"],
        .enviada: [
            "pidenIdentificacion", "pidenAclaracion", "prorrogaComunicada", "respuesta",
            "reiteracionEnviada", "reclamacionAnotada", "cerrar", "nota",
        ],
        // La empresa puede contestar, volver a preguntar o anunciar una prórroga mientras espera.
        .esperandoUsuario: [
            "usuarioContesta", "pidenIdentificacion", "pidenAclaracion", "prorrogaComunicada", "respuesta",
            "cerrar", "nota",
        ],
        .respondida: ["reclamacionAnotada", "cerrar", "nota"],
        .cerrada: ["reabrir", "nota"],
    ]

    /// Nombres de las acciones (`Accion.nombre`) válidas en un estado.
    public static func accionesDisponibles(en estado: Estado) -> Set<String> {
        tabla[estado] ?? []
    }

    public static func aplicar(
        _ accion: Accion,
        a solicitud: Solicitud,
        nota: String = "",
        idEvento: UUID = UUID()
    ) throws -> Solicitud {
        guard accionesDisponibles(en: solicitud.estado).contains(accion.nombre) else {
            throw ErrorTransicion.transicionInvalida(desde: solicitud.estado, accion: accion.nombre)
        }
        var s = solicitud
        let tipo: TipoEvento
        var textoNota = nota

        switch accion {
        case .marcarEnviada(let fecha):
            s.estado = .enviada
            s.fechaEnvio = fecha
            s.fechaBase = fecha
            s.detalles = nil
            tipo = .enviada

        case .pidenIdentificacion(let fecha):
            try comprobar(fecha, noAnteriorAlEnvioDe: s)
            s.estado = .esperandoUsuario
            tipo = .pidenIdentificacion

        case .pidenAclaracion(let fecha):
            try comprobar(fecha, noAnteriorAlEnvioDe: s)
            s.estado = .esperandoUsuario
            tipo = .pidenAclaracion

        case .usuarioContesta(let fecha):
            try comprobar(fecha, noAnteriorAlEnvioDe: s)
            s.estado = .enviada
            s.fechaBase = fecha
            tipo = .usuarioContesta

        case .prorrogaComunicada(let fecha):
            try comprobar(fecha, noAnteriorAlEnvioDe: s)
            guard !s.prorrogada else { throw ErrorTransicion.prorrogaYaComunicada }
            s.prorrogada = true
            tipo = .prorrogaComunicada

        case .respuesta(let fecha, let resultado):
            try comprobar(fecha, noAnteriorAlEnvioDe: s)
            guard resultado != .sinRespuesta else { throw ErrorTransicion.resultadoNoValido }
            s.estado = .respondida
            s.resultado = resultado
            tipo = .respuesta

        case .reiteracionEnviada(let fecha):
            try comprobar(fecha, noAnteriorAlEnvioDe: s)
            tipo = .reiteracionEnviada

        case .reclamacionAnotada(let fecha):
            try comprobar(fecha, noAnteriorAlEnvioDe: s)
            tipo = .reclamacionAnotada

        case .cerrar(let fecha):
            try comprobar(fecha, noAnteriorAlEnvioDe: s)
            s.estado = .cerrada
            s.recordatorioActivo = false
            if s.resultado == nil { s.resultado = .sinRespuesta }
            tipo = .cerrada

        case .reabrir(let fecha):
            try comprobar(fecha, noAnteriorAlEnvioDe: s)
            if s.tuvoRespuesta {
                s.estado = .respondida
            } else {
                s.estado = .enviada
                s.resultado = nil
            }
            tipo = .reabierta

        case .nota(_, let texto):
            tipo = .nota
            textoNota = texto
        }

        s.eventos.append(Evento(id: idEvento, fecha: accion.fecha, tipo: tipo, nota: textoNota))
        return s
    }

    /// La reiteración solo se ofrece con la solicitud enviada y el plazo vencido.
    public static func puedeReiterar(_ solicitud: Solicitud, hoy: Date, calculadora: CalculadoraPlazos) -> Bool {
        calculadora.estadoDePlazo(de: solicitud, hoy: hoy) == .vencida
    }

    /// Con un día de margen: la hora exacta y la zona horaria no deben hacer fallar una fecha
    /// del mismo día que el envío.
    private static func comprobar(_ fecha: Date, noAnteriorAlEnvioDe s: Solicitud) throws {
        guard let envio = s.fechaEnvio else { return }
        if fecha.timeIntervalSince(envio) < -86_400 {
            throw ErrorTransicion.fechaAnteriorAlEnvio
        }
    }
}
