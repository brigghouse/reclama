import Foundation
import XCTest
@testable import AcuseNucleo

final class PlazosTests: XCTestCase {
    let calc = CalculadoraPlazos.gregoriana(zona: Apoyo.madrid)

    private func vence(_ a: Int, _ m: Int, _ d: Int, prorrogada: Bool = false) -> String {
        Apoyo.dia(calc.vencimiento(fechaBase: Apoyo.fecha(a, m, d), prorrogada: prorrogada))
    }

    private func nominal(_ a: Int, _ m: Int, _ d: Int, prorrogada: Bool = false) -> String {
        Apoyo.dia(calc.vencimientoNominal(fechaBase: Apoyo.fecha(a, m, d), prorrogada: prorrogada))
    }

    // MARK: Tabla del plan (T03)

    func testMismoDiaDelMesSiguiente() {
        // 15/01/2026 es jueves; 15/02/2026 es domingo → lunes 16.
        XCTAssertEqual(nominal(2026, 1, 15), "2026-02-15")
        XCTAssertEqual(vence(2026, 1, 15), "2026-02-16")
        // 15/01/2027 → 15/02/2027, lunes: no se mueve.
        XCTAssertEqual(vence(2027, 1, 15), "2027-02-15")
    }

    func testFinDeEneroEnAnioNoBisiesto() {
        // 31/01/2026 → 28/02/2026 (sábado) → 02/03/2026.
        XCTAssertEqual(nominal(2026, 1, 31), "2026-02-28")
        XCTAssertEqual(vence(2026, 1, 31), "2026-03-02")
    }

    func testFinDeEneroEnAnioBisiesto() {
        // 31/01/2028 → 29/02/2028 (martes).
        XCTAssertEqual(nominal(2028, 1, 31), "2028-02-29")
        XCTAssertEqual(vence(2028, 1, 31), "2028-02-29")
    }

    func testTreintaYUnoAMesDeTreinta() {
        // 31/03/2026 → 30/04/2026 (jueves).
        XCTAssertEqual(vence(2026, 3, 31), "2026-04-30")
        XCTAssertEqual(nominal(2026, 5, 31), "2026-06-30")
        XCTAssertEqual(nominal(2026, 8, 31), "2026-09-30")
        XCTAssertEqual(nominal(2026, 10, 31), "2026-11-30")
    }

    func testVencimientoEnDomingoPasaALunes() {
        // 08/02/2026 → 08/03/2026 (domingo) → 09/03/2026.
        XCTAssertEqual(nominal(2026, 2, 8), "2026-03-08")
        XCTAssertEqual(vence(2026, 2, 8), "2026-03-09")
    }

    func testVencimientoEnSabadoPasaALunes() {
        // 07/02/2026 → 07/03/2026 (sábado) → 09/03/2026.
        XCTAssertEqual(vence(2026, 2, 7), "2026-03-09")
    }

    func testVencimientoEnViernesNoSeMueve() {
        // 06/02/2026 → 06/03/2026 (viernes).
        XCTAssertEqual(vence(2026, 2, 6), "2026-03-06")
    }

    func testProrrogaTresMeses() {
        // 15/01/2026 → 15/04/2026 (miércoles).
        XCTAssertEqual(vence(2026, 1, 15, prorrogada: true), "2026-04-15")
    }

    func testCambioDeAnio() {
        // 15/12/2026 → 15/01/2027 (viernes).
        XCTAssertEqual(vence(2026, 12, 15), "2027-01-15")
        // 31/12/2026 → 31/01/2027 (domingo) → 01/02/2027.
        XCTAssertEqual(nominal(2026, 12, 31), "2027-01-31")
        XCTAssertEqual(vence(2026, 12, 31), "2027-02-01")
    }

    // MARK: Fines de mes y bisiestos

    func testVeintinueveDeFebreroComoBase() {
        // 29/02/2028 → 29/03/2028 (miércoles); con prórroga → 29/05/2028 (lunes).
        XCTAssertEqual(vence(2028, 2, 29), "2028-03-29")
        XCTAssertEqual(vence(2028, 2, 29, prorrogada: true), "2028-05-29")
    }

