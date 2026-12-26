import Foundation
import XCTest
@testable import AcuseNucleo

final class RegistroTests: XCTestCase {
    let cal = Apoyo.calendario()
    let calc = CalculadoraPlazos.gregoriana(zona: Apoyo.madrid)
    let envio = Apoyo.fecha(2026, 1, 15)

    // MARK: Numerador (6.3)

    func testNumerador() {
        var n = NumeradorRegistro()
        XCTAssertEqual(n.siguiente(anio: 2026), "2026/0001")
        XCTAssertEqual(n.siguiente(anio: 2026), "2026/0002")
        XCTAssertEqual(n.siguiente(anio: 2027), "2027/0001")
        XCTAssertEqual(n.siguiente(anio: 2026), "2026/0003")
        XCTAssertEqual(NumeradorRegistro.formato(anio: 2026, numero: 12345), "2026/12345")
        // El año es el de la zona del calendario: 31/12 a las 23:30 de Londres ya es 2027 en Madrid.
        let instante = Apoyo.fecha(2026, 12, 31, 23, 30, zona: Apoyo.londres)
        var m = NumeradorRegistro()
        XCTAssertEqual(m.siguiente(fecha: instante, calendario: Apoyo.calendario(Apoyo.madrid)), "2027/0001")
        XCTAssertEqual(m.siguiente(fecha: instante, calendario: Apoyo.calendario(Apoyo.londres)), "2026/0001")
    }

    func testNumeradorPartesYRegistrar() {
        XCTAssertEqual(NumeradorRegistro.partes(de: "2026/0042")?.numero, 42)
        XCTAssertEqual(NumeradorRegistro.partes(de: "2026/0042")?.anio, 2026)
        for malo in ["", "2026", "2026/", "/0001", "26/0001", "2026/1", "2026/00a1", "2026/0000", "2026/0001/2", "２０２６/0001", "2026/-001"] {
            XCTAssertNil(NumeradorRegistro.partes(de: malo), malo)
        }
        var n = NumeradorRegistro()
        n.registrar("2026/0009")
        n.registrar("2026/0004")
        n.registrar("basura")
        XCTAssertEqual(n.siguiente(anio: 2026), "2026/0010")
    }

    // MARK: Máquina de estados (6.2)

    private func enviada() throws -> Solicitud {
        try MaquinaEstados.aplicar(.marcarEnviada(fecha: envio), a: Apoyo.solicitud())
    }

    func testMarcarEnviada() throws {
        let s = try enviada()
        XCTAssertEqual(s.estado, .enviada)
        XCTAssertEqual(s.fechaEnvio, envio)
        XCTAssertEqual(s.fechaBase, envio)
        XCTAssertEqual(s.eventos.map(\.tipo), [.creada, .enviada])
        XCTAssertEqual(calc.plazo(de: s, hoy: envio)?.diasRestantes, 32) // vence el lunes 16/02
    }

    func testIdentificacionDetieneYReiniciaElPlazo() throws {
        var s = try enviada()
        s = try MaquinaEstados.aplicar(.pidenIdentificacion(fecha: Apoyo.fecha(2026, 1, 20)), a: s, nota: "Piden el DNI")
        XCTAssertEqual(s.estado, .esperandoUsuario)
        XCTAssertNil(calc.plazo(de: s, hoy: Apoyo.fecha(2026, 1, 21)))
        XCTAssertEqual(calc.estadoDePlazo(de: s, hoy: Apoyo.fecha(2026, 6, 1)), .sinPlazo)
        XCTAssertEqual(s.eventos.last?.nota, "Piden el DNI")
        s = try MaquinaEstados.aplicar(.usuarioContesta(fecha: Apoyo.fecha(2026, 1, 22)), a: s)
        XCTAssertEqual(s.estado, .enviada)
        XCTAssertEqual(s.fechaBase, Apoyo.fecha(2026, 1, 22))
        XCTAssertEqual(s.fechaEnvio, envio)
        // 22/02/2026 es domingo → lunes 23.
        XCTAssertEqual(Apoyo.dia(calc.plazo(de: s, hoy: Apoyo.fecha(2026, 1, 23))!.vencimiento), "2026-02-23")
        s = try MaquinaEstados.aplicar(.pidenAclaracion(fecha: Apoyo.fecha(2026, 1, 25)), a: s)
        XCTAssertEqual(s.estado, .esperandoUsuario)
        XCTAssertEqual(s.eventos.map(\.tipo), [.creada, .enviada, .pidenIdentificacion, .usuarioContesta, .pidenAclaracion])
    }

