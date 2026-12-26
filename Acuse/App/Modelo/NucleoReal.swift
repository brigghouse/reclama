import AcuseNucleo
import Foundation

/// El núcleo de la app: adapta el paquete `AcuseNucleo` (plazos, plantillas, directorio de
/// empresas, registro) a los tipos de la interfaz. Aquí no hay reglas de negocio.
///
/// En este fichero los tipos sin calificar son los de la interfaz (`Tipos.swift`) y los del
/// paquete se escriben `AcuseNucleo.X`. Las enumeraciones comparten `rawValue` caso a caso;
/// `NucleoRealTests` lo comprueba.
@MainActor
final class NucleoReal: NucleoAcuse {
    private let url: URL?
    private var almacenAbierto: AlmacenSolicitudes?
    private let plantillas: Plantillas
    private let meta: MetaEmpresas?
    /// La base se lee una vez, fuera del hilo principal, en cuanto arranca la app.
    private let directorio: Task<RepositorioEmpresas?, Never>

    /// - Parameters:
    ///   - enMemoria: no toca el disco (pruebas).
    ///   - url: fichero del registro; por defecto, el de Application Support.
    init(enMemoria: Bool, url: URL? = nil, recursos: Bundle = .main) {
        self.url = enMemoria ? nil : (url ?? (try? AlmacenSolicitudes.urlPorDefecto()))
        plantillas = Plantillas(bundle: recursos)
        meta = recursos.url(forResource: "empresas.meta", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode(MetaEmpresas.self, from: $0) }
        directorio = Task { try? await RepositorioEmpresas.cargar(bundle: recursos) }
        if enMemoria {
            almacenAbierto = try? AlmacenSolicitudes(url: nil)
        } else if let fichero = self.url {
            almacenAbierto = try? AlmacenSolicitudes(url: fichero)
        }
    }

    private var calendario: Calendar { Fechas.calendario }

    /// Falso si el fichero del registro existe pero no se puede leer. No se sobrescribe.
    var almacenDisponible: Bool { (try? almacen()) != nil }

    private func almacen() throws -> AlmacenSolicitudes {
        if let almacenAbierto { return almacenAbierto }
        guard let url, let abierto = try? AlmacenSolicitudes(url: url) else {
            throw ErrorAcuse.almacen("no disponible")
        }
        almacenAbierto = abierto
        return abierto
    }

    /// Ejecuta un cambio y traduce los errores del paquete a los de la interfaz.
    private func traducir<T>(_ cambio: () throws -> T) throws -> T {
        do {
            return try cambio()
        } catch let error as ErrorAcuse {
            throw error
        } catch let error as ErrorImportacion {
            throw error
        } catch is ErrorTransicion {
            throw ErrorAcuse.transicionInvalida
        } catch ErrorAlmacen.noExiste {
            throw ErrorAcuse.noExiste
        } catch let error as ErrorPlantilla {
            throw ErrorAcuse.plantilla(String(describing: error))
        } catch {
            throw ErrorAcuse.almacen(error.localizedDescription)
        }
    }

    private func aplicar(_ accion: Accion, a id: UUID, nota: String = "") throws {
        try traducir { _ = try almacen().aplicar(accion, a: id, nota: nota) }
    }

    // MARK: Registro

    func solicitudes() -> [FichaSolicitud] {
        ((try? almacen())?.solicitudes ?? []).map(Self.ficha)
    }

    func crearBorrador(derecho: Derecho, regimen: Regimen, hoy: Date) throws -> FichaSolicitud {
        let nueva = NuevaSolicitud(
            derecho: Self.convertir(derecho), regimen: Self.convertir(regimen), destinatarioNombre: ""
        )
        return try traducir {
            Self.ficha(try almacen().crearBorrador(nueva, fecha: hoy, calendario: calendario))
        }
    }

    func guardar(_ solicitud: FichaSolicitud) throws {
        try traducir { try almacen().guardar(Self.solicitud(solicitud)) }
    }

    func eliminar(id: UUID) throws {
        try traducir { try almacen().eliminar(id: id) }
    }

    func borrarTodo() throws {
        // Si el fichero está dañado, «Borrar todo» es la salida: se quita y se empieza de cero.
        if !almacenDisponible, let url {
            try traducir { try FileManager.default.removeItem(at: url) }
        }
        try traducir { try almacen().borrarTodo() }
    }

