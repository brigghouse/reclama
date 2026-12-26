import Foundation
import Observation

enum FiltroRegistro: String, CaseIterable, Identifiable, Sendable {
    case todas, enPlazo, vencidas, cerradas

    var id: String { rawValue }
    var titulo: String { L("filtro.\(rawValue)") }
    var vacio: String { L("filtro.\(rawValue).vacio") }
}

/// Estado de la app que ven las pantallas: el registro, las preferencias y el reloj.
/// Toda la lógica pasa por `NucleoAcuse`; aquí solo se orquesta y se refresca la interfaz.
@MainActor
@Observable
final class ModeloApp {
    let entorno: Entorno
    let nucleo: any NucleoAcuse
    let avisos: any ServicioAvisos
    private let preferencias: UserDefaults?

    private(set) var solicitudes: [FichaSolicitud] = []
    private(set) var pais: Pais?
    private(set) var bienvenidaVista: Bool
    private(set) var avisosConNombre: Bool
    private(set) var permisoAvisos: PermisoAvisos = .noPedido
    /// Último error recuperable, para enseñarlo junto a lo que falló.
    var error: String?

    private enum Clave {
        static let pais = "acuse.pais"
        static let bienvenida = "acuse.bienvenidaVista"
        static let conNombre = "acuse.avisosConNombre"
    }

    init(entorno: Entorno, nucleo: any NucleoAcuse, avisos: any ServicioAvisos, preferencias: UserDefaults?) {
        self.entorno = entorno
        self.nucleo = nucleo
        self.avisos = avisos
        self.preferencias = preferencias
        let guardado = preferencias?.string(forKey: Clave.pais).flatMap(Pais.init(rawValue:))
        if entorno.saltarBienvenida {
            pais = guardado ?? (entorno.paisReinoUnido ? .gb : .es)
            bienvenidaVista = true
        } else {
            pais = guardado
            bienvenidaVista = preferencias?.bool(forKey: Clave.bienvenida) ?? false
        }
        avisosConNombre = preferencias?.bool(forKey: Clave.conNombre) ?? false
        solicitudes = nucleo.solicitudes()
        if !nucleo.almacenDisponible { error = L("error.almacen") }
    }

    /// Modelo para la app real o para las pruebas de interfaz, según los argumentos.
    /// El núcleo es siempre `NucleoReal`; en pruebas solo cambia que el registro va en memoria.
    static func deArranque(entorno: Entorno = .actual()) -> ModeloApp {
        #if DEBUG
        if entorno.pruebasUI {
            let nucleo = NucleoReal(enMemoria: true)
            let modelo = ModeloApp(entorno: entorno, nucleo: nucleo, avisos: AvisosSimulados(), preferencias: nil)
            if entorno.sembrar { modelo.sembrar() }
            return modelo
        }
        #endif
        return ModeloApp(
            entorno: entorno, nucleo: NucleoReal(enMemoria: false),
            avisos: AvisosDelSistema(), preferencias: .standard
        )
    }

    /// Cambia al volver a primer plano, para que los días restantes no se queden en los de ayer.
    private var latido = 0
    private var programacion: Task<Void, Never>?

    var hoy: Date {
        _ = latido
        return entorno.hoy
    }

    /// Al volver a primer plano: otro día, otra zona horaria, permisos cambiados en Ajustes o un
    /// registro que no se pudo leer porque el iPhone estaba bloqueado.
    func alVolver() async {
        latido += 1
        if error == L("error.almacen"), nucleo.almacenDisponible { error = nil }
        recargar()
        await refrescarPermisoAvisos()
        reprogramarAvisos()
    }
    var regimenPorDefecto: Regimen { pais?.regimen ?? .rgpdUE }
    var idiomaCartaPorDefecto: String { pais?.idiomaCarta ?? "es" }

    // MARK: Preferencias

    func terminarBienvenida(pais: Pais) {
        self.pais = pais
        bienvenidaVista = true
        preferencias?.set(pais.rawValue, forKey: Clave.pais)
        preferencias?.set(true, forKey: Clave.bienvenida)
    }