    func testProrroga() throws {
        var s = try enviada()
        s = try MaquinaEstados.aplicar(.prorrogaComunicada(fecha: Apoyo.fecha(2026, 2, 10)), a: s)
        XCTAssertTrue(s.prorrogada)
        XCTAssertEqual(s.estado, .enviada)
        XCTAssertEqual(Apoyo.dia(calc.plazo(de: s, hoy: Apoyo.fecha(2026, 2, 11))!.vencimiento), "2026-04-15")
        XCTAssertThrowsError(try MaquinaEstados.aplicar(.prorrogaComunicada(fecha: Apoyo.fecha(2026, 2, 11)), a: s)) {
            XCTAssertEqual($0 as? ErrorTransicion, .prorrogaYaComunicada)
        }
    }

    func testRespuestaCierreYReapertura() throws {
        var s = try enviada()
        XCTAssertThrowsError(try MaquinaEstados.aplicar(.respuesta(fecha: envio, resultado: .sinRespuesta), a: s)) {
            XCTAssertEqual($0 as? ErrorTransicion, .resultadoNoValido)
        }
        s = try MaquinaEstados.aplicar(.respuesta(fecha: Apoyo.fecha(2026, 2, 1), resultado: .insatisfactoria), a: s)
        XCTAssertEqual(s.estado, .respondida)
        XCTAssertEqual(s.resultado, .insatisfactoria)
        XCTAssertEqual(calc.estadoDePlazo(de: s, hoy: Apoyo.fecha(2026, 12, 1)), .sinPlazo)
        s = try MaquinaEstados.aplicar(.reclamacionAnotada(fecha: Apoyo.fecha(2026, 2, 5)), a: s)
        s = try MaquinaEstados.aplicar(.cerrar(fecha: Apoyo.fecha(2026, 2, 6)), a: s)
        XCTAssertEqual(s.estado, .cerrada)
        XCTAssertEqual(s.resultado, .insatisfactoria)
        s = try MaquinaEstados.aplicar(.reabrir(fecha: Apoyo.fecha(2026, 2, 7)), a: s)
        XCTAssertEqual(s.estado, .respondida)
        XCTAssertEqual(s.resultado, .insatisfactoria)
        XCTAssertEqual(s.eventos.map(\.tipo), [.creada, .enviada, .respuesta, .reclamacionAnotada, .cerrada, .reabierta])
    }

    func testCerrarSinRespuestaYReabrir() throws {
        var s = try enviada()
        s = try MaquinaEstados.aplicar(.cerrar(fecha: Apoyo.fecha(2026, 3, 1)), a: s)
        XCTAssertEqual(s.resultado, .sinRespuesta)
        s = try MaquinaEstados.aplicar(.reabrir(fecha: Apoyo.fecha(2026, 3, 2)), a: s)
        XCTAssertEqual(s.estado, .enviada)
        XCTAssertNil(s.resultado)
        XCTAssertEqual(calc.estadoDePlazo(de: s, hoy: Apoyo.fecha(2026, 3, 2)), .vencida)
        // Una solicitud a la espera del usuario también se puede cerrar.
        var espera = try enviada()
        espera = try MaquinaEstados.aplicar(.pidenIdentificacion(fecha: envio), a: espera)
        XCTAssertEqual(try MaquinaEstados.aplicar(.cerrar(fecha: envio), a: espera).estado, .cerrada)
    }

    func testCerrarApagaElRecordatorio() throws {
        var s = try enviada()
        s.recordatorioActivo = true
        XCTAssertFalse(try MaquinaEstados.aplicar(.cerrar(fecha: envio), a: s).recordatorioActivo)
    }

    func testProrrogaMientrasSeEsperaAlUsuario() throws {
        var s = try enviada()
        s = try MaquinaEstados.aplicar(.pidenAclaracion(fecha: envio), a: s)
        s = try MaquinaEstados.aplicar(.prorrogaComunicada(fecha: envio), a: s)
        XCTAssertEqual(s.estado, .esperandoUsuario)
        XCTAssertTrue(s.prorrogada)
        s = try MaquinaEstados.aplicar(.respuesta(fecha: envio, resultado: .satisfactoria), a: s)
        XCTAssertEqual(s.estado, .respondida)
    }

