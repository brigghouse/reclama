import XCTest

/// Prueba de interfaz del esqueleto (T01): la app arranca y enseña las tres pestañas en es y en.
final class ArranqueUITests: XCTestCase {
    @MainActor
    private func arrancar(idioma: String, region: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-pruebasUI", "-AppleLanguages", "(\(idioma))", "-AppleLocale", region]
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
                app.descendants(matching: .any)[identificador].waitForExistence(timeout: 10),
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
}
