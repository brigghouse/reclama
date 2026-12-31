import Foundation
import Observation

enum RutaNueva: Hashable, Sendable {
    case empresas, manual, carta
}

/// Estado de «Nueva solicitud»: el formulario y su carta.
@MainActor
@Observable
final class ModeloNueva {
    // Qué se pide. El acceso es lo habitual para empezar; se cambia con un toque.
    var derecho: Derecho? = .acceso
    var regimen: Regimen
    // A quién
    var consulta = ""
    var soloMiPais = true
    var resultados: [FichaEmpresa] = []
    var cargando = false
    var empresa: FichaEmpresa?
    var manual = false
    var manualNombre = ""
    var manualCorreo = ""
    var manualDireccion = ""
    // Quién firma y qué detalla
    var remitente = FichaPerfil()
    var recordar = false
    var datoIncorrecto = ""
    var datoCorrecto = ""
    var suprimirTodo = true
    var datosASuprimir = ""
    var publicidadDirecta = true
    var motivo = ""
    // La carta
    var idioma: String
    var asunto = ""
    var cuerpo = ""
    private(set) var cuerpoGenerado = ""
    private(set) var asuntoGenerado = ""
    /// Borrador en el registro. Se crea al llegar a la carta o al guardar a medias.
    private(set) var borrador: FichaSolicitud?
    var error: String?
    /// La carta editada se escribió con otros datos (destinatario, derecho, norma, idioma o firma).
    /// Mientras sea cierto no se puede enviar: el usuario decide si la redacta de nuevo.
    private(set) var desactualizada = false
    private var contextoRedactado: ContextoCarta?
    /// Ya está anotada como enviada: nada de este flujo puede volver a tocarla.
    private(set) var terminada = false
    /// Por dónde la entregó el usuario, si no fue por correo.
    var canalUsado: Canal?

    /// Hay que volver a redactar al abrir la carta (se viene del formulario).
    var pendienteDeRedactar = true

    init(regimen: Regimen, idioma: String, perfil: FichaPerfil?, borrador: FichaSolicitud?) {
        self.regimen = regimen
        self.idioma = idioma
        if let perfil {
            remitente = perfil
            // El número de cliente es de una empresa concreta: no se propone para otra.
            remitente.otrosDatos = ""
            recordar = true
        }
        if let borrador {
            self.borrador = borrador
            derecho = borrador.derecho
            self.regimen = borrador.regimen
            self.idioma = borrador.idiomaCarta
            if let firma = borrador.remitente { remitente = firma }
            if let slug = borrador.destinatarioSlug {
                // Elegida del directorio: se conserva con su formulario.
                empresa = FichaEmpresa(
                    slug: slug, nombre: borrador.destinatarioNombre, correo: borrador.destinatarioCorreo,
                    direccion: borrador.destinatarioDireccion, formulario: borrador.destinatarioFormulario,
                    canalSugerido: borrador.canal
                )
                empresa?.marcas = borrador.detalles?.marcas ?? []
            } else if !borrador.destinatarioNombre.isEmpty {
                manual = true
                manualNombre = borrador.destinatarioNombre
                manualCorreo = borrador.destinatarioCorreo ?? ""
                manualDireccion = borrador.destinatarioDireccion ?? ""
            }
            asunto = borrador.asunto
            cuerpo = borrador.cuerpo
            cuerpoGenerado = borrador.cuerpoEditado ? "\u{0}" : borrador.cuerpo
            asuntoGenerado = borrador.asunto
            if let d = borrador.detalles {
                datoIncorrecto = d.datoIncorrecto
                datoCorrecto = d.datoCorrecto
                suprimirTodo = d.suprimirTodo
                datosASuprimir = d.datosASuprimir
                publicidadDirecta = d.publicidadDirecta
                motivo = d.motivo
                desactualizada = d.cartaAnterior
            }
            // Sin editar, se redacta otra vez: la fecha de la carta es la de hoy.
            pendienteDeRedactar = borrador.cuerpo.isEmpty || (!borrador.cuerpoEditado && borrador.detalles != nil)
            contextoRedactado = contexto(hoy: .distantPast)
        }
    }

    var hayDatos: Bool {
        empresa != nil || !manualNombre.isEmpty || borrador != nil
    }

    var editada: Bool { !cuerpoGenerado.isEmpty && (cuerpo != cuerpoGenerado || asunto != asuntoGenerado) }

    // MARK: Destinatario

    var destinatarioNombre: String {
        manual ? manualNombre.trimmingCharacters(in: .whitespacesAndNewlines) : (empresa?.nombre ?? "")
    }

    var destinatarioCorreo: String {
        manual ? manualCorreo.trimmingCharacters(in: .whitespacesAndNewlines) : (empresa?.correo ?? "")
    }

    var destinatarioDireccion: String {
        manual ? manualDireccion.trimmingCharacters(in: .whitespacesAndNewlines) : (empresa?.direccion ?? "")
    }

    var formulario: URL? { manual ? nil : empresa?.formulario }

    var errorCorreoManual: String? {
        let c = manualCorreo.trimmingCharacters(in: .whitespaces)
        return (!c.isEmpty && !Correo.pareceCorreo(c)) ? L("nueva.manual.correoInvalido") : nil
    }

    var puedeContinuar: Bool { destinatarioValido && datosValidos }

    /// Adónde va la carta: correo, web del formulario o dirección postal.
    var destinoVisible: String {
        !destinatarioCorreo.isEmpty ? destinatarioCorreo
            : formulario?.host() ?? destinatarioDireccion.replacingOccurrences(of: "\n", with: ", ")
    }

    /// Un asunto es una sola línea: Intro en el campo no puede partirlo.
    private var asuntoEnUnaLinea: String {
        asunto.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
    }

