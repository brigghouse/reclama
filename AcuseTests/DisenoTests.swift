import XCTest
@testable import Acuse

/// Generador determinista del sello (DISENO.md 7.3 y 14) y textos que dependen del idioma.
final class DisenoTests: XCTestCase {
    func testMismaSemillaMismaSecuencia() {
        var a = Azar(texto: "2026/0001")
        var b = Azar(texto: "2026/0001")
        for _ in 0..<50 {
            let x = a.siguiente()
            XCTAssertEqual(x, b.siguiente())
            XCTAssertTrue(x >= 0 && x < 1)
        }
    }

    func testSolicitudesDistintasDanSellosDistintos() {
        let uno = ParametrosSello(numero: "2026/0001")
        let dos = ParametrosSello(numero: "2026/0002")
        XCTAssertNotEqual(uno.giro, dos.giro)
        XCTAssertEqual(uno, ParametrosSello(numero: "2026/0001"))
    }

    func testElGiroNuncaEsCasiPlano() {
        for n in 1...300 {
            let giro = ParametrosSello(numero: "2026/\(n)").giro
            XCTAssertTrue(abs(giro) >= 1.5 && giro >= -7 && giro <= 5, "giro \(giro)")
        }
    }

    func testEscalaTipograficaRespetaElMinimo() {
        for estilo in EstiloTipo.allCases {
            XCTAssertGreaterThanOrEqual(estilo.tamano, 12, "\(estilo)")
            if estilo.mayusculas { XCTAssertTrue(estilo.mono) }
            if estilo.mono { XCTAssertFalse(estilo.cursiva) }
        }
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
