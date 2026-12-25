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
            XCTAssertEqual(todas.map(\.id), ["G1", "G2", "G3", "G4"])
            for guia in todas where guia.verificada {
                XCTAssertFalse(guia.fuentes.isEmpty, "\(guia.id) no tiene fuentes")
                XCTAssertGreaterThan(guia.cuerpo.count, 200)
                XCTAssertFalse(guia.titulo.isEmpty)
            }
            // G3 (ICO) sigue sin verificar: no se enseña su procedimiento.
            XCTAssertEqual(todas.first { $0.id == "G3" }?.verificada, false)
        }
        XCTAssertFalse(Guias.visibles().contains { $0.id == "G3" })
        XCTAssertFalse(Guias.reclamar(regimen: .ukGDPR).verificada)
        XCTAssertFalse(Guias.reclamar(regimen: .ukGDPR).fuentes.isEmpty)
        XCTAssertEqual(Guias.reclamar(regimen: .rgpdUE).id, "G2")
    }
}