    func testReiteracionYNota() throws {
        var s = try enviada()
        XCTAssertFalse(MaquinaEstados.puedeReiterar(s, hoy: Apoyo.fecha(2026, 2, 16), calculadora: calc))
        XCTAssertTrue(MaquinaEstados.puedeReiterar(s, hoy: Apoyo.fecha(2026, 2, 17), calculadora: calc))
        XCTAssertFalse(MaquinaEstados.puedeReiterar(Apoyo.solicitud(), hoy: Apoyo.fecha(2026, 2, 17), calculadora: calc))
        s = try MaquinaEstados.aplicar(.reiteracionEnviada(fecha: Apoyo.fecha(2026, 2, 17)), a: s)
        XCTAssertEqual(s.estado, .enviada)
        XCTAssertEqual(s.fechaBase, envio)
        s = try MaquinaEstados.aplicar(.nota(fecha: Apoyo.fecha(2026, 2, 18), texto: "Llamé por teléfono"), a: s)
        XCTAssertEqual(s.eventos.last, Evento(id: s.eventos.last!.id, fecha: Apoyo.fecha(2026, 2, 18), tipo: .nota, nota: "Llamé por teléfono"))
    }

    func testTodasLasTransicionesValidasEInvalidas() {
        let f = Apoyo.fecha(2026, 3, 1)
        let acciones: [Accion] = [
            .marcarEnviada(fecha: f), .pidenIdentificacion(fecha: f), .pidenAclaracion(fecha: f),
            .usuarioContesta(fecha: f), .prorrogaComunicada(fecha: f), .respuesta(fecha: f, resultado: .satisfactoria),
            .reiteracionEnviada(fecha: f), .reclamacionAnotada(fecha: f), .cerrar(fecha: f), .reabrir(fecha: f),
            .nota(fecha: f, texto: "x"),
        ]
        let validas: [Estado: Set<String>] = [
            .borrador: ["marcarEnviada", "nota"],
            .enviada: ["pidenIdentificacion", "pidenAclaracion", "prorrogaComunicada", "respuesta", "reiteracionEnviada", "reclamacionAnotada", "cerrar", "nota"],
            .esperandoUsuario: ["usuarioContesta", "pidenIdentificacion", "pidenAclaracion", "prorrogaComunicada", "respuesta", "cerrar", "nota"],
            .respondida: ["reclamacionAnotada", "cerrar", "nota"],
            .cerrada: ["reabrir", "nota"],
        ]
        var probadas = 0
        for estado in Estado.allCases {
            XCTAssertEqual(MaquinaEstados.accionesDisponibles(en: estado), validas[estado])
            for accion in acciones {
                let s = Apoyo.solicitud(estado: estado, enviada: estado == .borrador ? nil : envio)
                let antes = s
                do {
                    let nueva = try MaquinaEstados.aplicar(accion, a: s)
                    XCTAssertTrue(validas[estado]!.contains(accion.nombre), "\(estado) admite \(accion.nombre)")
                    XCTAssertEqual(nueva.eventos.count, antes.eventos.count + 1)
                    XCTAssertEqual(nueva.eventos.last?.fecha, f)
                    XCTAssertEqual(nueva.id, antes.id)
                    XCTAssertEqual(nueva.numeroRegistro, antes.numeroRegistro)
                } catch {
                    XCTAssertFalse(validas[estado]!.contains(accion.nombre), "\(estado) rechaza \(accion.nombre)")
                    XCTAssertEqual(error as? ErrorTransicion, .transicionInvalida(desde: estado, accion: accion.nombre))
                }
                XCTAssertEqual(s, antes)
                probadas += 1
            }
        }
        XCTAssertEqual(probadas, 55)
    }

    func testFechaAnteriorAlEnvio() throws {
        let s = try enviada()
        XCTAssertThrowsError(try MaquinaEstados.aplicar(.respuesta(fecha: Apoyo.fecha(2026, 1, 10), resultado: .satisfactoria), a: s)) {
            XCTAssertEqual($0 as? ErrorTransicion, .fechaAnteriorAlEnvio)
        }
        // El mismo día, unas horas antes, se admite.
        XCTAssertNoThrow(try MaquinaEstados.aplicar(.respuesta(fecha: Apoyo.fecha(2026, 1, 15, 8), resultado: .satisfactoria), a: s))
    }

    // MARK: Almacén

