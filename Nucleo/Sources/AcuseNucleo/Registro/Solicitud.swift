import Foundation

public enum Estado: String, Codable, CaseIterable, Sendable {
    case borrador
    case enviada
    case esperandoUsuario
    case respondida
    case cerrada
}

public enum Canal: String, Codable, CaseIterable, Sendable {
    case correo
    case formulario
    case postal
    case otro
}

public enum Resultado: String, Codable, CaseIterable, Sendable {
    case satisfactoria
    case insatisfactoria
    case sinRespuesta
}

public enum TipoEvento: String, Codable, CaseIterable, Sendable {
    case creada
    case enviada
    case pidenIdentificacion
    case pidenAclaracion
    case usuarioContesta
    case prorrogaComunicada
    case respuesta
    case reiteracionEnviada
    case reclamacionAnotada
    case cerrada
    case reabierta
    case nota
}

public struct Evento: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var fecha: Date
    public var tipo: TipoEvento
    public var nota: String

    public init(id: UUID = UUID(), fecha: Date, tipo: TipoEvento, nota: String = "") {
        self.id = id
        self.fecha = fecha
        self.tipo = tipo
        self.nota = nota
    }
}

/// «Mis datos»: lo que el usuario quiere recordar para la siguiente carta.
public struct Perfil: Codable, Equatable, Hashable, Sendable {
    public var nombre: String
    public var correo: String
    public var direccion: String
    public var otrosDatos: String

    public init(nombre: String = "", correo: String = "", direccion: String = "", otrosDatos: String = "") {
        self.nombre = nombre
        self.correo = correo
        self.direccion = direccion
        self.otrosDatos = otrosDatos
    }

    public var estaVacio: Bool {
        [nombre, correo, direccion, otrosDatos].allSatisfy {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}

/// Lo que el usuario eligió para redactar un borrador. Sin esto, al retomarlo la carta se volvía a
/// redactar con los valores por defecto (por ejemplo, «todos mis datos» en vez de «solo algunos»).
/// Se borra al anotar el envío: la carta ya lo contiene.
public struct DetallesCarta: Codable, Equatable, Hashable, Sendable {
    public var marcas: [String]
    public var datoIncorrecto: String
    public var datoCorrecto: String
    public var suprimirTodo: Bool
    public var datosASuprimir: String
    public var publicidadDirecta: Bool
    public var motivo: String
    /// El usuario editó la carta y después cambió datos: el texto puede no corresponder.
    public var cartaAnterior: Bool

    public init(
        marcas: [String] = [], datoIncorrecto: String = "", datoCorrecto: String = "",
        suprimirTodo: Bool = true, datosASuprimir: String = "", publicidadDirecta: Bool = true, motivo: String = "",
        cartaAnterior: Bool = false
    ) {
        self.marcas = marcas
        self.datoIncorrecto = datoIncorrecto
        self.datoCorrecto = datoCorrecto
        self.suprimirTodo = suprimirTodo
        self.datosASuprimir = datosASuprimir
        self.publicidadDirecta = publicidadDirecta
        self.motivo = motivo
        self.cartaAnterior = cartaAnterior
    }
}

/// Una solicitud del registro (PLAN 4.1).
public struct Solicitud: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: UUID
    /// «2026/0001». Lo asigna `AlmacenSolicitudes` al crear el borrador.
    public var numeroRegistro: String
    public var derecho: Derecho
    public var regimen: Regimen
    public var estado: Estado
    /// `nil` si el destinatario se escribió a mano.
    public var destinatarioSlug: String?
    public var destinatarioNombre: String
    public var destinatarioCorreo: String?
    public var destinatarioDireccion: String?
    public var destinatarioFormulario: URL?
    public var canal: Canal
    public var idiomaCarta: IdiomaCarta
    public var asunto: String
    /// Texto final que el usuario vio y envió.
    public var cuerpo: String
    public var cuerpoEditado: Bool
    public var fechaCreacion: Date
    public var fechaEnvio: Date?
    /// Fecha desde la que se cuenta el plazo (PLAN 6.1).
    public var fechaBase: Date?
    public var prorrogada: Bool
    public var recordatorioActivo: Bool
    public var resultado: Resultado?
    public var notas: String
    public var eventos: [Evento]
    /// Quién firmó la carta. Hace falta para reiterarla aunque no se guarde «Mis datos».
    public var remitente: Perfil?
    /// Solo en borradores.
    public var detalles: DetallesCarta?

    public init(
        id: UUID = UUID(),
        numeroRegistro: String,
        derecho: Derecho,
        regimen: Regimen,
        estado: Estado = .borrador,
        destinatarioSlug: String? = nil,
        destinatarioNombre: String,
        destinatarioCorreo: String? = nil,
        destinatarioDireccion: String? = nil,
        destinatarioFormulario: URL? = nil,
        canal: Canal = .correo,
        idiomaCarta: IdiomaCarta = .es,
        asunto: String = "",
        cuerpo: String = "",
        cuerpoEditado: Bool = false,
        fechaCreacion: Date,
        fechaEnvio: Date? = nil,
        fechaBase: Date? = nil,
        prorrogada: Bool = false,
        recordatorioActivo: Bool = false,
        resultado: Resultado? = nil,
        notas: String = "",
        eventos: [Evento] = [],
        remitente: Perfil? = nil,
        detalles: DetallesCarta? = nil
    ) {
        self.id = id
        self.numeroRegistro = numeroRegistro
        self.derecho = derecho
        self.regimen = regimen
        self.estado = estado
        self.destinatarioSlug = destinatarioSlug
        self.destinatarioNombre = destinatarioNombre
        self.destinatarioCorreo = destinatarioCorreo
        self.destinatarioDireccion = destinatarioDireccion
        self.destinatarioFormulario = destinatarioFormulario
        self.canal = canal
        self.idiomaCarta = idiomaCarta
        self.asunto = asunto
        self.cuerpo = cuerpo
        self.cuerpoEditado = cuerpoEditado
        self.fechaCreacion = fechaCreacion
        self.fechaEnvio = fechaEnvio
        self.fechaBase = fechaBase
        self.prorrogada = prorrogada
        self.recordatorioActivo = recordatorioActivo
        self.resultado = resultado
        self.notas = notas
        self.eventos = eventos
        self.remitente = remitente
        self.detalles = detalles
    }

    /// Verdadero si alguna vez se anotó una respuesta del responsable.
    public var tuvoRespuesta: Bool {
        eventos.contains { $0.tipo == .respuesta }
    }
}

/// Lo que rellena el flujo «Nueva solicitud» para crear un borrador.
public struct NuevaSolicitud: Equatable, Sendable {
    public var derecho: Derecho
    public var regimen: Regimen
    public var destinatarioSlug: String?
    public var destinatarioNombre: String
    public var destinatarioCorreo: String?
    public var destinatarioDireccion: String?
    public var destinatarioFormulario: URL?
    public var canal: Canal
    public var idiomaCarta: IdiomaCarta
    public var asunto: String
    public var cuerpo: String
    public var cuerpoEditado: Bool

