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

    /// Artículo 21: la publicidad se rechaza sin motivos; lo demás, por la situación particular.
    @MainActor
    func testLaOposicionGeneralPideMotivos() {
        let (app, _) = modelo()
        let m = nueva(en: app, derecho: .oposicion)
        m.publicidadDirecta = true
        XCTAssertTrue(m.datosValidos)
        m.publicidadDirecta = false
        m.motivo = "  "
        XCTAssertFalse(m.datosValidos)
        m.motivo = "Ya no soy cliente."
        XCTAssertTrue(m.datosValidos)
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
        XCTAssertEqual(app.aspecto(borrador), .sinPlazo)

        let enviada = try XCTUnwrap(m.marcarEnviada(en: app, fecha: app.hoy))
        XCTAssertEqual(enviada.estado, .enviada)
        XCTAssertEqual(app.solicitudes.count, 1)
        // 15/01/2026 + 1 mes = domingo 15/02 → lunes 16/02: quedan 32 días.
        let plazo = app.plazo(enviada)
        XCTAssertEqual(plazo.estado, .enPlazo)
        XCTAssertEqual(plazo.dias, 32)
        XCTAssertEqual(app.restante(enviada), 1)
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
        XCTAssertEqual(app.aspecto(try XCTUnwrap(app.solicitud(s.id))), .enPausa)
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
    func testGruposDeLaListaYBorrarTodo() throws {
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
        XCTAssertEqual(app.grupos, [.enCurso, .borradores])
        let enCurso = app.solicitudes(de: .enCurso)
        XCTAssertEqual(enCurso.map(\.destinatarioNombre), ["Vencida", "Reciente"], "Lo vencido, primero")
        XCTAssertEqual(app.solicitudes(de: .borradores).map(\.destinatarioNombre), ["Borrador"])
        XCTAssertTrue(app.solicitudes(de: .cerradas).isEmpty)
        // Quedan 27 o 28 días de un mes: el anillo casi lleno, y vacío si ya venció.
        let reciente = try XCTUnwrap(enCurso.last)
        XCTAssertGreaterThan(app.restante(reciente), 0.85)
        XCTAssertLessThan(app.restante(reciente), 1)
        XCTAssertEqual(app.restante(try XCTUnwrap(enCurso.first)), 0)
        app.borrarTodo()
        XCTAssertTrue(app.solicitudes.isEmpty)
        XCTAssertFalse(app.bienvenidaVista)
    }

    // MARK: Carta con datos equivocados

    /// Retomar un borrador y cambiar el idioma no puede convertir «solo mi teléfono» en «todo».
    @MainActor
    func testRetomarUnBorradorConservaLoQueSePide() throws {
        let (app, _) = modelo()
        let m = nueva(en: app, derecho: .supresion)
        m.suprimirTodo = false
        m.datosASuprimir = "Mi teléfono"
        m.redactar(con: app)
        let borrador = try XCTUnwrap(m.guardarBorrador(en: app))
        let otro = ModeloNueva(regimen: .rgpdUE, idioma: "es", perfil: nil, borrador: borrador)
        otro.idioma = "en"
        otro.redactar(con: app)
        XCTAssertTrue(otro.cuerpo.contains("Mi teléfono"), otro.cuerpo)
        XCTAssertTrue(otro.asunto.contains("Article 17"))
        XCTAssertFalse(otro.desactualizada)
    }

    /// Una carta editada no se pisa, pero si cambia el destinatario se avisa y no se da por buena.
    @MainActor
    func testCartaEditadaYDestinatarioNuevo() throws {
        let (app, _) = modelo()
        let m = nueva(en: app)
        m.redactar(con: app)
        m.cuerpo += "\nAñadido mío"
        m.redactar(con: app)
        XCTAssertFalse(m.desactualizada, "Sin cambiar datos no hay nada que avisar")
        m.manualNombre = "Otra Empresa"
        m.redactar(con: app)
        XCTAssertTrue(m.desactualizada)
        XCTAssertTrue(m.cuerpo.contains("Añadido mío"))
        // El aviso sobrevive a guardar el borrador y volver.
        let borrador = try XCTUnwrap(m.guardarBorrador(en: app))
        let otro = ModeloNueva(regimen: .rgpdUE, idioma: "es", perfil: nil, borrador: borrador)
        XCTAssertTrue(otro.desactualizada)
        otro.redactar(con: app, forzar: true)
        XCTAssertFalse(otro.desactualizada)
        XCTAssertTrue(otro.cuerpo.contains("Otra Empresa"))
        XCTAssertFalse(otro.cuerpo.contains("Empresa de Prueba"))
        m.conservarTexto()
        m.redactar(con: app)
        XCTAssertFalse(m.desactualizada)
    }

    /// Una vez anotada, el flujo que sigue en pantalla no puede devolverla a borrador.
    @MainActor
    func testLaSolicitudAnotadaNoVuelveABorrador() throws {
        let (app, _) = modelo()
        let m = nueva(en: app)
        m.redactar(con: app)
        let s = try XCTUnwrap(m.marcarEnviada(en: app, fecha: app.hoy))
        XCTAssertTrue(m.terminada)
        XCTAssertNil(m.guardarBorrador(en: app))
        XCTAssertEqual(app.solicitud(s.id)?.estado, .enviada)
        XCTAssertNil(app.solicitud(s.id)?.detalles)
    }

    /// El número de cliente de una empresa no se propone en la carta a otra.
    @MainActor
    func testElNumeroDeClienteNoPasaAOtraEmpresa() throws {
        let (app, _) = modelo()
        let m = nueva(en: app)
        m.remitente.otrosDatos = "Cliente 12345"
        m.recordar = true
        m.redactar(con: app)
        XCTAssertTrue(m.cuerpo.contains("Cliente 12345"))
        let s = try XCTUnwrap(m.guardarBorrador(en: app))
        XCTAssertEqual(s.remitente?.otrosDatos, "Cliente 12345")
        XCTAssertEqual(app.nucleo.perfil()?.nombre, "Ana Ejemplo")
        XCTAssertEqual(app.nucleo.perfil()?.otrosDatos, "")
        let conOtros = FichaPerfil(nombre: "Ana", otrosDatos: "Cliente 12345")
        XCTAssertEqual(ModeloNueva(regimen: .rgpdUE, idioma: "es", perfil: conOtros, borrador: nil).remitente.otrosDatos, "")
    }

    /// Intro en el asunto no lo parte, y el párrafo de marcas va separado del siguiente.
    @MainActor
    func testAsuntoEnUnaLineaYParrafos() throws {
        let (app, _) = modelo()
        let m = nueva(en: app)
        m.manual = false
        m.empresa = FichaEmpresa(slug: "x", nombre: "Banco X", marcas: ["Marca X"], correo: "a@example.com", canalSugerido: .correo)
        m.redactar(con: app)
        XCTAssertTrue(m.cuerpo.contains("Marca X.\n\nLes solicito"), m.cuerpo)
        m.asunto += "\nurgente\n"
        let s = try XCTUnwrap(m.guardarBorrador(en: app))
        XCTAssertFalse(s.asunto.contains("\n"))
        XCTAssertTrue(s.asunto.hasSuffix(" urgente"))
    }

    // MARK: Copia

    @MainActor
    func testExportarEImportar() throws {
        let (origen, _) = modelo()
        let m = nueva(en: origen)
        m.recordar = true
        m.redactar(con: origen)
        _ = try XCTUnwrap(m.marcarEnviada(en: origen, fecha: origen.hoy))
        let datos = try XCTUnwrap(origen.exportar()).datos
        let (destino, _) = modelo()
        XCTAssertEqual(try destino.nucleo.leerCopia(datos).solicitudes, 1)
        XCTAssertTrue(try destino.nucleo.leerCopia(datos).traePerfil)
        XCTAssertTrue(destino.solicitudes.isEmpty, "Leer no importa")
        XCTAssertEqual(destino.importar(datos), .success(ResumenImportacion(anadidas: 1, duplicadas: 0, renumeradas: 0, perfilImportado: true)))
        XCTAssertEqual(destino.solicitudes.first?.destinatarioNombre, "Empresa de Prueba")
        XCTAssertEqual(destino.importar(datos), .success(ResumenImportacion(anadidas: 0, duplicadas: 1, renumeradas: 0, perfilImportado: false)))
    }

    @MainActor
    func testFicherosAjenosNoCambianNada() throws {
        let (app, _) = modelo()
        XCTAssertEqual(app.importar(Data("hola".utf8)), .failure(.noEsCopia))
        XCTAssertEqual(app.importar(Data(#"{"version":9}"#.utf8)), .failure(.versionNueva))
        XCTAssertEqual(app.importar(Data(#"{"version":1,"exportado":"2026-01-01T00:00:00Z","solicitudes":[{}]}"#.utf8)), .failure(.danada))
        XCTAssertTrue(app.solicitudes.isEmpty)

        let carpeta = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: carpeta) }
        XCTAssertThrowsError(try LectorCopia.leer(carpeta)) { XCTAssertEqual($0 as? ErrorImportacion, .ilegible) }
        let grande = carpeta.appendingPathComponent("grande.json")
        try Data(count: LectorCopia.limite + 1).write(to: grande)
        XCTAssertThrowsError(try LectorCopia.leer(grande)) { XCTAssertEqual($0 as? ErrorImportacion, .demasiadoGrande) }
        let vacio = carpeta.appendingPathComponent("vacio.json")
        try Data().write(to: vacio)
        XCTAssertThrowsError(try app.nucleo.leerCopia((try? LectorCopia.leer(vacio)) ?? Data()))
    }

    /// Todas las claves que se usan con plural o por caso existen en los dos idiomas.
    func testTextosDeLaCopia() throws {
        for idioma in ["es", "en"] {
            let ruta = try XCTUnwrap(Bundle.main.path(forResource: idioma, ofType: "lproj"))
            let paquete = try XCTUnwrap(Bundle(path: ruta))
            let casos = [ErrorImportacion.demasiadoGrande, .noEsCopia, .versionNueva, .danada, .ilegible]
            let claves = casos.map { "importar.error.\($0.rawValue)" }
                + ["resumen", "anadidas", "duplicadas", "renumeradas"].flatMap { ["importar.\($0).uno", "importar.\($0).otros"] }
            for clave in claves {
                XCTAssertNotEqual(paquete.localizedString(forKey: clave, value: nil, table: nil), clave, idioma)
            }
        }
    }

    // MARK: Privacidad

    @MainActor
    func testLaCortinaTapaYSeRetira() {
        let cortina = Cortina()
        cortina.poner()
        XCTAssertEqual(cortina.ventana?.isHidden, false)
        XCTAssertGreaterThan(cortina.ventana?.windowLevel.rawValue ?? 0, UIWindow.Level.alert.rawValue)
        cortina.quitar()
        XCTAssertNil(cortina.ventana)
    }

    @MainActor
    func testLosPDFTemporalesSeBorran() throws {
        let url = try XCTUnwrap(PDFCarta.fichero(numero: "2026/0009", asunto: "A", cuerpo: "B", pieFirma: "C"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        PDFCarta.limpiar()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }
}