    var destinatarioValido: Bool {
        if manual {
            guard !destinatarioNombre.isEmpty, errorCorreoManual == nil else { return false }
            return !destinatarioCorreo.isEmpty || !destinatarioDireccion.isEmpty
        }
        return empresa != nil
    }

    func elegir(_ e: FichaEmpresa) {
        empresa = e
        manual = false
    }

    func abrirManual() {
        manual = true
        empresa = nil
        if manualNombre.isEmpty { manualNombre = consulta.trimmingCharacters(in: .whitespaces) }
    }

    // MARK: Datos

    var datosValidos: Bool {
        guard !remitente.nombre.trimmingCharacters(in: .whitespaces).isEmpty, let derecho else { return false }
        switch derecho {
        case .rectificacion:
            return !datoIncorrecto.trimmingCharacters(in: .whitespaces).isEmpty
                && !datoCorrecto.trimmingCharacters(in: .whitespaces).isEmpty
        case .supresion:
            return suprimirTodo || !datosASuprimir.trimmingCharacters(in: .whitespaces).isEmpty
        case .oposicion:
            // Artículo 21: solo la publicidad directa se rechaza sin dar motivos.
            return publicidadDirecta || !motivo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .acceso:
            return true
        }
    }

    // MARK: Carta

    private func contexto(hoy: Date) -> ContextoCarta {
        var c = ContextoCarta()
        c.derecho = derecho ?? .acceso
        c.regimen = regimen
        c.idioma = idioma
        c.fecha = hoy
        c.remitente = remitente
        c.destinatarioNombre = destinatarioNombre
        c.destinatarioDireccion = destinatarioDireccion
        c.marcas = manual ? [] : (empresa?.marcas ?? [])
        c.datoIncorrecto = datoIncorrecto
        c.datoCorrecto = datoCorrecto
        c.suprimirTodo = suprimirTodo
        c.datosASuprimir = datosASuprimir
        c.publicidadDirecta = publicidadDirecta
        c.motivo = motivo
        return c
    }

    /// Redacta la carta con lo introducido. Si el usuario la había editado, no la pisa
    /// salvo con `forzar`; si han cambiado los datos, la marca como `desactualizada`.
    func redactar(con app: ModeloApp, forzar: Bool = false) {
        do {
            let carta = try app.nucleo.redactar(contexto(hoy: app.hoy))
            let actual = contexto(hoy: .distantPast)
            if forzar || !editada || cuerpo.isEmpty {
                asunto = carta.asunto
                cuerpo = carta.cuerpo
                contextoRedactado = actual
                desactualizada = false
            } else if actual != contextoRedactado {
                desactualizada = true
            }
            asuntoGenerado = carta.asunto
            cuerpoGenerado = carta.cuerpo
            error = nil
        } catch {
            self.error = L("nueva.carta.error")
        }
    }

    /// El usuario ha revisado su texto y lo mantiene con los datos nuevos.
    func conservarTexto() {
        contextoRedactado = contexto(hoy: .distantPast)
        desactualizada = false
    }

    /// Crea o actualiza el borrador en el registro con el estado actual del flujo.
    @discardableResult
    func guardarBorrador(en app: ModeloApp) -> FichaSolicitud? {
        guard let derecho, !terminada else { return nil }
        if asunto != asuntoEnUnaLinea { asunto = asuntoEnUnaLinea }
        var s: FichaSolicitud
        if let existente = borrador {
            s = existente
        } else {
            guard let creado = try? app.nucleo.crearBorrador(derecho: derecho, regimen: regimen, hoy: app.hoy) else {
                error = L("error.guardar")
                return nil
            }
            s = creado
        }
        s.derecho = derecho
        s.regimen = regimen
        s.destinatarioSlug = manual ? nil : empresa?.slug
        s.destinatarioNombre = destinatarioNombre
        s.destinatarioCorreo = destinatarioCorreo.isEmpty ? nil : destinatarioCorreo
        s.destinatarioDireccion = destinatarioDireccion.isEmpty ? nil : destinatarioDireccion
        s.destinatarioFormulario = formulario
        if !destinatarioCorreo.isEmpty {
            s.canal = .correo
        } else if formulario != nil {
            s.canal = .formulario
        } else {
            s.canal = .postal
        }
        if let canalUsado { s.canal = canalUsado }
        s.idiomaCarta = idioma
        s.asunto = asunto
        s.cuerpo = cuerpo
        s.cuerpoEditado = editada
        s.remitente = remitente.vacio ? nil : remitente
        s.detalles = FichaDetalles(
            marcas: manual ? [] : (empresa?.marcas ?? []), datoIncorrecto: datoIncorrecto, datoCorrecto: datoCorrecto,
            suprimirTodo: suprimirTodo, datosASuprimir: datosASuprimir, publicidadDirecta: publicidadDirecta,
            motivo: motivo, cartaAnterior: desactualizada
        )
        let guardada = s
        guard app.cambiar({ try $0.guardar(guardada) }) else {
            error = L("error.guardar")
            return nil
        }
        borrador = guardada
        if recordar {
            var perfil = remitente
            perfil.otrosDatos = ""
            app.cambiar { try $0.guardarPerfil(perfil) }
        }
        return guardada
    }

    /// Anota la solicitud como enviada en la fecha indicada. Devuelve la ficha ya registrada.
    func marcarEnviada(en app: ModeloApp, fecha: Date) -> FichaSolicitud? {
        guard let s = guardarBorrador(en: app) else { return nil }
        guard app.cambiar({ try $0.marcarEnviada(id: s.id, fecha: fecha) }) else {
            error = L("error.guardar")
            return nil
        }
        terminada = true
        return app.solicitud(s.id)
    }
}