    // MARK: Transiciones

    func marcarEnviada(id: UUID, fecha: Date) throws {
        try aplicar(.marcarEnviada(fecha: fecha), a: id)
    }

    func anotarRespuesta(id: UUID, tipo: TipoRespuesta, fecha: Date, nota: String) throws {
        switch tipo {
        case .satisfactoria, .insatisfactoria:
            let texto = [tipo.titulo, nota].filter { !$0.isEmpty }.joined(separator: ". ")
            let resultado: AcuseNucleo.Resultado = tipo == .satisfactoria ? .satisfactoria : .insatisfactoria
            try aplicar(.respuesta(fecha: fecha, resultado: resultado), a: id, nota: texto)
        case .pidenIdentificacion:
            try aplicar(.pidenIdentificacion(fecha: fecha), a: id, nota: nota)
        case .pidenAclaracion:
            try aplicar(.pidenAclaracion(fecha: fecha), a: id, nota: nota)
        case .prorroga:
            try aplicar(.prorrogaComunicada(fecha: fecha), a: id, nota: nota)
        }
    }

    func anotarContestacionDelUsuario(id: UUID, fecha: Date) throws {
        try aplicar(.usuarioContesta(fecha: fecha), a: id)
    }

    func anotarEvento(id: UUID, tipo: TipoEvento, fecha: Date, nota: String) throws {
        switch tipo {
        case .reiteracionEnviada: try aplicar(.reiteracionEnviada(fecha: fecha), a: id, nota: nota)
        case .reclamacionAnotada: try aplicar(.reclamacionAnotada(fecha: fecha), a: id, nota: nota)
        case .nota: try aplicar(.nota(fecha: fecha, texto: nota), a: id)
        default: throw ErrorAcuse.transicionInvalida // los demás tienen su propio método
        }
    }

    func cerrar(id: UUID, fecha: Date) throws {
        try aplicar(.cerrar(fecha: fecha), a: id)
    }

    func reabrir(id: UUID, fecha: Date) throws {
        try aplicar(.reabrir(fecha: fecha), a: id)
    }

    // MARK: Plazos

    func plazo(de solicitud: FichaSolicitud, hoy: Date) -> InfoPlazo {
        let calculadora = CalculadoraPlazos(calendario: calendario)
        guard let plazo = calculadora.plazo(de: Self.solicitud(solicitud), hoy: hoy) else {
            return InfoPlazo(estado: .sinPlazo, vencimiento: nil)
        }
        return InfoPlazo(
            estado: EstadoDePlazo(rawValue: plazo.estado.rawValue) ?? .sinPlazo,
            vencimiento: plazo.vencimiento, dias: abs(plazo.diasRestantes)
        )
    }

    // MARK: Cartas

    func redactar(_ contexto: ContextoCarta) throws -> Carta {
        var c = AcuseNucleo.ContextoCarta(
            fecha: contexto.fecha, nombre: contexto.remitente.nombre, destinatario: contexto.destinatarioNombre
        )
        c.correo = contexto.remitente.correo
        c.direccion = contexto.remitente.direccion
        c.otrosDatos = contexto.remitente.otrosDatos
        c.marcas = contexto.marcas
        c.datoIncorrecto = contexto.datoIncorrecto
        c.datoCorrecto = contexto.datoCorrecto
        c.datosASuprimir = contexto.suprimirTodo ? "" : contexto.datosASuprimir
        c.publicidadDirecta = contexto.publicidadDirecta
        c.motivo = contexto.motivo
        return try traducir {
            let carta = try plantillas.carta(
                TipoCarta(Self.convertir(contexto.derecho)), regimen: Self.convertir(contexto.regimen),
                idioma: IdiomaCarta(rawValue: contexto.idioma) ?? .es, contexto: c, calendario: calendario
            )
            return Carta(asunto: carta.asunto, cuerpo: carta.cuerpo)
        }
    }

    func redactarReiteracion(de solicitud: FichaSolicitud, remitente: FichaPerfil, hoy: Date) throws -> Carta {
        try traducir {
            let carta = try plantillas.reiteracion(
                de: Self.solicitud(solicitud), perfil: Self.perfil(remitente), fecha: hoy, calendario: calendario
            )
            return Carta(asunto: carta.asunto, cuerpo: carta.cuerpo)
        }
    }

