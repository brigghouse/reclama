import CoreText
import UIKit
import XCTest
@testable import Acuse

/// Prueba obligatoria de DISENO.md 4.4: las cuatro fuentes empaquetadas se cargan por su nombre
/// PostScript y el peso de Newsreader se puede pedir por el eje `wght`.
final class FuentesTests: XCTestCase {
    private func instaladas() -> String {
        UIFont.familyNames
            .filter { $0.contains("Plex") || $0.contains("Newsreader") }
            .map { "\($0): \(UIFont.fontNames(forFamilyName: $0))" }
            .joined(separator: "; ")
    }

    func testLasCuatroFuentesEstanRegistradas() {
        for nombre in [Tipo.mono, Tipo.monoMedium, Tipo.serif, Tipo.serifCursiva] {
            XCTAssertNotNil(UIFont(name: nombre, size: 12), "Falta «\(nombre)». Instaladas: \(instaladas())")
        }
    }

    func testElPesoSePidePorElEjeDeVariacion() throws {
        let fuente = Tipo.uiNewsreader(17, peso: 650)
        XCTAssertTrue(fuente.familyName.hasPrefix("Newsreader"), "Familia: \(fuente.familyName). \(instaladas())")
        // Variación realmente aplicada a la fuente (ejes distintos del valor por defecto).
        let ejes = try XCTUnwrap(CTFontCopyVariation(fuente as CTFont) as? [NSNumber: NSNumber],
                                 "La fuente no lleva variación aplicada")
        XCTAssertEqual(ejes[NSNumber(value: Tipo.ejePeso)]?.doubleValue, 650)
    }

    func testLaCursivaEsOtraFuente() {
        let cursiva = Tipo.uiNewsreader(15, peso: 400, cursiva: true)
        XCTAssertTrue(cursiva.fontName.contains("Italic"), cursiva.fontName)
    }

    func testLasLicenciasVanEnLaApp() {
        for fichero in ["OFL-Newsreader", "OFL-IBMPlexMono"] {
            let texto = PantallaLicencias.texto(fichero)
            XCTAssertNotNil(texto, "Falta LICENCIAS/\(fichero).txt en el paquete")
            XCTAssertTrue(texto?.contains("SIL OPEN FONT LICENSE Version 1.1") ?? false)
        }
    }

    func testLosColoresDelCatalogoExisten() {
        for nombre in ["Papel", "Hoja", "Hundido", "Seleccion", "Tinta", "Tinta2", "Tinta3", "Regla",
                       "ReglaFuerte", "Bermellon", "AzulCalco"] {
            XCTAssertNotNil(UIColor(named: nombre), "Falta el colorset \(nombre)")
        }
    }
}