    func testVeintinueveTreintaYTreintaYUnoDeEnero() {
        XCTAssertEqual(nominal(2027, 1, 29), "2027-02-28")
        XCTAssertEqual(nominal(2027, 1, 30), "2027-02-28")
        XCTAssertEqual(nominal(2027, 1, 31), "2027-02-28")
        XCTAssertEqual(nominal(2028, 1, 29), "2028-02-29")
        XCTAssertEqual(nominal(2028, 1, 30), "2028-02-29")
        XCTAssertEqual(nominal(2024, 1, 31), "2024-02-29")
    }

    func testSiglosNoBisiestos() {
        XCTAssertFalse(CalculadoraPlazos.esBisiesto(2100))
        XCTAssertTrue(CalculadoraPlazos.esBisiesto(2000))
        XCTAssertTrue(CalculadoraPlazos.esBisiesto(2028))
        XCTAssertFalse(CalculadoraPlazos.esBisiesto(2026))
        XCTAssertEqual(nominal(2100, 1, 31), "2100-02-28")
        XCTAssertEqual(nominal(2000, 1, 31), "2000-02-29")
    }

    func testProrrogaQueAcabaEnFebrero() {
        // 30/11/2025 + 3 meses → 28/02/2026 (sábado) → 02/03/2026.
        XCTAssertEqual(nominal(2025, 11, 30, prorrogada: true), "2026-02-28")
        XCTAssertEqual(vence(2025, 11, 30, prorrogada: true), "2026-03-02")
        // 30/11/2027 + 3 meses → 29/02/2028.
        XCTAssertEqual(nominal(2027, 11, 30, prorrogada: true), "2028-02-29")
        // 31/12/2027 + 3 meses → 31/03/2028 (viernes).
        XCTAssertEqual(vence(2027, 12, 31, prorrogada: true), "2028-03-31")
    }

    func testProrrogaCruzaElAnio() {
        // 15/11/2026 + 3 meses → 15/02/2027 (lunes).
        XCTAssertEqual(vence(2026, 11, 15, prorrogada: true), "2027-02-15")
        // 31/10/2026 + 3 meses → 31/01/2027 (domingo) → 01/02/2027.
        XCTAssertEqual(vence(2026, 10, 31, prorrogada: true), "2027-02-01")
    }

    func testLaProrrogaNoEsTresVecesUnMes() {
        // Encadenar meses perdería días: 31/01 → 28/02 → 28/03 → 28/04. Lo correcto es 30/04.
        XCTAssertEqual(nominal(2026, 1, 31, prorrogada: true), "2026-04-30")
    }

    func testLimiteParaAvisarDeLaProrroga() {
        let base = Apoyo.fecha(2026, 1, 15)
        XCTAssertEqual(Apoyo.dia(calc.limiteAvisoProrroga(fechaBase: base)), "2026-02-16")
    }

    func testElVencimientoEsMedianocheLocal() {
        let v = calc.vencimiento(fechaBase: Apoyo.fecha(2026, 3, 31, 18, 45), prorrogada: false)
        let c = Apoyo.calendario().dateComponents([.hour, .minute, .second], from: v)
        XCTAssertEqual(c.hour, 0)
        XCTAssertEqual(c.minute, 0)
        XCTAssertEqual(c.second, 0)
    }

    func testLaHoraDeLaBaseNoCambiaElDia() {
        for hora in [0, 1, 9, 12, 23] {
            let v = calc.vencimiento(fechaBase: Apoyo.fecha(2026, 4, 10, hora, 59), prorrogada: false)
            XCTAssertEqual(Apoyo.dia(v), "2026-05-11", "hora \(hora)") // 10/05/2026 es domingo
        }
    }

    // MARK: Días restantes y estado