    public init(
        derecho: Derecho,
        regimen: Regimen,
        destinatarioSlug: String? = nil,
        destinatarioNombre: String,
        destinatarioCorreo: String? = nil,
        destinatarioDireccion: String? = nil,
        destinatarioFormulario: URL? = nil,
        canal: Canal = .correo,
        idiomaCarta: IdiomaCarta = .es,
        asunto: String = "",
        cuerpo: String = "",
        cuerpoEditado: Bool = false
    ) {
        self.derecho = derecho
        self.regimen = regimen
        self.destinatarioSlug = destinatarioSlug
        self.destinatarioNombre = destinatarioNombre
        self.destinatarioCorreo = destinatarioCorreo
        self.destinatarioDireccion = destinatarioDireccion
        self.destinatarioFormulario = destinatarioFormulario
        self.canal = canal
        self.idiomaCarta = idiomaCarta
        self.asunto = asunto
        self.cuerpo = cuerpo
        self.cuerpoEditado = cuerpoEditado
    }

    /// Borrador con el destinatario tomado de una ficha de la base; la carta se rellena después.
    public init(derecho: Derecho, regimen: Regimen, empresa: Empresa, idiomaCarta: IdiomaCarta) {
        self.init(
            derecho: derecho,
            regimen: regimen,
            destinatarioSlug: empresa.slug,
            destinatarioNombre: empresa.nombre,
            destinatarioCorreo: empresa.correo,
            destinatarioDireccion: empresa.direccion.isEmpty ? nil : empresa.direccion,
            destinatarioFormulario: empresa.formulario,
            canal: empresa.canalPorDefecto,
            idiomaCarta: idiomaCarta
        )
    }
}
