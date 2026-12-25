import PDFKit
import XCTest
@testable import Acuse

final class ServiciosTests: XCTestCase {
    private var calendario: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Madrid") ?? .current
        return c
    }

    private func fecha(_ ano: Int, _ mes: Int, _ dia: Int, hora: Int = 10) -> Date {
        calendario.date(from: DateComponents(year: ano, month: mes, day: dia, hour: hora)) ?? Date()
    }

    // MARK: mailto

    func testMailtoCodificaTildesSaltosYAmpersand() throws {
        let url = try XCTUnwrap(Correo.mailto(
            para: "privacidad@example.com", asunto: "Supresión & acceso", cuerpo: "Línea uno\nLínea dos"
        ))
        let texto = url.absoluteString
        XCTAssertTrue(texto.hasPrefix("mailto:privacidad@example.com?subject="))
        XCTAssertTrue(texto.contains("Supresi%C3%B3n%20%26%20acceso"), texto)
        XCTAssertTrue(texto.contains("body=L%C3%ADnea%20uno%0D%0AL%C3%ADnea%20dos"), texto)
        XCTAssertEqual(texto.filter { $0 == "&" }.count, 1)
    }

    func testMailtoRespetaElLimite() {
        XCTAssertNil(Correo.mailto(para: "a@example.com", asunto: "x", cuerpo: String(repeating: "a", count: 8000)))
        XCTAssertNotNil(Correo.mailto(para: "a@example.com", asunto: "x", cuerpo: String(repeating: "a", count: 7000)))
    }

    func testFormaDeCorreo() {
        XCTAssertTrue(Correo.pareceCorreo("dpo@example.com"))
        for malo in ["", "dpo", "dpo@", "@example.com", "dpo@example", "d po@example.com", "a@b@c.com", "a@example."] {
            XCTAssertFalse(Correo.pareceCorreo(malo), malo)
        }
    }

    // MARK: PDF

    @MainActor
    func testElPDFLlevaLaCartaYPagina() throws {
        let cuerpo = (1...140).map { "Párrafo \($0) de la carta para Empresa de Prueba." }.joined(separator: "\n\n")
        let datos = PDFCarta.datos(asunto: "Ejercicio del derecho de acceso", cuerpo: cuerpo, pieFirma: "Ana Ejemplo")
        let documento = try XCTUnwrap(PDFDocument(data: datos))
        XCTAssertGreaterThanOrEqual(documento.pageCount, 3)
        let texto = documento.string ?? ""
        XCTAssertTrue(texto.contains("Empresa de Prueba"))
        XCTAssertTrue(texto.contains("Ana Ejemplo"))
        XCTAssertTrue(texto.contains("140"))
        let caja = try XCTUnwrap(documento.page(at: 0)).bounds(for: .mediaBox)
        XCTAssertEqual(caja.width, 595.2, accuracy: 0.5)
        XCTAssertEqual(caja.height, 841.8, accuracy: 0.5)
    }

    // MARK: Avisos (PLAN.md 6.4)

    private func enviada(_ nombre: String, vence: Date, recordatorio: Bool = true) -> (solicitud: FichaSolicitud, plazo: InfoPlazo) {
        var s = FichaSolicitud(numeroRegistro: "2026/0001", derecho: .acceso, regimen: .rgpdUE, fechaCreacion: fecha(2026, 1, 1))
        s.estado = .enviada
        s.destinatarioNombre = nombre
        s.recordatorioActivo = recordatorio
        return (s, InfoPlazo(estado: .enPlazo, vencimiento: vence, dias: 10))
    }

    func testDosAvisosALasNueve() {
        let plan = PlanificadorAvisos.planificar(
            [enviada("Empresa", vence: fecha(2026, 2, 16, hora: 0))],
            ahora: fecha(2026, 1, 15), conNombre: false, calendario: calendario
        )
        XCTAssertEqual(plan.map(\.fecha), [fecha(2026, 2, 9, hora: 9), fecha(2026, 2, 17, hora: 9)])
        XCTAssertTrue(plan[0].id.hasSuffix(".previo") && plan[1].id.hasSuffix(".vencida"))
        XCTAssertTrue(plan.allSatisfy { $0.id.hasPrefix("acuse.") })
        // Por defecto el aviso no nombra a la empresa.
        XCTAssertFalse(plan.contains { $0.cuerpo.contains("Empresa") })
    }

    func testOmiteLosPasadosYLosQueNoTienenRecordatorio() {
        let plan = PlanificadorAvisos.planificar(
            [enviada("A", vence: fecha(2026, 2, 16, hora: 0)),
             enviada("B", vence: fecha(2026, 3, 16, hora: 0), recordatorio: false)],
            ahora: fecha(2026, 2, 12), conNombre: true, calendario: calendario
        )
        XCTAssertEqual(plan.count, 1)
        XCTAssertEqual(plan.first?.fecha, fecha(2026, 2, 17, hora: 9))
        XCTAssertTrue(plan.first?.cuerpo.contains("A") ?? false)
    }

    func testTopeDeSesentaLosMasProximosPrimero() {
        let muchas = (0..<40).map { i in
            var par = enviada("E\(i)", vence: fecha(2026, 6, 1 + (i % 28), hora: 0))
            par.solicitud.id = UUID()
            return par
        }
        let plan = PlanificadorAvisos.planificar(muchas, ahora: fecha(2026, 1, 15), conNombre: false, calendario: calendario)
        XCTAssertEqual(plan.count, 60)
        XCTAssertEqual(plan.map(\.fecha), plan.map(\.fecha).sorted())
    }
}