    func testDiasRestantes() {
        let base = Apoyo.fecha(2026, 3, 31) // vence el 30/04/2026
        func plazo(_ m: Int, _ d: Int, _ h: Int = 12) -> Plazo {
            calc.plazo(fechaBase: base, prorrogada: false, hoy: Apoyo.fecha(2026, m, d, h))
        }
        XCTAssertEqual(plazo(3, 31).diasRestantes, 30)
        XCTAssertEqual(plazo(4, 29).diasRestantes, 1)
        XCTAssertEqual(plazo(4, 29).estado, .enPlazo)
        XCTAssertEqual(plazo(4, 30, 0).diasRestantes, 0)
        XCTAssertEqual(plazo(4, 30, 23).diasRestantes, 0)
        XCTAssertEqual(plazo(4, 30).estado, .venceHoy)
        XCTAssertEqual(plazo(5, 1, 0).diasRestantes, -1)
        XCTAssertEqual(plazo(5, 1).estado, .vencida)
        XCTAssertEqual(plazo(5, 30).diasRestantes, -30)
        XCTAssertFalse(plazo(4, 1).movidoPorFinDeSemana)
    }

    func testDiasRestantesCruzandoElCambioDeHora() {
        // El 29/03/2026 Madrid adelanta una hora; el 25/10/2026 la atrasa.
        let v1 = calc.vencimiento(fechaBase: Apoyo.fecha(2026, 3, 2), prorrogada: false) // 02/04
        XCTAssertEqual(calc.diasRestantes(hasta: v1, hoy: Apoyo.fecha(2026, 3, 28, 23, 30)), 5)
        XCTAssertEqual(calc.diasRestantes(hasta: v1, hoy: Apoyo.fecha(2026, 3, 29, 3, 30)), 4)
        XCTAssertEqual(calc.diasRestantes(hasta: v1, hoy: Apoyo.fecha(2026, 3, 2, 0, 0)), 31)
        let v2 = calc.vencimiento(fechaBase: Apoyo.fecha(2026, 10, 1), prorrogada: false) // 01/11 domingo → 02/11
        XCTAssertEqual(Apoyo.dia(v2), "2026-11-02")
        XCTAssertEqual(calc.diasRestantes(hasta: v2, hoy: Apoyo.fecha(2026, 10, 24, 23, 59)), 9)
        XCTAssertEqual(calc.diasRestantes(hasta: v2, hoy: Apoyo.fecha(2026, 10, 26, 0, 0)), 7)
    }

    func testPlazoMarcaElAjusteDeFinDeSemana() {
        let p = calc.plazo(fechaBase: Apoyo.fecha(2026, 1, 31), prorrogada: false, hoy: Apoyo.fecha(2026, 2, 1))
        XCTAssertTrue(p.movidoPorFinDeSemana)
        XCTAssertEqual(Apoyo.dia(p.vencimientoNominal), "2026-02-28")
        XCTAssertEqual(Apoyo.dia(p.vencimiento), "2026-03-02")
        XCTAssertEqual(p.diasRestantes, 29)
    }

    // MARK: Zonas horarias

    func testCambioDeHoraDeMarzoEnMadridYLondres() {
        for zona in [Apoyo.madrid, Apoyo.londres] {
            let c = CalculadoraPlazos.gregoriana(zona: zona)
            // Base el día del cambio (domingo 29/03/2026), a una hora que no existe en Madrid (02:30).
            let base = Apoyo.fecha(2026, 3, 29, 2, 30, zona: zona)
            XCTAssertEqual(Apoyo.dia(c.vencimiento(fechaBase: base, prorrogada: false), zona: zona), "2026-04-29")
            // Base un mes antes: el vencimiento cae justo en el día del cambio (domingo) → lunes 30.
            let antes = Apoyo.fecha(2026, 2, 28, 12, 0, zona: zona)
            XCTAssertEqual(Apoyo.dia(c.vencimientoNominal(fechaBase: antes, prorrogada: false), zona: zona), "2026-03-28")
            XCTAssertEqual(Apoyo.dia(c.vencimiento(fechaBase: antes, prorrogada: false), zona: zona), "2026-03-30")
            let dia29 = Apoyo.fecha(2026, 2, 27, 12, 0, zona: zona)
            XCTAssertEqual(Apoyo.dia(c.vencimiento(fechaBase: dia29, prorrogada: false), zona: zona), "2026-03-27")
        }
    }