    func fijarPais(_ pais: Pais) {
        self.pais = pais
        preferencias?.set(pais.rawValue, forKey: Clave.pais)
    }

    func fijarAvisosConNombre(_ valor: Bool) {
        avisosConNombre = valor
        preferencias?.set(valor, forKey: Clave.conNombre)
        reprogramarAvisos()
    }

    // MARK: Lectura

    func recargar() {
        solicitudes = nucleo.solicitudes()
    }

    func solicitud(_ id: UUID) -> FichaSolicitud? {
        solicitudes.first { $0.id == id }
    }

    func plazo(_ s: FichaSolicitud) -> InfoPlazo {
        nucleo.plazo(de: s, hoy: hoy)
    }

    func aspectoTaco(_ s: FichaSolicitud) -> AspectoTaco {
        switch s.estado {
        case .borrador: return .sinPlazo
        case .esperandoUsuario: return .enPausa
        case .cerrada, .respondida:
            return .cerrada(fecha: s.eventos.last { $0.tipo == .cerrada || $0.tipo == .respuesta }?.fecha)
        case .enviada:
            let p = plazo(s)
            guard let v = p.vencimiento else { return .sinPlazo }
            switch p.estado {
            case .enPlazo: return .enPlazo(dias: p.dias, vence: v)
            case .venceHoy: return .venceHoy(vence: v)
            case .vencida: return .vencida(dias: p.dias, vence: v)
            case .sinPlazo: return .sinPlazo
            }
        }
    }

    func vencida(_ s: FichaSolicitud) -> Bool {
        s.estado == .enviada && plazo(s).estado == .vencida
    }

    /// Orden del registro: borradores, luego por vencimiento ascendente, en pausa y
    /// contestadas después, cerradas al final.
    func registro(filtro: FiltroRegistro) -> [FichaSolicitud] {
        func grupo(_ s: FichaSolicitud) -> Int {
            switch s.estado {
            case .borrador: 0
            case .enviada: 1
            case .esperandoUsuario: 2
            case .respondida: 3
            case .cerrada: 4
            }
        }
        let lejos = Date.distantFuture
        let filtradas = solicitudes.filter { s in
            switch filtro {
            case .todas: true
            case .enPlazo: s.estado == .esperandoUsuario || (s.estado == .enviada && !vencida(s))
            case .vencidas: vencida(s)
            case .cerradas: s.estado == .cerrada || s.estado == .respondida
            }
        }
        return filtradas.sorted { a, b in
            let ga = grupo(a), gb = grupo(b)
            if ga != gb { return ga < gb }
            if ga == 1 {
                let va = plazo(a).vencimiento ?? lejos, vb = plazo(b).vencimiento ?? lejos
                if va != vb { return va < vb }
            }
            return a.numeroRegistro > b.numeroRegistro
        }
    }

    // MARK: Cambios

    /// Ejecuta un cambio en el núcleo, refresca y reprograma avisos. Devuelve si salió bien.
    @discardableResult
    func cambiar(_ cambio: (any NucleoAcuse) throws -> Void) -> Bool {
        do {
            try cambio(nucleo)
            error = nil
            recargar()
            reprogramarAvisos()
            return true
        } catch {
            self.error = L("error.guardar")
            recargar()
            return false
        }
    }

    func borrarTodo() {
        guard cambiar({ try $0.borrarTodo() }) else { return }
        PDFCarta.limpiar()
        pais = nil
        bienvenidaVista = false
        avisosConNombre = false
        if let preferencias {
            for clave in [Clave.pais, Clave.bienvenida, Clave.conNombre] {
                preferencias.removeObject(forKey: clave)
            }
        }
    }

    // MARK: Copia

    func exportar() -> DocumentoCopia? {
        guard let datos = try? nucleo.exportarCopia(fecha: hoy) else { return nil }
        return DocumentoCopia(datos: datos)
    }