    func testCrearEditarListarBorrar() throws {
        let almacen = try AlmacenSolicitudes(url: nil)
        XCTAssertTrue(almacen.solicitudes.isEmpty)
        let a = try almacen.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 1, 10), calendario: cal)
        let b = try almacen.crearBorrador(Apoyo.nueva(.supresion, regimen: .ukGDPR), fecha: Apoyo.fecha(2026, 1, 11), calendario: cal)
        XCTAssertEqual(a.numeroRegistro, "2026/0001")
        XCTAssertEqual(b.numeroRegistro, "2026/0002")
        XCTAssertEqual(a.estado, .borrador)
        XCTAssertEqual(a.eventos.map(\.tipo), [.creada])
        XCTAssertEqual(b.derecho, .supresion)
        XCTAssertEqual(b.regimen, .ukGDPR)

        var editada = a
        editada.cuerpo = "Texto nuevo"
        editada.cuerpoEditado = true
        editada.numeroRegistro = "1999/9999" // no se puede cambiar el número
        try almacen.guardar(editada)
        XCTAssertEqual(almacen.solicitud(id: a.id)?.cuerpo, "Texto nuevo")
        XCTAssertEqual(almacen.solicitud(id: a.id)?.numeroRegistro, "2026/0001")

        try almacen.eliminar(id: a.id)
        XCTAssertNil(almacen.solicitud(id: a.id))
        XCTAssertEqual(almacen.solicitudes.map(\.id), [b.id])
        // No reutiliza el número del borrado.
        XCTAssertEqual(try almacen.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 2, 1), calendario: cal).numeroRegistro, "2026/0003")
        // Cambio de año.
        XCTAssertEqual(try almacen.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2027, 1, 1), calendario: cal).numeroRegistro, "2027/0001")
        XCTAssertEqual(try almacen.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 12, 31), calendario: cal).numeroRegistro, "2026/0004")

        let fantasma = UUID()
        XCTAssertThrowsError(try almacen.eliminar(id: fantasma)) { XCTAssertEqual($0 as? ErrorAlmacen, .noExiste(fantasma)) }
        XCTAssertThrowsError(try almacen.guardar(a)) { XCTAssertEqual($0 as? ErrorAlmacen, .noExiste(a.id)) }
        XCTAssertThrowsError(try almacen.aplicar(.cerrar(fecha: envio), a: fantasma))
    }

    func testAplicarAccionesEnElAlmacen() throws {
        let almacen = try AlmacenSolicitudes(url: nil)
        let s = try almacen.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 1, 10), calendario: cal)
        XCTAssertThrowsError(try almacen.aplicar(.cerrar(fecha: envio), a: s.id)) {
            XCTAssertEqual($0 as? ErrorTransicion, .transicionInvalida(desde: .borrador, accion: "cerrar"))
        }
        XCTAssertEqual(almacen.solicitud(id: s.id)?.estado, .borrador)
        try almacen.aplicar(.marcarEnviada(fecha: envio), a: s.id)
        let despues = try almacen.aplicar(.respuesta(fecha: Apoyo.fecha(2026, 2, 1), resultado: .satisfactoria), a: s.id, nota: "Enviaron un ZIP")
        XCTAssertEqual(despues.estado, .respondida)
        XCTAssertEqual(almacen.solicitud(id: s.id), despues)
        XCTAssertEqual(despues.eventos.last?.nota, "Enviaron un ZIP")
    }

    func testPersisteEnDisco() throws {
        let url = Apoyo.ficheroTemporal()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var id = UUID()
        do {
            let almacen = try AlmacenSolicitudes(url: url)
            let s = try almacen.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 1, 10), calendario: cal)
            id = s.id
            try almacen.aplicar(.marcarEnviada(fecha: envio), a: s.id)
            let otra = try almacen.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 1, 12), calendario: cal)
            try almacen.eliminar(id: otra.id)
            try almacen.guardarPerfil(Perfil(nombre: "Lucía", correo: "lucia@example.com"))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        let reabierto = try AlmacenSolicitudes(url: url)
        XCTAssertEqual(reabierto.solicitudes.count, 1)
        let s = try XCTUnwrap(reabierto.solicitud(id: id))
        XCTAssertEqual(s.estado, .enviada)
        XCTAssertEqual(s.fechaBase, envio)
        XCTAssertEqual(s.eventos.map(\.tipo), [.creada, .enviada])
        XCTAssertEqual(reabierto.perfil?.nombre, "Lucía")
        // Tras reabrir tampoco reutiliza el número del borrado.
        XCTAssertEqual(try reabierto.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 3, 1), calendario: cal).numeroRegistro, "2026/0003")
        // No queda ningún fichero temporal junto al almacén.
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path), ["almacen.json"])
    }

    func testFicheroDanadoNoSeSobrescribe() throws {
        let url = Apoyo.ficheroTemporal()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("esto no es JSON".utf8).write(to: url)
        XCTAssertThrowsError(try AlmacenSolicitudes(url: url)) { XCTAssertEqual($0 as? ErrorAlmacen, .ficheroDanado) }
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "esto no es JSON")
        try Data(#"{"version":99,"solicitudes":[]}"#.utf8).write(to: url)
        XCTAssertThrowsError(try AlmacenSolicitudes(url: url)) { XCTAssertEqual($0 as? ErrorAlmacen, .versionNoCompatible(99)) }
        try Data(#"{"version":1,"solicitudes":"mal"}"#.utf8).write(to: url)
        XCTAssertThrowsError(try AlmacenSolicitudes(url: url)) { XCTAssertEqual($0 as? ErrorAlmacen, .ficheroDanado) }
    }

    func testPerfilYBorrarTodo() throws {
        let url = Apoyo.ficheroTemporal()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let almacen = try AlmacenSolicitudes(url: url)
        XCTAssertNil(almacen.perfil)
        try almacen.guardarPerfil(Perfil(nombre: "Ana"))
        XCTAssertEqual(almacen.perfil, Perfil(nombre: "Ana"))
        try almacen.guardarPerfil(Perfil(nombre: "  ", correo: ""))
        XCTAssertNil(almacen.perfil)
        try almacen.guardarPerfil(Perfil(nombre: "Ana"))
        try almacen.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 1, 10), calendario: cal)
        try almacen.borrarTodo()
        XCTAssertTrue(almacen.solicitudes.isEmpty)
        XCTAssertNil(almacen.perfil)
        XCTAssertEqual(try almacen.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 1, 10), calendario: cal).numeroRegistro, "2026/0001")
        try almacen.borrarTodo()
        let reabierto = try AlmacenSolicitudes(url: url)
        XCTAssertTrue(reabierto.solicitudes.isEmpty)
        XCTAssertNoThrow(try reabierto.excluirDeCopiaDeSeguridad(true))
        XCTAssertTrue(Perfil().estaVacio)
    }

    func testOrdenDelRegistro() throws {
        let almacen = try AlmacenSolicitudes(url: nil)
        let hoy = Apoyo.fecha(2026, 3, 1)
        func crear(_ dia: Int) throws -> UUID {
            try almacen.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 1, dia), calendario: cal).id
        }
        let borradorViejo = try crear(1)
        let tarde = try crear(2)      // enviada el 20/02 → vence el 20/03
        let pronto = try crear(3)     // enviada el 05/02 → vence el 05/03
        let vencida = try crear(4)    // enviada el 10/01 → venció el 10/02
        let esperando = try crear(5)
        let cerrada = try crear(6)
        let borradorNuevo = try crear(7)
        try almacen.aplicar(.marcarEnviada(fecha: Apoyo.fecha(2026, 2, 20)), a: tarde)
        try almacen.aplicar(.marcarEnviada(fecha: Apoyo.fecha(2026, 2, 5)), a: pronto)
        try almacen.aplicar(.marcarEnviada(fecha: Apoyo.fecha(2026, 1, 10)), a: vencida)
        try almacen.aplicar(.marcarEnviada(fecha: Apoyo.fecha(2026, 2, 1)), a: esperando)
        try almacen.aplicar(.pidenIdentificacion(fecha: Apoyo.fecha(2026, 2, 3)), a: esperando)
        try almacen.aplicar(.marcarEnviada(fecha: Apoyo.fecha(2026, 2, 1)), a: cerrada)
        try almacen.aplicar(.cerrar(fecha: Apoyo.fecha(2026, 2, 28)), a: cerrada)
        let orden = almacen.ordenadasParaRegistro(hoy: hoy, calculadora: calc).map(\.id)
        XCTAssertEqual(orden, [borradorNuevo, borradorViejo, vencida, pronto, tarde, esperando, cerrada])
    }

    func testModeloCodableIdaYVuelta() throws {
        var s = try enviada()
        s.destinatarioFormulario = URL(string: "https://example.com/privacidad")
        s.notas = "Nota con tildes: áéíóú ñ €"
        let datos = try Codificacion.codificador().encode(s)
        XCTAssertEqual(try Codificacion.decodificador().decode(Solicitud.self, from: datos), s)
        let texto = String(data: datos, encoding: .utf8)!
        XCTAssertTrue(texto.contains("\"estado\" : \"enviada\""))
        XCTAssertTrue(texto.contains("\"derecho\" : \"acceso\""))
        XCTAssertTrue(texto.contains("\"idiomaCarta\" : \"es\""))
    }
}
