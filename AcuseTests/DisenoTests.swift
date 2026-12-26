import UIKit
import XCTest
@testable import Acuse

/// Colores del catálogo con su contraste, licencias, guías y textos que dependen del idioma.
final class DisenoTests: XCTestCase {
    /// Contraste WCAG entre dos colores en claro u oscuro.
    @MainActor
    private func contraste(_ a: UIColor, _ b: UIColor, _ estilo: UIUserInterfaceStyle) -> Double {
        let rasgos = UITraitCollection(userInterfaceStyle: estilo)
        func luz(_ color: UIColor) -> Double {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            color.resolvedColor(with: rasgos).getRed(&r, green: &g, blue: &b, alpha: &a)
            func l(_ v: CGFloat) -> Double {
                let v = Double(v)
                return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * l(r) + 0.7152 * l(g) + 0.0722 * l(b)
        }
        let x = luz(a), y = luz(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    @MainActor
    func testLosColoresPropiosCumplenAA() throws {
        for estilo in [UIUserInterfaceStyle.light, .dark] {
            for nombre in ["AccentColor", "Alerta", "Destructivo", "Secundario"] {
                let color = try XCTUnwrap(UIColor(named: nombre), nombre)
                for fondo in [UIColor.systemGroupedBackground, .secondarySystemGroupedBackground] {
                    XCTAssertGreaterThanOrEqual(contraste(color, fondo, estilo), 4.5, "\(nombre) \(estilo.rawValue)")
                }
            }
            let relleno = try XCTUnwrap(UIColor(named: "AcentoRelleno"))
            XCTAssertGreaterThanOrEqual(contraste(.white, relleno, estilo), 4.5)
        }
    }

    @MainActor
    func testLasLicenciasVanEnLaApp() {
        for licencia in PantallaLicencias.licencias {
            XCTAssertNotNil(PantallaLicencias.texto(licencia.fichero), licencia.fichero)
        }
        XCTAssertEqual(PantallaLicencias.texto("MIT-Phosphor")?.contains("Phosphor Icons"), true)
    }

    func testElPaisSaleDeLaRegion() {
        XCTAssertEqual(Pais.sugerido(region: "ES"), .es)
        XCTAssertEqual(Pais.sugerido(region: "GB"), .gb)
        XCTAssertEqual(Pais.sugerido(region: "FR"), .ue)
        XCTAssertNil(Pais.sugerido(region: "US"))
        XCTAssertNil(Pais.sugerido(region: nil))
    }

    func testBloquesDeGuia() {
        let bloques = BloqueGuia.analizar("Uno\ndos\n\n## Título\n- a\n- b\n> cita\n\nfin")
        XCTAssertEqual(bloques, [
            .parrafo("Uno dos"), .titulo("Título"), .elemento("a"), .elemento("b"), .cita("cita"), .parrafo("fin"),
        ])
    }

    func testGuiasDelPaquete() {
        for idioma in ["es", "en"] {
            let todas = Guias.todas(idioma: idioma)
            XCTAssertEqual(todas.map(\.id), ["G1", "G2", "G3", "G4", "G5", "G6"])
            for guia in todas {
                XCTAssertFalse(guia.fuentes.isEmpty, "\(guia.id) no tiene fuentes")
                XCTAssertGreaterThan(guia.cuerpo.count, 200)
                XCTAssertFalse(guia.titulo.isEmpty)
            }
            // Verificadas contra la ley (LEGAL.md).
            XCTAssertTrue(todas.allSatisfy(\.verificada))
            // El artículo 77 del UK GDPR está derogado desde el 19/06/2026.
            XCTAssertEqual(todas.first { $0.id == "G3" }?.cuerpo.contains("77"), false)
        }
        XCTAssertEqual(Guias.reclamar(regimen: .ukGDPR).id, "G3")
        XCTAssertEqual(Guias.reclamar(regimen: .rgpdUE).id, "G2")
    }
}
