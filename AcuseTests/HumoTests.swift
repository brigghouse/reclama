import XCTest
@testable import Acuse

/// Prueba de humo del esqueleto (T01): el paquete de la app lleva el catálogo de cadenas en es y en.
final class HumoTests: XCTestCase {
    private func cadena(_ clave: String, idioma: String) throws -> String {
        let ruta = try XCTUnwrap(
            Bundle.main.path(forResource: idioma, ofType: "lproj"),
            "El paquete de la app no lleva \(idioma).lproj"
        )
        let paquete = try XCTUnwrap(Bundle(path: ruta))
        return paquete.localizedString(forKey: clave, value: "∅", table: "Localizable")
    }

    func testElPaqueteDeLaAppEsAcuse() {
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.brighouse.acuse")
    }

    func testLocalizableCargaEnEspanol() throws {
        XCTAssertEqual(try cadena("pestana.registro", idioma: "es"), "Solicitudes")
        XCTAssertEqual(try cadena("pestana.guias", idioma: "es"), "Guías")
        XCTAssertEqual(try cadena("pestana.ajustes", idioma: "es"), "Ajustes")
    }

    func testLocalizableCargaEnIngles() throws {
        XCTAssertEqual(try cadena("pestana.registro", idioma: "en"), "Requests")
        XCTAssertEqual(try cadena("pestana.guias", idioma: "en"), "Guides")
        XCTAssertEqual(try cadena("pestana.ajustes", idioma: "en"), "Settings")
    }

    func testHayTresPestanas() {
        XCTAssertEqual(Pestana.allCases.map(\.rawValue), ["registro", "guias", "ajustes"])
    }
}