    // MARK: Directorio

    func buscarEmpresas(_ consulta: String, pais: Pais?, soloMiPais: Bool) async -> [FichaEmpresa] {
        guard let repositorio = await directorio.value else { return [] }
        let usuario = pais.map(Self.convertir)
        let encontradas = await Task.detached(priority: .userInitiated) {
            repositorio.buscador.buscar(consulta, pais: usuario, soloMiPais: soloMiPais)
        }.value
        return encontradas.map(Self.ficha)
    }

    func metaDirectorio() -> MetaDirectorio? {
        meta.map { MetaDirectorio(commit: $0.commit, fecha: $0.fechaCommit, total: $0.total) }
    }

    // MARK: Perfil

    func perfil() -> FichaPerfil? {
        (try? almacen())?.perfil.map(Self.ficha)
    }

    func guardarPerfil(_ perfil: FichaPerfil?) throws {
        try traducir { try almacen().guardarPerfil(perfil.map(Self.perfil)) }
    }

    // MARK: Copia

    func exportarCopia(fecha: Date) throws -> Data {
        try traducir { try almacen().exportar(fecha: fecha) }
    }

    func nombreDeCopia(fecha: Date) -> String {
        Exportador.nombreFichero(fecha: fecha, calendario: calendario)
    }

    func leerCopia(_ datos: Data) throws -> ResumenCopia {
        let copia = try Self.copia { try Importador.leer(datos) }
        return ResumenCopia(
            fecha: copia.exportado, solicitudes: copia.solicitudes.count,
            traePerfil: !(copia.perfil?.estaVacio ?? true)
        )
    }

    func importarCopia(_ datos: Data) throws -> ResumenImportacion {
        try traducir {
            let r = try Self.copia { try almacen().importar(datos, calendario: calendario) }
            return ResumenImportacion(
                anadidas: r.anadidas, duplicadas: r.duplicadas, renumeradas: r.renumeradas,
                perfilImportado: r.perfilImportado
            )
        }
    }

    private static func copia<T>(_ lectura: () throws -> T) throws -> T {
        do {
            return try lectura()
        } catch let error as ErrorCopia {
            switch error {
            case .demasiadoGrande: throw ErrorImportacion.demasiadoGrande
            case .jsonInvalido: throw ErrorImportacion.noEsCopia
            case .versionDesconocida: throw ErrorImportacion.versionNueva
            case .contenidoInvalido: throw ErrorImportacion.danada
            }
        }
    }
}

// MARK: - Conversión de tipos

extension NucleoReal {
    static func convertir(_ d: Derecho) -> AcuseNucleo.Derecho {
        switch d {
        case .acceso: .acceso
        case .rectificacion: .rectificacion
        case .supresion: .supresion
        case .oposicion: .oposicion
        }
    }

    static func convertir(_ r: Regimen) -> AcuseNucleo.Regimen {
        switch r {
        case .rgpdUE: .rgpdUE
        case .ukGDPR: .ukGDPR
        }
    }

    static func convertir(_ p: Pais) -> PaisUsuario {
        switch p {
        case .es: .espana
        case .gb: .reinoUnido
        case .ue: .otroUE
        }
    }

    static func ficha(_ p: Perfil) -> FichaPerfil {
        FichaPerfil(nombre: p.nombre, correo: p.correo, direccion: p.direccion, otrosDatos: p.otrosDatos)
    }

    static func perfil(_ p: FichaPerfil) -> Perfil {
        Perfil(nombre: p.nombre, correo: p.correo, direccion: p.direccion, otrosDatos: p.otrosDatos)
    }

    /// La base describe los campos en inglés o alemán: los habituales se dicen en el idioma de la app.
    static func nombre(_ campo: CampoRequerido) -> String {
        switch campo.tipo {
        case .name: L("datos.nombre")
        case .email: L("datos.correo")
        case .address: L("datos.direccion")
        case .birthdate: L("datos.nacimiento")
        case .input, .textarea: campo.desc
        }
    }

    static func ficha(_ e: Empresa) -> FichaEmpresa {
        FichaEmpresa(
            slug: e.slug, nombre: e.nombre, marcas: e.marcas, correo: e.correo,
            direccion: e.direccion.isEmpty ? nil : e.direccion, formulario: e.formulario,
            canalSugerido: Canal(rawValue: e.canalPorDefecto.rawValue) ?? .otro, necesitaID: e.necesitaID,
            camposRequeridos: e.camposRequeridos.filter { !$0.opcional && !$0.desc.isEmpty }.map(nombre)
        )
    }

