import Foundation
import Observation

enum PasoNueva: Int, Hashable, Sendable {
    case derecho = 1, destinatario, datos, carta

    var nombre: String {
        switch self {
        case .derecho: L("paso.derecho")
        case .destinatario: L("paso.destinatario")
        case .datos: L("paso.datos")
        case .carta: L("paso.carta")
        }
    }
}

/// Estado del flujo «Nueva solicitud» (P2–P5).
@MainActor
@Observable
final class ModeloNueva {
    // P2
    var derecho: Derecho?
    var regimen: Regimen
    // P3
    var consulta = ""
    var soloMiPais = true
    var resultados: [FichaEmpresa] = []
    var cargando = false
    var empresa: FichaEmpresa?
    var manual = false
    var manualNombre = ""
    var manualCorreo = ""
    var manualDireccion = ""
    // P4
    var remitente = FichaPerfil()
    var recordar = false
    var datoIncorrecto = ""
    var datoCorrecto = ""
    var suprimirTodo = true
    var datosASuprimir = ""
    var publicidadDirecta = true
    var motivo = ""
    // P5
    var idioma: String
    var asunto = ""
    var cuerpo = ""
    private(set) var cuerpoGenerado = ""
    private(set) var asuntoGenerado = ""
    /// Borrador en el registro. Se crea al llegar a la carta o al guardar a medias.
    private(set) var borrador: FichaSolicitud?
    var error: String?
    /// Hay que volver a redactar al entrar en P5 (se viene de P4 con datos nuevos).
    var pendienteDeRedactar = true

    init(regimen: Regimen, idioma: String, perfil: FichaPerfil?, borrador: FichaSolicitud?) {
        self.regimen = regimen
        self.idioma = idioma
        if let perfil {
            remitente = perfil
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
            pendienteDeRedactar = borrador.cuerpo.isEmpty
        }
    }

    var hayDatos: Bool {
        derecho != nil || empresa != nil || !manualNombre.isEmpty || borrador != nil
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
        default:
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

    /// Redacta la carta con lo introducido. Si el usuario la había editado, no la pisa salvo
    /// que se pida con `forzar` («Restablecer texto» o cambio de idioma).
    func redactar(con app: ModeloApp, forzar: Bool = false) {
        do {
            let carta = try app.nucleo.redactar(contexto(hoy: app.hoy))
            if forzar || !editada || cuerpo.isEmpty {
                asunto = carta.asunto
                cuerpo = carta.cuerpo
            }
            asuntoGenerado = carta.asunto
            cuerpoGenerado = carta.cuerpo
            error = nil
        } catch {
            self.error = L("nueva.carta.error")
        }
    }

    /// Crea o actualiza el borrador en el registro con el estado actual del flujo.
    @discardableResult
    func guardarBorrador(en app: ModeloApp) -> FichaSolicitud? {
        guard let derecho else { return nil }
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
        s.idiomaCarta = idioma
        s.asunto = asunto
        s.cuerpo = cuerpo
        s.cuerpoEditado = editada
        s.remitente = remitente.vacio ? nil : remitente
        let guardada = s
        guard app.cambiar({ try $0.guardar(guardada) }) else {
            error = L("error.guardar")
            return nil
        }
        borrador = guardada
        if recordar {
            let perfil = remitente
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
        return app.solicitud(s.id)
    }
}