    func testElMismoInstanteEsOtroDiaEnOtraZona() {
        // 15/01/2026 23:30 en Londres son las 00:30 del 16 en Madrid.
        let instante = Apoyo.fecha(2026, 1, 15, 23, 30, zona: Apoyo.londres)
        let enLondres = CalculadoraPlazos.gregoriana(zona: Apoyo.londres)
        let enMadrid = CalculadoraPlazos.gregoriana(zona: Apoyo.madrid)
        XCTAssertEqual(Apoyo.dia(enLondres.vencimientoNominal(fechaBase: instante, prorrogada: false), zona: Apoyo.londres), "2026-02-15")
        XCTAssertEqual(Apoyo.dia(enMadrid.vencimientoNominal(fechaBase: instante, prorrogada: false), zona: Apoyo.madrid), "2026-02-16")
    }

    func testResultadoIgualConCalendarioNoGregoriano() {
        var budista = Calendar(identifier: .buddhist)
        budista.timeZone = Apoyo.madrid
        let c = CalculadoraPlazos(calendario: budista)
        XCTAssertEqual(Apoyo.dia(c.vencimiento(fechaBase: Apoyo.fecha(2026, 1, 31), prorrogada: false)), "2026-03-02")
    }

    func testZonasExtremas() {
        for id in ["Pacific/Kiritimati", "Pacific/Pago_Pago", "Asia/Kathmandu", "America/St_Johns"] {
            let zona = TimeZone(identifier: id)!
            let c = CalculadoraPlazos.gregoriana(zona: zona)
            let base = Apoyo.fecha(2026, 1, 31, 12, 0, zona: zona)
            XCTAssertEqual(Apoyo.dia(c.vencimiento(fechaBase: base, prorrogada: false), zona: zona), "2026-03-02", id)
        }
    }

    // MARK: Propiedades sobre todos los días de varios años

    func testPropiedadesDeCadaDiaDeSeisAnios() {
        let cal = Apoyo.calendario()
        var dia = Apoyo.fecha(2024, 1, 1)
        let fin = Apoyo.fecha(2030, 1, 1)
        var comprobados = 0
        while dia < fin {
            for prorrogada in [false, true] {
                let nominal = calc.vencimientoNominal(fechaBase: dia, prorrogada: prorrogada)
                let final = calc.vencimiento(fechaBase: dia, prorrogada: prorrogada)
                let b = cal.dateComponents([.year, .month, .day], from: dia)
                let n = cal.dateComponents([.year, .month, .day, .hour, .minute], from: nominal)
                let meses = prorrogada ? 3 : 1

                // Mes y año de destino.
                let indice = (b.month! - 1) + meses
                XCTAssertEqual(n.month, indice % 12 + 1)
                XCTAssertEqual(n.year, b.year! + indice / 12)
                // Mismo día, o el último del mes si no existe.
                let ultimo = CalculadoraPlazos.diasDelMes(n.month!, anio: n.year!)
                XCTAssertEqual(n.day, min(b.day!, ultimo))
                XCTAssertEqual(n.hour, 0)
                XCTAssertEqual(n.minute, 0)
                // El número de días del mes coincide con el del calendario del sistema.
                XCTAssertEqual(cal.range(of: .day, in: .month, for: nominal)!.count, ultimo)

                // Nunca vence en fin de semana y nunca antes del día nominal; como mucho dos días después.
                let diaSemana = cal.component(.weekday, from: final) // 1 = domingo, 7 = sábado
                XCTAssertFalse(diaSemana == 1 || diaSemana == 7, "\(Apoyo.dia(dia)) vence en fin de semana")
                let movido = calc.diasRestantes(hasta: final, hoy: nominal)
                let semanaNominal = cal.component(.weekday, from: nominal)
                XCTAssertEqual(movido, semanaNominal == 7 ? 2 : (semanaNominal == 1 ? 1 : 0))

                // Entre la base y el vencimiento hay un número de días razonable.
                let dias = calc.diasRestantes(hasta: final, hoy: dia)
                if prorrogada {
                    XCTAssertTrue((89...94).contains(dias), "\(Apoyo.dia(dia)): \(dias)")
                } else {
                    XCTAssertTrue((28...33).contains(dias), "\(Apoyo.dia(dia)): \(dias)")
                }
                // Coincide con la diferencia de días del calendario del sistema.
                XCTAssertEqual(cal.dateComponents([.day], from: cal.startOfDay(for: dia), to: final).day, dias)
            }
            comprobados += 1
            dia = cal.date(byAdding: .day, value: 1, to: dia)!
        }
        XCTAssertEqual(comprobados, 2192) // 6 años, dos de ellos bisiestos
    }

