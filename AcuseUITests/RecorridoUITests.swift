import XCTest

/// Recorrido principal: crear solicitud → ver expediente con plazo → registrar respuesta.
/// El reloj está fijado en el 15/01/2026 y el correo es simulado (el simulador no tiene Mail).
final class RecorridoUITests: XCTestCase {
    @MainActor
    private func arrancar(_ extra: [String], fecha: String = "2026-01-15") -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += [
            "-pruebasUI", "-saltarBienvenida", "-fechaFija", fecha,
            "-AppleLanguages", "(es)", "-AppleLocale", "es_ES",
        ] + extra
        app.launch()
        return app
    }

    @MainActor
    private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor
    private func pulsar(_ app: XCUIApplication, _ id: String, espera: TimeInterval = 15) {
        let e = el(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: espera), "No aparece «\(id)»")
        let captura = XCTAttachment(screenshot: app.screenshot())
        captura.name = "antes de \(id)"
        captura.lifetime = .keepAlways
        add(captura)
        e.tap()
    }

    @MainActor
    private func escribir(_ app: XCUIApplication, _ id: String, _ texto: String) {
        let e = el(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: 15), "No aparece el campo «\(id)»")
        e.tap()
        // Intro cierra el teclado y el siguiente campo queda a la vista.
        e.typeText(texto + "\n")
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
    func testCrearSolicitudVerExpedienteYRegistrarRespuesta() {
        let app = arrancar(["-correoSimulado"])

        // Registro vacío → nueva solicitud.
        pulsar(app, "registro.nueva", espera: 30)

        // El acceso ya viene elegido. Alta manual del destinatario.
        pulsar(app, "nueva.elegida")
        pulsar(app, "nueva.destinatarioManual")
        escribir(app, "nueva.manual.nombre", "Empresa de Prueba")
        escribir(app, "nueva.manual.correo", "privacidad@example.com")
        pulsar(app, "nueva.manual.hecho")

        escribir(app, "nueva.datos.nombre", "Ana Ejemplo")
        pulsar(app, "nueva.continuar")

        // La carta lleva el nombre y el destinatario; se envía y se anota.
        let carta = el(app, "nueva.carta")
        XCTAssertTrue(carta.waitForExistence(timeout: 15), "No aparece la carta")
        let texto = (carta.value as? String) ?? ""
        XCTAssertTrue(texto.contains("Ana Ejemplo"), "La carta no lleva el nombre: \(texto.prefix(200))")
        XCTAssertTrue(texto.contains("Empresa de Prueba"), "La carta no lleva el destinatario")
        XCTAssertTrue(texto.contains("artículo 15"), "La carta no cita el artículo 15")
        pulsar(app, "nueva.enviarCorreo")
        pulsar(app, "nueva.marcarEnviada")

        // De vuelta en el registro: la fila con su número.
        pulsar(app, "registro.fila.2026/0001", espera: 20)

        // 15/01/2026 + 1 mes cae en domingo → lunes 16/02: quedan 32 días.
        let plazo = el(app, "detalle.plazo")
        XCTAssertTrue(plazo.waitForExistence(timeout: 15), "No aparece el plazo en el expediente")
        XCTAssertTrue(plazo.label.contains("32"), "Plazo inesperado: \(plazo.label)")
        XCTAssertTrue(plazo.label.contains("16 de febrero"), "Vencimiento inesperado: \(plazo.label)")
        let estado = el(app, "detalle.estado")
        XCTAssertTrue(estado.label.contains("En plazo"), estado.label)

        // Registrar la respuesta.
        pulsar(app, "detalle.respondido")
        pulsar(app, "respuesta.satisfactoria")
        pulsar(app, "respuesta.anotar")
        let contestada = NSPredicate(format: "label CONTAINS %@", "Contestada")
        expectation(for: contestada, evaluatedWith: estado)
        waitForExpectations(timeout: 15)
        XCTAssertTrue(el(app, "detalle.cerrar").exists, "Tras la respuesta debe ofrecerse cerrar la solicitud")
    }

    /// Con datos sembrados: una solicitud vencida ofrece reiterar y la guía de reclamación.
    @MainActor
    func testSolicitudVencidaOfreceReiterarYReclamar() {
        let app = arrancar(["-sembrar"], fecha: "2026-03-15")
        pulsar(app, "registro.fila.2026/0002", espera: 30)
        XCTAssertTrue(el(app, "detalle.reiterar").waitForExistence(timeout: 15))
        XCTAssertTrue(el(app, "detalle.estado").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "detalle.estado").label.contains("Fuera de plazo"))
        pulsar(app, "detalle.comoReclamar")
        XCTAssertTrue(el(app, "pantalla.guia").waitForExistence(timeout: 15), "No se abre la guía de reclamación")
        XCTAssertTrue(app.staticTexts["No contestan: reclamar ante la AEPD"].exists)
    }

    /// Directorio real: se busca una empresa, se elige y la carta sale a su nombre.
    @MainActor
    func testBuscarUnaEmpresaRealYRedactarLaCarta() {
        let app = arrancar(["-correoSimulado"])
        pulsar(app, "registro.nueva", espera: 30)
        buscar(app, "spotify")
        pulsar(app, "nueva.empresa.spotify", espera: 20)
        escribir(app, "nueva.datos.nombre", "Ana Ejemplo")
        pulsar(app, "nueva.continuar")
        let carta = el(app, "nueva.carta")
        XCTAssertTrue(carta.waitForExistence(timeout: 15), "No aparece la carta")
        let texto = (carta.value as? String) ?? ""
        XCTAssertTrue(texto.contains("Spotify AB"), "La carta no va dirigida a la empresa elegida")
        XCTAssertTrue(texto.contains("artículo 12.3"), "La carta no sale de las plantillas del núcleo")
    }

    /// Sin argumentos de prueba, como la abre quien la instala: el directorio también está.
    @MainActor
    func testLaAppInstaladaTraeElDirectorio() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        if el(app, "bienvenida.empezar").waitForExistence(timeout: 20) { pulsar(app, "bienvenida.empezar") }
        pulsar(app, "registro.nueva", espera: 30)
        buscar(app, "bbva")
        XCTAssertTrue(el(app, "nueva.empresa.bbva-es").waitForExistence(timeout: 20), "El directorio no trae BBVA")
    }
}
