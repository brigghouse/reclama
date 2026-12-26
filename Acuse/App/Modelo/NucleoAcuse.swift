import Foundation

/// Lo que la interfaz necesita de la lógica de la app.
/// La única implementación es `NucleoReal`, sobre el paquete `AcuseNucleo`; las pruebas usan la
/// misma, con el registro en memoria.
@MainActor
protocol NucleoAcuse: AnyObject {
    /// Falso si hay un registro guardado que no se puede leer.
    var almacenDisponible: Bool { get }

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
    func buscarEmpresas(_ consulta: String, pais: Pais?, soloMiPais: Bool) async -> [FichaEmpresa]
    func metaDirectorio() -> MetaDirectorio?

    // Perfil («Mis datos»)
    func perfil() -> FichaPerfil?
    func guardarPerfil(_ perfil: FichaPerfil?) throws

    // Copia del usuario (Ajustes)
    func exportarCopia(fecha: Date) throws -> Data
    func nombreDeCopia(fecha: Date) -> String
    /// Valida el fichero sin cambiar nada. Lanza `ErrorImportacion`.
    func leerCopia(_ datos: Data) throws -> ResumenCopia
    /// Mezcla la copia con el registro. Si algo falla, no cambia nada.
    func importarCopia(_ datos: Data) throws -> ResumenImportacion
}
