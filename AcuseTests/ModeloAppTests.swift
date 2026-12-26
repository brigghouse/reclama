import XCTest
@testable import Acuse

/// La interfaz contra el núcleo de verdad, con el registro en memoria: recorrido crear → enviar → plazo → respuesta, y el
/// permiso de avisos pedido solo al activar un recordatorio.
final class ModeloAppTests: XCTestCase {
    @MainActor
    private func modelo(hoy: String = "2026-01-15", permiso: PermisoAvisos = .noPedido) -> (ModeloApp, AvisosSimulados) {
        var entorno = Entorno()
        entorno.pruebasUI = true
        entorno.saltarBienvenida = true
        entorno.fechaFija = Entorno.fecha(hoy)
        let avisos = AvisosSimulados(estado: permiso)
        let app = ModeloApp(entorno: entorno, nucleo: NucleoReal(enMemoria: true), avisos: avisos, preferencias: nil)
        return (app, avisos)
    }

    /// «2026-02-16», independiente del idioma en que arranque la app de pruebas.
    private func iso(_ fecha: Date?) -> String {
        guard let fecha else { return "nil" }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let p = cal.dateComponents([.year, .month, .day], from: fecha)
        return String(format: "%04d-%02d-%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0)
    }

    @MainActor
    private func nueva(en app: ModeloApp, derecho: Derecho = .acceso) -> ModeloNueva {
        let m = ModeloNueva(regimen: .rgpdUE, idioma: "es", perfil: nil, borrador: nil)
        m.derecho = derecho
        m.abrirManual()
        m.manualNombre = "Empresa de Prueba"
        m.manualCorreo = "privacidad@example.com"
        m.remitente.nombre = "Ana Ejemplo"
        return m
    }

    @MainActor
    func testRecorridoPrincipal() throws {
        let (app, _) = modelo()
        let m = nueva(en: app)
        XCTAssertTrue(m.destinatarioValido && m.datosValidos)
        m.redactar(con: app)
        XCTAssertNil(m.error)
        XCTAssertTrue(m.cuerpo.contains("Ana Ejemplo") && m.cuerpo.contains("Empresa de Prueba"))
        XCTAssertTrue(m.cuerpo.contains("artículo 15") && m.asunto.contains("RGPD"))
        XCTAssertFalse(m.cuerpo.contains("{{"))

        let borrador = try XCTUnwrap(m.guardarBorrador(en: app))
        XCTAssertEqual(borrador.numeroRegistro, "2026/0001")
        XCTAssertEqual(app.solicitudes.first?.estado, .borrador)
        XCTAssertEqual(app.aspectoTaco(borrador), .sinPlazo)

        let enviada = try XCTUnwrap(m.marcarEnviada(en: app, fecha: app.hoy))
        XCTAssertEqual(enviada.estado, .enviada)
        XCTAssertEqual(app.solicitudes.count, 1)
        // 15/01/2026 + 1 mes = domingo 15/02 → lunes 16/02: quedan 32 días.
        let plazo = app.plazo(enviada)
        XCTAssertEqual(plazo.estado, .enPlazo)
        XCTAssertEqual(plazo.dias, 32)
        XCTAssertEqual(iso(plazo.vencimiento), "2026-02-16")

        XCTAssertTrue(app.cambiar { try $0.anotarRespuesta(id: enviada.id, tipo: .satisfactoria, fecha: app.hoy, nota: "") })
        let respondida = try XCTUnwrap(app.solicitud(enviada.id))
        XCTAssertEqual(respondida.estado, .respondida)
        XCTAssertEqual(respondida.resultado, .satisfactoria)
        XCTAssertEqual(respondida.eventos.map(\.tipo), [.creada, .enviada, .respuesta])
        // Una transición inválida se rechaza sin romper nada.
        XCTAssertFalse(app.cambiar { try $0.marcarEnviada(id: enviada.id, fecha: app.hoy) })
        XCTAssertNotNil(app.error)
    }

    @MainActor
    func testPausaProrrogaYVencimiento() throws {
        let (app, _) = modelo()
        let m = nueva(en: app, derecho: .supresion)
        m.redactar(con: app)
        let s = try XCTUnwrap(m.marcarEnviada(en: app, fecha: app.hoy))
        app.cambiar { try $0.anotarRespuesta(id: s.id, tipo: .pidenIdentificacion, fecha: app.hoy, nota: "") }
        XCTAssertEqual(app.aspectoTaco(try XCTUnwrap(app.solicitud(s.id))), .enPausa)
        let contesta = try XCTUnwrap(Entorno.fecha("2026-01-20"))
        app.cambiar { try $0.anotarContestacionDelUsuario(id: s.id, fecha: contesta) }
        XCTAssertEqual(iso(app.plazo(try XCTUnwrap(app.solicitud(s.id))).vencimiento), "2026-02-20")
        app.cambiar { try $0.anotarRespuesta(id: s.id, tipo: .prorroga, fecha: contesta, nota: "") }
        XCTAssertEqual(iso(app.plazo(try XCTUnwrap(app.solicitud(s.id))).vencimiento), "2026-04-20")
    }

    @MainActor
    func testReglasDeVencimiento() throws {
        let nucleo = NucleoReal(enMemoria: true)
        func v(_ a: Int, _ m: Int, _ d: Int, prorrogada: Bool = false) -> [Int] {
            let cal = Fechas.calendario
            let base = cal.date(from: DateComponents(year: a, month: m, day: d, hour: 12)) ?? Date()
            var s = FichaSolicitud(numeroRegistro: "2026/0001", derecho: .acceso, regimen: .rgpdUE, fechaCreacion: base)
            s.estado = .enviada
            s.fechaBase = base
            s.prorrogada = prorrogada
            let fin = nucleo.plazo(de: s, hoy: base).vencimiento ?? base
            let p = cal.dateComponents([.year, .month, .day], from: fin)
            return [p.year ?? 0, p.month ?? 0, p.day ?? 0]
        }
        XCTAssertEqual(v(2026, 1, 31), [2026, 3, 2])   // 28/02/2026 es sábado
        XCTAssertEqual(v(2028, 1, 31), [2028, 2, 29])
        XCTAssertEqual(v(2026, 3, 31), [2026, 4, 30])
        XCTAssertEqual(v(2026, 12, 15), [2027, 1, 15])
        XCTAssertEqual(v(2026, 1, 15), [2026, 2, 16])  // 15/02/2026 es domingo
        XCTAssertEqual(v(2026, 1, 15, prorrogada: true), [2026, 4, 15])
    }

    @MainActor
    func testNumeracionNoReutilizaYCambiaConElAno() throws {
        let nucleo = NucleoReal(enMemoria: true)
        let a = try nucleo.crearBorrador(derecho: .acceso, regimen: .rgpdUE, hoy: try XCTUnwrap(Entorno.fecha("2026-05-01")))
        try nucleo.eliminar(id: a.id)
        let b = try nucleo.crearBorrador(derecho: .acceso, regimen: .rgpdUE, hoy: try XCTUnwrap(Entorno.fecha("2026-05-02")))
        let c = try nucleo.crearBorrador(derecho: .acceso, regimen: .ukGDPR, hoy: try XCTUnwrap(Entorno.fecha("2027-01-02")))
        XCTAssertEqual([a.numeroRegistro, b.numeroRegistro, c.numeroRegistro], ["2026/0001", "2026/0002", "2027/0001"])
    }

    @MainActor
    func testElPermisoSoloSePideAlActivarUnRecordatorio() async throws {
        let (app, avisos) = modelo()
        let m = nueva(en: app)
        m.redactar(con: app)
        let s = try XCTUnwrap(m.marcarEnviada(en: app, fecha: app.hoy))
        await app.refrescarPermisoAvisos()
        XCTAssertEqual(avisos.vecesPedido, 0)
        await app.fijarRecordatorio(s.id, activo: true)
        XCTAssertEqual(avisos.vecesPedido, 1)
        XCTAssertEqual(app.solicitud(s.id)?.recordatorioActivo, true)
        XCTAssertEqual(app.avisosPlanificados().count, 2)
        // Al cerrar se cancelan.
        app.cambiar { try $0.cerrar(id: s.id, fecha: app.hoy) }
        XCTAssertTrue(app.avisosPlanificados().isEmpty)
    }

    /// Reiterar funciona aunque el usuario no guarde «Mis datos»: firma quien firmó la original.
    @MainActor
    func testReiterarSinPerfilGuardado() throws {
        let (app, _) = modelo()
        let m = nueva(en: app, derecho: .supresion)
        m.redactar(con: app)
        let s = try XCTUnwrap(m.marcarEnviada(en: app, fecha: app.hoy))
        XCTAssertNil(app.nucleo.perfil())
        let hoy = try XCTUnwrap(Entorno.fecha("2026-03-01"))
        let carta = try app.nucleo.redactarReiteracion(de: s, remitente: FichaPerfil(), hoy: hoy)
        XCTAssertTrue(carta.cuerpo.contains("Ana Ejemplo") && carta.cuerpo.contains("artículo 17"))
        XCTAssertTrue(carta.asunto.contains(s.numeroRegistro))
        XCTAssertTrue(app.cambiar { try $0.anotarEvento(id: s.id, tipo: .reiteracionEnviada, fecha: hoy, nota: "") })
    }

    @MainActor
    func testPermisoDenegadoNoActivaElRecordatorio() async throws {
        let (app, avisos) = modelo(permiso: .denegado)
        let m = nueva(en: app)
        m.redactar(con: app)
        let s = try XCTUnwrap(m.marcarEnviada(en: app, fecha: app.hoy))
        await app.fijarRecordatorio(s.id, activo: true)
        XCTAssertEqual(avisos.vecesPedido, 0)
        XCTAssertEqual(app.permisoAvisos, .denegado)
        XCTAssertEqual(app.solicitud(s.id)?.recordatorioActivo, false)
    }

    @MainActor
    func testCartasEnLosDosIdiomasYRegimenes() throws {
        let nucleo = NucleoReal(enMemoria: true)
        for derecho in Derecho.allCases {
            for regimen in Regimen.allCases {
                for idioma in ["es", "en"] {
                    var c = ContextoCarta()
                    c.derecho = derecho
                    c.regimen = regimen
                    c.idioma = idioma
                    c.remitente.nombre = "Ana Ejemplo"
                    c.destinatarioNombre = "Empresa de Prueba"
                    c.datoIncorrecto = "Calle Vieja 1"
                    c.datoCorrecto = "Calle Nueva 2"
                    let carta = try nucleo.redactar(c)
                    let articulo = idioma == "es" ? "artículo \(derecho.articulo)" : "Article \(derecho.articulo)"
                    XCTAssertTrue(carta.cuerpo.contains(articulo), "\(derecho) \(regimen) \(idioma)")
                    XCTAssertEqual(carta.cuerpo.contains("UK GDPR"), regimen == .ukGDPR)
                    XCTAssertFalse(carta.cuerpo.contains("\n\n\n"))
                    XCTAssertFalse(carta.asunto.isEmpty)
                }
            }
        }
        XCTAssertThrowsError(try nucleo.redactar(ContextoCarta()))
    }

    @MainActor
    func testOrdenDelRegistroYBorrarTodo() throws {
        var entorno = Entorno()
        entorno.pruebasUI = true
        entorno.saltarBienvenida = true
        entorno.fechaFija = Entorno.fecha("2026-03-15")
        let nucleo = NucleoReal(enMemoria: true)
        let app = ModeloApp(entorno: entorno, nucleo: nucleo, avisos: AvisosSimulados(), preferencias: nil)
        let hoy = app.hoy
        func crear(_ nombre: String, hace dias: Int?) throws {
            var s = try nucleo.crearBorrador(derecho: .acceso, regimen: .rgpdUE, hoy: hoy)
            s.destinatarioNombre = nombre
            try nucleo.guardar(s)
            if let dias {
                try nucleo.marcarEnviada(id: s.id, fecha: hoy.addingTimeInterval(-Double(dias) * 86_400))
            }
        }
        try crear("Reciente", hace: 2)
        try crear("Vencida", hace: 45)
        try crear("Borrador", hace: nil)
        app.recargar()
        XCTAssertEqual(app.registro(filtro: .todas).map(\.destinatarioNombre), ["Borrador", "Vencida", "Reciente"])
        XCTAssertEqual(app.registro(filtro: .vencidas).map(\.destinatarioNombre), ["Vencida"])
        XCTAssertEqual(app.registro(filtro: .enPlazo).map(\.destinatarioNombre), ["Reciente"])
        XCTAssertTrue(app.registro(filtro: .cerradas).isEmpty)
        app.borrarTodo()
        XCTAssertTrue(app.solicitudes.isEmpty)
        XCTAssertFalse(app.bienvenidaVista)
    }
}
