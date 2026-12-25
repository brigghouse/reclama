import Foundation

/// Lo que la interfaz necesita de la lógica de la app.
///
/// PROVISIONAL: el núcleo real lo escribe otro rol en un paquete Swift (API-NUCLEO.md). Mientras
/// no exista, la app usa `NucleoProvisional`. Cuando exista, se escribe un adaptador que cumpla
/// este protocolo con el paquete y no hay que tocar las pantallas.
@MainActor
protocol NucleoAcuse: AnyObject {
    // Registro
    func solicitudes() -> [FichaSolicitud]
    func crearBorrador(derecho: Derecho, regimen: Regimen, hoy: Date) throws -> FichaSolicitud
    func guardar(_ solicitud: FichaSolicitud) throws
    func eliminar(id: UUID) throws
    func borrarTodo() throws

    // Transiciones (PLAN.md 6.1 y 6.2). Cada una añade su evento.
    func marcarEnviada(id: UUID, fecha: Date) throws
    func anotarRespuesta(id: UUID, tipo: TipoRespuesta, fecha: Date, nota: String) throws
    func anotarContestacionDelUsuario(id: UUID, fecha: Date) throws
    func anotarEvento(id: UUID, tipo: TipoEvento, fecha: Date, nota: String) throws
    func cerrar(id: UUID, fecha: Date) throws
    func reabrir(id: UUID, fecha: Date) throws

    // Plazos
    func plazo(de solicitud: FichaSolicitud, hoy: Date) -> InfoPlazo

    // Cartas
    func redactar(_ contexto: ContextoCarta) throws -> Carta
    func redactarReiteracion(de solicitud: FichaSolicitud, remitente: FichaPerfil, hoy: Date) throws -> Carta

    // Directorio de empresas
    func buscarEmpresas(_ consulta: String, pais: String?) async -> [FichaEmpresa]
    func metaDirectorio() -> MetaDirectorio?

    // Perfil («Mis datos»)
    func perfil() -> FichaPerfil?
    func guardarPerfil(_ perfil: FichaPerfil?) throws
}