    func importar(_ datos: Data) -> Result<ResumenImportacion, ErrorImportacion> {
        do {
            let resumen = try nucleo.importarCopia(datos)
            error = nil
            recargar()
            reprogramarAvisos()
            return .success(resumen)
        } catch let error as ErrorImportacion {
            return .failure(error)
        } catch {
            return .failure(.ilegible)
        }
    }

    // MARK: Avisos

    func refrescarPermisoAvisos() async {
        permisoAvisos = await avisos.permiso()
    }

    /// Activa o desactiva el recordatorio de una solicitud. El permiso se pide aquí, la primera
    /// vez que el usuario activa uno, y nunca antes.
    func fijarRecordatorio(_ id: UUID, activo: Bool) async {
        if activo {
            var permiso = await avisos.permiso()
            if permiso == .noPedido {
                _ = await avisos.pedirPermiso()
                permiso = await avisos.permiso()
            }
            permisoAvisos = permiso
            guard permiso == .concedido else { return }
        }
        guard var s = solicitud(id) else { return }
        s.recordatorioActivo = activo
        cambiar { try $0.guardar(s) }
    }

    func avisosPlanificados() -> [AvisoProgramado] {
        PlanificadorAvisos.planificar(
            solicitudes.map { ($0, plazo($0)) },
            ahora: hoy, conNombre: avisosConNombre, calendario: Fechas.calendario
        )
    }

    func reprogramarAvisos() {
        let plan = avisosPlanificados()
        let servicio = avisos
        // En cola: dos a la vez podrían dejar programado un aviso de una solicitud ya borrada.
        let anterior = programacion
        programacion = Task {
            await anterior?.value
            await servicio.reprogramar(plan)
        }
    }

    // MARK: Datos de ejemplo (solo en Debug, con `-pruebasUI -sembrar`)

    #if DEBUG
    /// Empresas inventadas, en la norma y el idioma del país con el que arranca la prueba.
    private func sembrar() {
        let uk = regimenPorDefecto == .ukGDPR
        func dia(_ desfase: Int) -> Date {
            Fechas.calendario.date(byAdding: .day, value: desfase, to: hoy) ?? hoy
        }
        func crear(_ derecho: Derecho, _ nombre: String, enviadaHace dias: Int?) -> UUID? {
            guard var s = try? nucleo.crearBorrador(derecho: derecho, regimen: regimenPorDefecto, hoy: dia(-(dias ?? 0))) else { return nil }
            s.destinatarioNombre = nombre
            s.destinatarioCorreo = uk ? "privacy@example.com" : "privacidad@example.com"
            if uk {
                s.idiomaCarta = "en"
                s.asunto = "Exercise of my right (Article \(derecho.articulo) UK GDPR)"
                s.cuerpo = "Sample letter to \(nombre).\n\nYours faithfully,\n\nAnn Example"
            } else {
                s.asunto = "Ejercicio del derecho (artículo \(derecho.articulo) del RGPD)"
                s.cuerpo = "Carta de ejemplo para \(nombre).\n\nAtentamente,\n\nAna Ejemplo"
            }
            try? nucleo.guardar(s)
            if let dias { try? nucleo.marcarEnviada(id: s.id, fecha: dia(-dias)) }
            return s.id
        }
        _ = crear(.acceso, uk ? "Example Telecom Ltd" : "Ejemplo Telecom, S.A.", enviadaHace: 10)
        _ = crear(.supresion, uk ? "Sample Shop" : "Tienda de Muestra", enviadaHace: 45)
        if let id = crear(.oposicion, uk ? "Sample Bank" : "Banco de Muestra", enviadaHace: 20) {
            try? nucleo.anotarRespuesta(id: id, tipo: .pidenIdentificacion, fecha: dia(-12), nota: "")
        }
        if let id = crear(.rectificacion, uk ? "Made-up Insurance" : "Aseguradora Ficticia", enviadaHace: 60) {
            try? nucleo.anotarRespuesta(id: id, tipo: .satisfactoria, fecha: dia(-40), nota: "")
        }
        _ = crear(.acceso, uk ? "Invented Gym" : "Gimnasio Inventado", enviadaHace: nil)
        recargar()
    }
    #endif
}
