import XCTest

/// Arranque (T01 y T09): la primera vez se ve la bienvenida; después, las tres pestañas en es y en.
final class ArranqueUITests: XCTestCase {
    @MainActor
    private func arrancar(idioma: String, region: String, extra: [String] = ["-saltarBienvenida"]) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-pruebasUI", "-AppleLanguages", "(\(idioma))", "-AppleLocale", region] + extra
        app.launch()
        return app
    }

    @MainActor
    private func comprobarPestanas(_ app: XCUIApplication, titulos: [String]) {
        XCTAssertTrue(
            app.tabBars.firstMatch.waitForExistence(timeout: 30),
            "No aparece la barra de pestañas"
        )
        for titulo in titulos {
            XCTAssertTrue(
                app.tabBars.buttons[titulo].waitForExistence(timeout: 10),
                "Falta la pestaña «\(titulo)»"
            )
        }
        // Cada pestaña abre su pantalla.
        for (titulo, identificador) in zip(titulos, ["pantalla.registro", "pantalla.guias", "pantalla.ajustes"]) {
            app.tabBars.buttons[titulo].tap()
            XCTAssertTrue(
                app.descendants(matching: .any).matching(identifier: identificador).firstMatch
                    .waitForExistence(timeout: 10),
                "La pestaña «\(titulo)» no muestra \(identificador)"
            )
        }
    }

    @MainActor
    func testArrancaConTresPestanasEnEspanol() {
        let app = arrancar(idioma: "es", region: "es_ES")
        comprobarPestanas(app, titulos: ["Registro", "Guías", "Ajustes"])
    }

    @MainActor
    func testArrancaConTresPestanasEnIngles() {
        let app = arrancar(idioma: "en", region: "en_GB")
        comprobarPestanas(app, titulos: ["Requests", "Guides", "Settings"])
    }

    /// Primera ejecución: bienvenida; «Empezar» no se activa hasta elegir país; después, el
    /// registro vacío.
    @MainActor
    func testPrimeraEjecucionMuestraLaBienvenida() {
        let app = arrancar(idioma: "es", region: "es_ES", extra: [])
        let empezar = app.buttons["bienvenida.empezar"]
        XCTAssertTrue(empezar.waitForExistence(timeout: 30), "No aparece la bienvenida")
        XCTAssertFalse(empezar.isEnabled, "«Empezar» debe esperar a que se elija país")
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        app.buttons["bienvenida.pais.es"].tap()
        XCTAssertTrue(empezar.isEnabled)
        empezar.tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Tu registro está en blanco."].waitForExistence(timeout: 10))
    }
}