    static func ficha(_ s: Solicitud) -> FichaSolicitud {
        FichaSolicitud(
            id: s.id, numeroRegistro: s.numeroRegistro,
            derecho: Derecho(rawValue: s.derecho.rawValue) ?? .acceso,
            regimen: Regimen(rawValue: s.regimen.rawValue) ?? .rgpdUE,
            estado: Estado(rawValue: s.estado.rawValue) ?? .borrador,
            destinatarioSlug: s.destinatarioSlug, destinatarioNombre: s.destinatarioNombre,
            destinatarioCorreo: s.destinatarioCorreo, destinatarioDireccion: s.destinatarioDireccion,
            destinatarioFormulario: s.destinatarioFormulario,
            canal: Canal(rawValue: s.canal.rawValue) ?? .otro, idiomaCarta: s.idiomaCarta.rawValue,
            asunto: s.asunto, cuerpo: s.cuerpo, cuerpoEditado: s.cuerpoEditado,
            fechaCreacion: s.fechaCreacion, fechaEnvio: s.fechaEnvio, fechaBase: s.fechaBase,
            prorrogada: s.prorrogada, recordatorioActivo: s.recordatorioActivo,
            resultado: s.resultado.flatMap { Resultado(rawValue: $0.rawValue) }, notas: s.notas,
            eventos: s.eventos.map {
                FichaEvento(id: $0.id, fecha: $0.fecha, tipo: TipoEvento(rawValue: $0.tipo.rawValue) ?? .nota, nota: $0.nota)
            },
            remitente: s.remitente.map(Self.ficha),
            detalles: s.detalles.map {
                FichaDetalles(
                    marcas: $0.marcas, datoIncorrecto: $0.datoIncorrecto, datoCorrecto: $0.datoCorrecto,
                    suprimirTodo: $0.suprimirTodo, datosASuprimir: $0.datosASuprimir,
                    publicidadDirecta: $0.publicidadDirecta, motivo: $0.motivo, cartaAnterior: $0.cartaAnterior
                )
            }
        )
    }

    static func solicitud(_ s: FichaSolicitud) -> Solicitud {
        Solicitud(
            id: s.id, numeroRegistro: s.numeroRegistro,
            derecho: convertir(s.derecho), regimen: convertir(s.regimen),
            estado: AcuseNucleo.Estado(rawValue: s.estado.rawValue) ?? .borrador,
            destinatarioSlug: s.destinatarioSlug, destinatarioNombre: s.destinatarioNombre,
            destinatarioCorreo: s.destinatarioCorreo, destinatarioDireccion: s.destinatarioDireccion,
            destinatarioFormulario: s.destinatarioFormulario,
            canal: AcuseNucleo.Canal(rawValue: s.canal.rawValue) ?? .otro,
            idiomaCarta: IdiomaCarta(rawValue: s.idiomaCarta) ?? .es,
            asunto: s.asunto, cuerpo: s.cuerpo, cuerpoEditado: s.cuerpoEditado,
            fechaCreacion: s.fechaCreacion, fechaEnvio: s.fechaEnvio, fechaBase: s.fechaBase,
            prorrogada: s.prorrogada, recordatorioActivo: s.recordatorioActivo,
            resultado: s.resultado.flatMap { AcuseNucleo.Resultado(rawValue: $0.rawValue) }, notas: s.notas,
            eventos: s.eventos.map {
                Evento(id: $0.id, fecha: $0.fecha, tipo: AcuseNucleo.TipoEvento(rawValue: $0.tipo.rawValue) ?? .nota, nota: $0.nota)
            },
            remitente: s.remitente.map(perfil),
            detalles: s.detalles.map {
                DetallesCarta(
                    marcas: $0.marcas, datoIncorrecto: $0.datoIncorrecto, datoCorrecto: $0.datoCorrecto,
                    suprimirTodo: $0.suprimirTodo, datosASuprimir: $0.datosASuprimir,
                    publicidadDirecta: $0.publicidadDirecta, motivo: $0.motivo, cartaAnterior: $0.cartaAnterior
                )
            }
        )
    }
}
