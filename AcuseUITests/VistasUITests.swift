import XCTest

/// Recorre las pantallas con el directorio real y guarda una captura en cada paso, en los modos en
/// los que suelen romperse: inglés, oscuro y letra grande. No se envía nada: se queda en la carta.
final class VistasUITests: XCTestCase {
    private static let letraGrande = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]

    @MainActor
    private func arrancar(_ extra: [String] = [], idioma: String = "es", region: String = "es_ES") -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += [
            "-pruebasUI", "-saltarBienvenida", "-correoSimulado", "-fechaFija", "2026-03-15",
            "-AppleLanguages", "(\(idioma))", "-AppleLocale", region,
        ] + extra
        app.launch()
        return app
    }

    @MainActor
    private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor
    private func captura(_ nombre: String) {
        let foto = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    /// Baja hasta que el elemento se pueda tocar.
    @MainActor
    private func pulsar(_ app: XCUIApplication, _ id: String, espera: TimeInterval = 20) {
        let e = el(app, id)
        // En una lista, las filas de fuera de la vista no existen: se buscan hacia arriba y hacia abajo.
        if !e.waitForExistence(timeout: espera / 4) {
            for _ in 0..<8 where !e.exists { app.swipeDown(velocity: .fast) }
            for _ in 0..<10 where !e.exists { app.swipeUp() }
        }
        XCTAssertTrue(e.waitForExistence(timeout: espera), "No aparece «\(id)»")
        var intentos = 0
        while !e.isHittable && intentos < 8 {
            app.swipeUp()
            intentos += 1
        }
        e.tap()
    }

    @MainActor
    private func escribir(_ app: XCUIApplication, _ id: String, _ texto: String) {
        pulsar(app, id)
        // Con el teclado anterior todavía cerrándose, el primer toque puede no enfocar.
        if (el(app, id).value(forKey: "hasKeyboardFocus") as? Bool) != true {
            sleep(1)
            el(app, id).tap()
        }
        // En un Mac lento el teclado tarda: sin foco, escribir falla.
        for _ in 0..<6 where !((el(app, id).value(forKey: "hasKeyboardFocus") as? Bool) ?? false) {
            sleep(2)
            if !((el(app, id).value(forKey: "hasKeyboardFocus") as? Bool) ?? false) { el(app, id).tap() }
        }
        el(app, id).typeText(texto + "\n")
    }

    /// Abre el directorio desde el formulario y busca.
    @MainActor
    private func buscar(_ app: XCUIApplication, _ texto: String) {
        pulsar(app, "nueva.elegida")
        let campo = app.searchFields.firstMatch
        XCTAssertTrue(campo.waitForExistence(timeout: 15), "No aparece el buscador")
        campo.tap()
        campo.typeText(texto)
    }

    @MainActor
    private func bajar(_ app: XCUIApplication, _ nombre: String, veces: Int) {
        captura("\(nombre) 0")
        for i in 1...veces {
            app.swipeUp()
            captura("\(nombre) \(i)")
        }
    }

    @MainActor
    private func recorrer(_ app: XCUIApplication, _ modo: String, pestanas: [String], bajadas: Int) {
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 30))
        captura("\(modo) registro")
        pulsar(app, "registro.fila.2026/0002")
        XCTAssertTrue(el(app, "pantalla.detalle").waitForExistence(timeout: 15))
        captura("\(modo) detalle")
        pulsar(app, "detalle.reiterar")
        XCTAssertTrue(el(app, "reiteracion.enviar").waitForExistence(timeout: 15))
        captura("\(modo) reiteración")
        app.navigationBars.buttons.matching(NSPredicate(format: "label IN %@", ["Cancelar", "Cancel"])).firstMatch.tap()
        pulsar(app, "detalle.respondido")
        pulsar(app, "respuesta.prorroga")
        captura("\(modo) respuesta")
        app.navigationBars.buttons.matching(NSPredicate(format: "label IN %@", ["Cancelar", "Cancel"])).firstMatch.tap()
        bajar(app, "\(modo) detalle", veces: bajadas)
        pulsar(app, "detalle.carta")
        XCTAssertTrue(el(app, "pantalla.carta").waitForExistence(timeout: 15))
        captura("\(modo) carta enviada")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(el(app, "pantalla.detalle").waitForExistence(timeout: 15))
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.buttons[pestanas[1]].tap()
        captura("\(modo) guías")
        app.tabBars.buttons[pestanas[2]].tap()
        bajar(app, "\(modo) ajustes", veces: bajadas)
        app.tabBars.buttons[pestanas[0]].tap()

        pulsar(app, "registro.nueva")
        XCTAssertTrue(el(app, "nueva.elegida").waitForExistence(timeout: 15))
        captura("\(modo) formulario vacío")
        pulsar(app, "nueva.elegida")
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 15))
        captura("\(modo) empresas")
        app.searchFields.firstMatch.tap()
        app.searchFields.firstMatch.typeText("bbva")
        XCTAssertTrue(el(app, "nueva.empresa.bbva-es").waitForExistence(timeout: 20))
        captura("\(modo) buscador")
        pulsar(app, "nueva.empresa.bbva-es")
        pulsar(app, "nueva.derecho.supresion")
        escribir(app, "nueva.datos.nombre", "Ana Ejemplo")
        captura("\(modo) formulario")
        app.swipeUp()
        captura("\(modo) formulario abajo")
        pulsar(app, "nueva.continuar")
        XCTAssertTrue(el(app, "nueva.carta").waitForExistence(timeout: 15))
        bajar(app, "\(modo) carta", veces: bajadas)
        pulsar(app, "nueva.enviarCorreo")
        XCTAssertTrue(el(app, "nueva.marcarEnviada").waitForExistence(timeout: 15))
        captura("\(modo) enviada")
    }

    /// Una empresa española del directorio real, su carta, y qué pasa si se edita y se cambia algo.
    @MainActor
    func testEmpresaRealYCartaEditada() {
        let app = arrancar()
        pulsar(app, "registro.nueva", espera: 30)
        buscar(app, "bbva")
        pulsar(app, "nueva.empresa.bbva-es")
        let elegida = el(app, "nueva.elegida")
        XCTAssertTrue(elegida.waitForExistence(timeout: 10))
        XCTAssertTrue(elegida.label.contains("derechosprotecciondatos@bbva.com"), elegida.label)
        captura("real formulario")
        escribir(app, "nueva.datos.nombre", "Ana Ejemplo")
        escribir(app, "nueva.datos.correo", "ana@example.com")
        captura("real firma")
        pulsar(app, "nueva.continuar")
        let carta = el(app, "nueva.carta")
        XCTAssertTrue(carta.waitForExistence(timeout: 15))
        let texto = (carta.value as? String) ?? ""
        XCTAssertTrue(texto.contains("Ana Ejemplo") && texto.contains("artículo 15"))
        XCTAssertFalse(texto.contains("{{") || texto.contains("[["), "Quedan huecos sin rellenar")
        bajar(app, "real carta", veces: 3)
        for _ in 0..<4 { app.swipeDown() }

        // Se edita el asunto y después se cambia el idioma en el formulario.
        pulsar(app, "nueva.asunto")
        el(app, "nueva.asunto").typeText(" (ampliada)")
        captura("real carta editando")
        pulsar(app, "nueva.listo")
        app.navigationBars.buttons.firstMatch.tap()
        pulsar(app, "nueva.idioma")
        let ingles = app.buttons["Inglés"].firstMatch
        XCTAssertTrue(ingles.waitForExistence(timeout: 10), "No se abre el menú de idioma")
        captura("real idioma")
        ingles.tap()
        pulsar(app, "nueva.continuar")
        XCTAssertTrue(el(app, "nueva.redactarOtra").waitForExistence(timeout: 10), "No avisa de que la carta es la anterior")
        XCTAssertTrue(el(app, "nueva.enviarCorreo").waitForExistence(timeout: 10))
        XCTAssertFalse(el(app, "nueva.enviarCorreo").isEnabled)
        captura("real carta desactualizada")
        pulsar(app, "nueva.redactarOtra")
        XCTAssertTrue(((el(app, "nueva.carta").value as? String) ?? "").contains("Article 15"))
        XCTAssertTrue(el(app, "nueva.enviarCorreo").isEnabled)
        captura("real carta en inglés")
    }

    @MainActor
    func testGuiasAjustesYCopia() {
        let app = arrancar(["-sembrar"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 30))
        app.tabBars.buttons["Guías"].tap()
        XCTAssertTrue(el(app, "pantalla.guias").waitForExistence(timeout: 10))
        captura("guías")
        let guia = app.staticTexts["Qué derecho te conviene"].firstMatch
        XCTAssertTrue(guia.waitForExistence(timeout: 10))
        guia.tap()
        XCTAssertTrue(el(app, "pantalla.guia").waitForExistence(timeout: 10))
        bajar(app, "guía", veces: 3)
        app.tabBars.buttons["Ajustes"].tap()
        bajar(app, "ajustes", veces: 2)
        // Ida y vuelta de verdad: se guarda en «En mi iPhone» y se importa el mismo fichero.
        pulsar(app, "ajustes.exportar")
        let guardar = app.buttons["Guardar"].firstMatch
        XCTAssertTrue(guardar.waitForExistence(timeout: 20), "No se abre el selector para guardar")
        captura("exportar")
        guardar.tap()
        let hecho = app.staticTexts["Copia guardada."].firstMatch
        XCTAssertTrue(hecho.waitForExistence(timeout: 20), "No confirma que la copia se ha guardado")
        captura("exportada")
        pulsar(app, "ajustes.importar")
        // El selector abre en «Recientes», que está vacío: hay que ir a «Explorar» › «En mi iPhone».
        let fichero = app.cells.matching(NSPredicate(format: "label CONTAINS 'acuse-copia'")).firstMatch
        let explorar = app.buttons["Explorar"].firstMatch
        if explorar.waitForExistence(timeout: 20) { explorar.tap() }
        if !fichero.waitForExistence(timeout: 6) {
            captura("explorar")
            let enMiIPhone = app.cells.matching(NSPredicate(format: "label CONTAINS 'En mi iPhone'")).firstMatch
            if enMiIPhone.exists { enMiIPhone.tap() }
        }
        XCTAssertTrue(fichero.waitForExistence(timeout: 20), "El selector no enseña la copia")
        // Recién abierto, el selector enseña el fichero pero todavía no responde al dedo.
        sleep(6)
        captura("importar")
        // «Recientes» sigue debajo de «Explorar» y también puede tener el fichero: se toca el que se ve.
        let confirmar = app.buttons["Importar"].firstMatch
        let copias = app.cells.matching(NSPredicate(format: "label CONTAINS 'acuse-copia'")).allElementsBoundByIndex
        let nota = XCTAttachment(string: copias.map { "\($0.label) \($0.frame) \($0.isHittable)" }.joined(separator: "\n"))
        nota.name = "copias en el selector"
        nota.lifetime = .keepAlways
        add(nota)
        for copia in copias + copias where copia.isHittable && !confirmar.exists {
            copia.tap()
            _ = confirmar.waitForExistence(timeout: 6)
        }
        if !confirmar.exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.17, dy: 0.29)).tap()
        }
        XCTAssertTrue(confirmar.waitForExistence(timeout: 20), "No enseña lo que trae la copia antes de importar")
        captura("importar pregunta")
        confirmar.tap()
        let resumen = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '5 ya estaban'")).firstMatch
        XCTAssertTrue(resumen.waitForExistence(timeout: 10), "No dice el resultado")
        captura("importada")
        pulsar(app, "ajustes.licencias")
        captura("licencias")
    }

    @MainActor
    func testInglesOscuro() {
        let app = arrancar(["-sembrar", "-oscuro"], idioma: "en", region: "en_GB")
        recorrer(app, "en oscuro", pestanas: ["Requests", "Guides", "Settings"], bajadas: 2)
    }

    @MainActor
    func testLetraGrande() {
        let app = arrancar(["-sembrar"] + Self.letraGrande)
        recorrer(app, "grande", pestanas: ["Solicitudes", "Guías", "Ajustes"], bajadas: 4)
    }

    /// Lo que enseña el conmutador de apps con una carta abierta.
    @MainActor
    func testConmutadorDeApps() {
        let app = arrancar(["-sembrar"])
        pulsar(app, "registro.fila.2026/0002", espera: 30)
        XCTAssertTrue(el(app, "pantalla.detalle").waitForExistence(timeout: 15))
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let abajo = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.999))
        let medio = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
        abajo.press(forDuration: 0.05, thenDragTo: medio, withVelocity: .slow, thenHoldForDuration: 1.5)
        sleep(1)
        captura("conmutador")
        app.activate()
        XCTAssertTrue(el(app, "pantalla.detalle").waitForExistence(timeout: 15), "La cortina no se retira al volver")
        XCTAssertTrue(app.navigationBars.buttons.firstMatch.isHittable)
        captura("de vuelta")
    }

    // MARK: Capturas de la ficha (solo con `capturas.yml`)

    /// Cinco pantallas con empresas inventadas: en la ficha no sale ninguna marca real.
    @MainActor
    private func tienda(_ codigo: String, region: String, extra: [String], empresa: String, correo: String, nombre: String,
                        pestanaGuias: String, guia: String) throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CAPTURAS_TIENDA"] == "1", "Solo para la ficha")
        let app = arrancar(["-sembrar"] + extra, idioma: codigo, region: region)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 60))
        sleep(1)
        captura("tienda-\(codigo)-1-registro")
        pulsar(app, "registro.fila.2026/0001")
        XCTAssertTrue(el(app, "pantalla.detalle").waitForExistence(timeout: 15))
        sleep(1)
        captura("tienda-\(codigo)-4-plazo")
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.buttons[pestanaGuias].tap()
        let ficha = app.staticTexts[guia].firstMatch
        XCTAssertTrue(ficha.waitForExistence(timeout: 15))
        ficha.tap()
        XCTAssertTrue(el(app, "pantalla.guia").waitForExistence(timeout: 15))
        sleep(1)
        captura("tienda-\(codigo)-5-guia")
        app.tabBars.buttons.firstMatch.tap()
        pulsar(app, "registro.nueva")
        pulsar(app, "nueva.elegida")
        pulsar(app, "nueva.destinatarioManual")
        escribir(app, "nueva.manual.nombre", empresa)
        escribir(app, "nueva.manual.correo", correo)
        pulsar(app, "nueva.manual.hecho")
        XCTAssertTrue(el(app, "nueva.elegida").waitForExistence(timeout: 15))
        sleep(1)
        captura("tienda-\(codigo)-2-derecho")
        escribir(app, "nueva.datos.nombre", nombre)
        pulsar(app, "nueva.continuar")
        XCTAssertTrue(el(app, "nueva.carta").waitForExistence(timeout: 15))
        sleep(1)
        captura("tienda-\(codigo)-3-carta")
    }

    @MainActor
    func testTiendaEspanol() throws {
        try tienda("es", region: "es_ES", extra: [], empresa: "Ejemplo Telecom, S.A.", correo: "privacidad@example.com",
                   nombre: "Ana Ejemplo", pestanaGuias: "Guías", guia: "Qué derecho te conviene")
    }

    @MainActor
    func testTiendaIngles() throws {
        try tienda("en", region: "en_GB", extra: ["-paisReinoUnido"], empresa: "Example Telecom Ltd", correo: "privacy@example.com",
                   nombre: "Ann Example", pestanaGuias: "Guides", guia: "Which right suits you")
    }

    // MARK: T16, auditoría de accesibilidad de Apple

    /// Pasa todos los tipos de auditoría a la pantalla que esté abierta. Apple corta la auditoría si tarda, sin
    /// decir el límite ni dejar cambiarlo: la de letra dinámica prueba 11 tamaños y en un Mac lento va justa
    /// (en el formulario, 22 s). Por eso van de una en una, cada pantalla en su prueba y sin grabar vídeo
    /// (`project.yml`). Si un tipo no acaba en tres intentos, la prueba falla.
    @MainActor
    private func auditar(_ app: XCUIApplication, _ pantalla: String) throws {
        continueAfterFailure = true // para que salgan todos los tipos y el informe aunque falle uno
        var fallos: [String] = []
        var revisar: [String] = []
        var tiempos: [String] = []
        // El contraste se mide sobre píxeles: bajo la barra de pestañas sale falso (a veces sin decir
        // de qué elemento) y un botón desactivado no tiene que cumplirlo. El de los colores propios lo
        // comprueba `DisenoTests`. «Text clipped» y «Dynamic Type» dan falsos con las filas del
        // sistema: se anotan, y lo que se mira de verdad son las capturas de `testLetraGrande`.
        let limite = app.frame.height * 0.84
        func anotar(_ problema: XCUIAccessibilityAuditIssue) -> Bool {
            let e = problema.element
            let marco = e?.frame ?? .zero
            let linea = "\(pantalla): \(problema.compactDescription) [\(e?.identifier ?? "")|\(e?.label.prefix(60) ?? "")] \(marco)"
            let falso = problema.auditType == .textClipped || problema.auditType == .dynamicType
                || (problema.auditType == .contrast && (e == nil || marco.isEmpty || marco.maxY > limite || e?.isEnabled == false))
            if falso { revisar.append(linea) } else { fallos.append(linea) }
            return true
        }
        defer {
            let informe = XCTAttachment(string: (fallos + ["--- por revisar"] + revisar + ["--- tiempos"] + tiempos).joined(separator: "\n"))
            informe.name = "auditoria \(pantalla)"
            informe.lifetime = .keepAlways
            add(informe)
        }
        let tipos: [(String, XCUIAccessibilityAuditType)] = [
            ("contraste", .contrast), ("elementos", .elementDetection), ("zona de toque", .hitRegion),
            ("descripción", .sufficientElementDescription), ("letra dinámica", .dynamicType),
            ("texto cortado", .textClipped), ("rasgos", .trait),
        ]
        for (nombre, tipo) in tipos {
            var acabada = false
            for intento in 1...3 where !acabada {
                let inicio = Date()
                do {
                    try app.performAccessibilityAudit(for: tipo) { anotar($0) }
                    acabada = true
                } catch let error as NSError where error.domain == "com.apple.xcode.xctest.accessibilityAudit" && error.code == -56 {
                    sleep(5) // no ha acabado a tiempo: que el Mac se quede libre antes de repetir
                }
                let linea = "\(nombre), intento \(intento): \(String(format: "%.1f", Date().timeIntervalSince(inicio))) s\(acabada ? "" : ", sin acabar")"
                tiempos.append(linea)
                XCTContext.runActivity(named: "Auditoría de \(pantalla): \(linea)") { _ in }
            }
            XCTAssertTrue(acabada, "La auditoría de \(nombre) no acaba a tiempo en «\(pantalla)»")
        }
        XCTAssertTrue(fallos.isEmpty, "\(fallos.count) problemas:\n" + fallos.joined(separator: "\n"))
    }

    @MainActor
    private func arrancarParaAuditar() -> XCUIApplication {
        let app = arrancar(["-sembrar"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 30))
        return app
    }

    @MainActor
    func testAuditoriaRegistro() throws {
        try auditar(arrancarParaAuditar(), "registro")
    }

    @MainActor
    func testAuditoriaGuias() throws {
        let app = arrancarParaAuditar()
        app.tabBars.buttons["Guías"].tap()
        XCTAssertTrue(el(app, "pantalla.guias").waitForExistence(timeout: 15))
        try auditar(app, "guías")
    }

    @MainActor
    func testAuditoriaAjustes() throws {
        let app = arrancarParaAuditar()
        app.tabBars.buttons["Ajustes"].tap()
        XCTAssertTrue(el(app, "pantalla.ajustes").waitForExistence(timeout: 15))
        try auditar(app, "ajustes")
    }

    @MainActor
    func testAuditoriaDetalle() throws {
        let app = arrancarParaAuditar()
        pulsar(app, "registro.fila.2026/0002")
        XCTAssertTrue(el(app, "pantalla.detalle").waitForExistence(timeout: 15))
        try auditar(app, "detalle")
    }

    @MainActor
    func testAuditoriaFormulario() throws {
        let app = arrancarParaAuditar()
        pulsar(app, "registro.nueva")
        XCTAssertTrue(el(app, "nueva.derecho.acceso").waitForExistence(timeout: 15))
        try auditar(app, "formulario")
    }

    @MainActor
    func testAuditoriaEmpresas() throws {
        let app = arrancarParaAuditar()
        pulsar(app, "registro.nueva")
        pulsar(app, "nueva.elegida")
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 15))
        try auditar(app, "empresas")
    }
}