    func testDiaJulianoIdaYVuelta() {
        XCTAssertEqual(CalculadoraPlazos.diaJuliano(anio: 2000, mes: 1, dia: 1), 2_451_545)
        for (a, m, d) in [(1999, 12, 31), (2024, 2, 29), (2026, 12, 25), (2100, 3, 1)] {
            let n = CalculadoraPlazos.diaJuliano(anio: a, mes: m, dia: d)
            let (a2, m2, d2) = CalculadoraPlazos.desdeDiaJuliano(n)
            XCTAssertEqual([a, m, d], [a2, m2, d2])
        }
        // 25/12/2026 es viernes (4 con lunes = 0).
        XCTAssertEqual(calc.diaDeLaSemana(Apoyo.fecha(2026, 12, 25)), 4)
    }

    // MARK: Plazo de una solicitud

    func testSinPlazoSegunElEstado() {
        let hoy = Apoyo.fecha(2026, 2, 1)
        let envio = Apoyo.fecha(2026, 1, 15)
        XCTAssertEqual(calc.estadoDePlazo(de: Apoyo.solicitud(estado: .borrador), hoy: hoy), .sinPlazo)
        XCTAssertEqual(calc.estadoDePlazo(de: Apoyo.solicitud(estado: .esperandoUsuario, enviada: envio), hoy: hoy), .sinPlazo)
        XCTAssertEqual(calc.estadoDePlazo(de: Apoyo.solicitud(estado: .respondida, enviada: envio), hoy: hoy), .sinPlazo)
        XCTAssertEqual(calc.estadoDePlazo(de: Apoyo.solicitud(estado: .cerrada, enviada: envio), hoy: hoy), .sinPlazo)
        XCTAssertNil(calc.plazo(de: Apoyo.solicitud(estado: .borrador), hoy: hoy))
        XCTAssertEqual(calc.estadoDePlazo(de: Apoyo.solicitud(estado: .enviada, enviada: envio), hoy: hoy), .enPlazo)
        XCTAssertEqual(calc.estadoDePlazo(de: Apoyo.solicitud(estado: .enviada, enviada: envio), hoy: Apoyo.fecha(2026, 2, 16)), .venceHoy)
        XCTAssertEqual(calc.estadoDePlazo(de: Apoyo.solicitud(estado: .enviada, enviada: envio), hoy: Apoyo.fecha(2026, 2, 17)), .vencida)
        let prorrogada = Apoyo.solicitud(estado: .enviada, enviada: envio, prorrogada: true)
        XCTAssertEqual(calc.plazo(de: prorrogada, hoy: Apoyo.fecha(2026, 2, 17))?.estado, .enPlazo)
        XCTAssertEqual(Apoyo.dia(calc.plazo(de: prorrogada, hoy: hoy)!.vencimiento), "2026-04-15")
    }

    func testLaFechaBaseMandaSobreLaDeEnvio() {
        let s = Apoyo.solicitud(estado: .enviada, enviada: Apoyo.fecha(2026, 1, 15), base: Apoyo.fecha(2026, 2, 3))
        XCTAssertEqual(Apoyo.dia(calc.plazo(de: s, hoy: Apoyo.fecha(2026, 2, 4))!.vencimiento), "2026-03-03")
    }
}
