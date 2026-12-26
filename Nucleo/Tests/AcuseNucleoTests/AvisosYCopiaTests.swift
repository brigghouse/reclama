import Foundation
import XCTest
@testable import AcuseNucleo

final class AvisosTests: XCTestCase {
    let cal = Apoyo.calendario()
    let calc = CalculadoraPlazos.gregoriana(zona: Apoyo.madrid)
    var plan: PlanificadorAvisos { PlanificadorAvisos(calculadora: calc) }

    private func enviada(_ a: Int, _ m: Int, _ d: Int, recordatorio: Bool = true, prorrogada: Bool = false) -> Solicitud {
        Apoyo.solicitud(estado: .enviada, enviada: Apoyo.fecha(a, m, d), prorrogada: prorrogada, recordatorio: recordatorio)
    }

    func testFechasDeLosDosAvisos() {
        let s = enviada(2026, 3, 31) // vence el jueves 30/04/2026
        let avisos = plan.avisos(para: [s], ahora: Apoyo.fecha(2026, 4, 1))
        XCTAssertEqual(avisos.count, 2)
        XCTAssertEqual(avisos[0].tipo, .previo)
        XCTAssertEqual(avisos[0].fecha, Apoyo.fecha(2026, 4, 23, 9, 0))
        XCTAssertEqual(avisos[1].tipo, .vencida)
        XCTAssertEqual(avisos[1].fecha, Apoyo.fecha(2026, 5, 1, 9, 0))
        XCTAssertEqual(avisos[0].id, "acuse.\(s.id.uuidString.lowercased()).previo")
        XCTAssertEqual(avisos[1].id, "acuse.\(s.id.uuidString.lowercased()).vencida")
        XCTAssertEqual(avisos[0].componentes.year, 2026)
        XCTAssertEqual(avisos[0].componentes.month, 4)
        XCTAssertEqual(avisos[0].componentes.day, 23)
        XCTAssertEqual(avisos[0].componentes.hour, 9)
        XCTAssertEqual(avisos[0].componentes.minute, 0)
        XCTAssertEqual(avisos[0].destinatarioNombre, "Empresa de Prueba, S.A.")
        XCTAssertEqual(avisos[0].numeroRegistro, "2026/0001")
        XCTAssertEqual(PlanificadorAvisos.identificadores(de: s.id), avisos.map(\.id))
    }

    func testVencimientoMovidoAlLunesYCambioDeMes() {
        // 31/01/2026 → sábado 28/02 → lunes 02/03: previo el 23/02 y vencida el 03/03.
        let avisos = plan.avisos(para: [enviada(2026, 1, 31)], ahora: Apoyo.fecha(2026, 2, 1))
        XCTAssertEqual(avisos.map { Apoyo.dia($0.fecha) }, ["2026-02-23", "2026-03-03"])
        // Con prórroga: 15/01 → 15/04; previo el 08/04, vencida el 16/04.
        let conProrroga = plan.avisos(para: [enviada(2026, 1, 15, prorrogada: true)], ahora: Apoyo.fecha(2026, 2, 1))
        XCTAssertEqual(conProrroga.map { Apoyo.dia($0.fecha) }, ["2026-04-08", "2026-04-16"])
    }

    func testNueveDeLaMananaConCambioDeHora() {
        // Vence el lunes 30/03/2026; el aviso de vencida (31/03) ya cae en horario de verano.
        let avisos = plan.avisos(para: [enviada(2026, 2, 28)], ahora: Apoyo.fecha(2026, 3, 1))
        for aviso in avisos {
            XCTAssertEqual(cal.component(.hour, from: aviso.fecha), 9)
            XCTAssertEqual(cal.component(.minute, from: aviso.fecha), 0)
        }
        XCTAssertEqual(avisos.map { Apoyo.dia($0.fecha) }, ["2026-03-23", "2026-03-31"])
        XCTAssertEqual(avisos[1].fecha.timeIntervalSince(avisos[0].fecha), 8 * 86_400 - 3_600)
    }

    func testOmiteLosPasados() {
        let s = enviada(2026, 3, 31)
        XCTAssertEqual(plan.avisos(para: [s], ahora: Apoyo.fecha(2026, 4, 23, 8, 59)).count, 2)
        XCTAssertEqual(plan.avisos(para: [s], ahora: Apoyo.fecha(2026, 4, 23, 9, 0)).map(\.tipo), [.vencida])
        XCTAssertEqual(plan.avisos(para: [s], ahora: Apoyo.fecha(2026, 4, 30)).map(\.tipo), [.vencida])
        XCTAssertTrue(plan.avisos(para: [s], ahora: Apoyo.fecha(2026, 5, 1, 9, 0)).isEmpty)
    }

    func testSoloEnviadasConRecordatorio() {
        let ahora = Apoyo.fecha(2026, 2, 1)
        XCTAssertTrue(plan.avisos(para: [enviada(2026, 1, 31, recordatorio: false)], ahora: ahora).isEmpty)
        for estado in [Estado.borrador, .esperandoUsuario, .respondida, .cerrada] {
            let s = Apoyo.solicitud(estado: estado, enviada: Apoyo.fecha(2026, 1, 31), recordatorio: true)
            XCTAssertTrue(plan.avisos(para: [s], ahora: ahora).isEmpty, "\(estado)")
        }
        var sinBase = enviada(2026, 1, 31)
        sinBase.fechaBase = nil
        XCTAssertTrue(plan.avisos(para: [sinBase], ahora: ahora).isEmpty)
    }

    func testTopeLosMasProximosPrimero() {
        var solicitudes: [Solicitud] = []
        for i in 0..<40 {
            let base = cal.date(byAdding: .day, value: i, to: Apoyo.fecha(2026, 1, 1))!
            solicitudes.append(Apoyo.solicitud(estado: .enviada, numero: NumeradorRegistro.formato(anio: 2026, numero: i + 1), enviada: base, recordatorio: true))
        }
        let ahora = Apoyo.fecha(2026, 1, 1)
        let todos = plan.avisos(para: solicitudes.shuffled(), ahora: ahora, tope: 1000)
        XCTAssertEqual(todos.count, 80)
        XCTAssertEqual(todos.map(\.fecha), todos.map(\.fecha).sorted())
        let limitados = plan.avisos(para: solicitudes, ahora: ahora)
        XCTAssertEqual(limitados.count, 60)
        XCTAssertEqual(limitados, Array(todos.prefix(60)))
        XCTAssertEqual(Set(limitados.map(\.id)).count, 60)
        XCTAssertTrue(plan.avisos(para: solicitudes, ahora: ahora, tope: 0).isEmpty)
    }
}

final class CopiaTests: XCTestCase {
    let cal = Apoyo.calendario()
    let envio = Apoyo.fecha(2026, 1, 15)

    private func almacenConDatos() throws -> AlmacenSolicitudes {
        let almacen = try AlmacenSolicitudes(url: nil)
        let a = try almacen.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 1, 10), calendario: cal)
        try almacen.aplicar(.marcarEnviada(fecha: envio), a: a.id)
        try almacen.aplicar(.pidenIdentificacion(fecha: Apoyo.fecha(2026, 1, 20)), a: a.id, nota: "Piden DNI")
        try almacen.crearBorrador(Apoyo.nueva(.oposicion, regimen: .ukGDPR), fecha: Apoyo.fecha(2026, 1, 11), calendario: cal)
        try almacen.guardarPerfil(Perfil(nombre: "Lucía Peña", correo: "lucia@example.com", direccion: "Calle 1\nMadrid", otrosDatos: "Cliente 1"))
        return almacen
    }

    func testIdaYVueltaEnDispositivoLimpio() throws {
        let origen = try almacenConDatos()
        let datos = try origen.exportar(fecha: Apoyo.fecha(2026, 2, 1))
        let destino = try AlmacenSolicitudes(url: nil)
        let resultado = try destino.importar(datos, calendario: cal)
        XCTAssertEqual(resultado, ResultadoImportacion(anadidas: 2, duplicadas: 0, renumeradas: 0, perfilImportado: true))
        XCTAssertEqual(destino.solicitudes, origen.solicitudes)
        XCTAssertEqual(destino.perfil, origen.perfil)
        // La numeración continúa después de lo importado.
        XCTAssertEqual(try destino.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 2, 2), calendario: cal).numeroRegistro, "2026/0003")
        XCTAssertEqual(Exportador.nombreFichero(fecha: Apoyo.fecha(2026, 12, 25), calendario: cal), "acuse-copia-2026-12-25.json")
        let copia = try Importador.leer(datos)
        XCTAssertEqual(copia.version, 1)
        XCTAssertEqual(copia.exportado, Apoyo.fecha(2026, 2, 1))
    }

    func testImportarDosVecesNoDuplica() throws {
        let origen = try almacenConDatos()
        let datos = try origen.exportar(fecha: Apoyo.fecha(2026, 2, 1))
        let resultado = try origen.importar(datos, calendario: cal)
        XCTAssertEqual(resultado, ResultadoImportacion(anadidas: 0, duplicadas: 2, renumeradas: 0, perfilImportado: false))
        XCTAssertEqual(origen.solicitudes.count, 2)
    }

    func testChoqueDeNumeroConservaElLocalYRenumera() throws {
        let origen = try almacenConDatos()
        let datos = try origen.exportar(fecha: Apoyo.fecha(2026, 2, 1))
        let destino = try AlmacenSolicitudes(url: nil)
        let local = try destino.crearBorrador(Apoyo.nueva(nombre: "Local"), fecha: Apoyo.fecha(2026, 1, 5), calendario: cal)
        try destino.guardarPerfil(Perfil(nombre: "Perfil local"))
        let resultado = try destino.importar(datos, calendario: cal)
        XCTAssertEqual(resultado, ResultadoImportacion(anadidas: 2, duplicadas: 0, renumeradas: 1, perfilImportado: false))
        XCTAssertEqual(destino.solicitud(id: local.id)?.numeroRegistro, "2026/0001")
        XCTAssertEqual(destino.perfil?.nombre, "Perfil local")
        let numeros = destino.solicitudes.map(\.numeroRegistro)
        XCTAssertEqual(Set(numeros).count, 3)
        XCTAssertEqual(numeros.sorted(), ["2026/0001", "2026/0002", "2026/0003"])
        // El importado conserva su contenido aunque cambie de número.
        let importadas = destino.solicitudes.filter { $0.id != local.id }
        XCTAssertEqual(Set(importadas.map(\.id)), Set(origen.solicitudes.map(\.id)))
        XCTAssertEqual(try destino.crearBorrador(Apoyo.nueva(), fecha: Apoyo.fecha(2026, 3, 1), calendario: cal).numeroRegistro, "2026/0004")
    }

    func testNumeroImportadoNoValidoSeRenumera() throws {
        var s = Apoyo.solicitud(numero: "lo que sea")
        s.fechaCreacion = Apoyo.fecha(2025, 6, 1)
        let datos = try Exportador.datos(solicitudes: [s, s], perfil: nil, fecha: envio)
        let destino = try AlmacenSolicitudes(url: nil)
        let r = try destino.importar(datos, calendario: cal)
        XCTAssertEqual(r, ResultadoImportacion(anadidas: 1, duplicadas: 1, renumeradas: 1, perfilImportado: false))
        XCTAssertEqual(destino.solicitudes.first?.numeroRegistro, "2025/0001")
    }

    func testFicherosNoValidos() throws {
        let almacen = try almacenConDatos()
        let antes = almacen.solicitudes
        func error(_ datos: Data) -> ErrorCopia? {
            do { _ = try almacen.importar(datos, calendario: cal); return nil } catch { return error as? ErrorCopia }
        }
        XCTAssertEqual(error(Data("no es JSON".utf8)), .jsonInvalido)
        XCTAssertEqual(error(Data()), .jsonInvalido)
        XCTAssertEqual(error(Data("[]".utf8)), .jsonInvalido)
        XCTAssertEqual(error(Data(#"{"solicitudes":[]}"#.utf8)), .jsonInvalido)
        XCTAssertEqual(error(Data(#"{"version":2,"exportado":"2026-01-01T00:00:00Z","solicitudes":[]}"#.utf8)), .versionDesconocida(2))
        XCTAssertEqual(error(Data(#"{"version":0}"#.utf8)), .versionDesconocida(0))
        XCTAssertEqual(error(Data(#"{"version":1,"exportado":"ayer","solicitudes":[]}"#.utf8)), .contenidoInvalido("estructura"))
        XCTAssertEqual(error(Data(#"{"version":1,"exportado":"2026-01-01T00:00:00Z","solicitudes":[{"id":"x"}]}"#.utf8)), .contenidoInvalido("estructura"))
        XCTAssertEqual(error(Data(count: Importador.tamanoMaximo + 1)), .demasiadoGrande)
        // Una copia vacía y válida no cambia nada.
        XCTAssertNil(error(Data(#"{"version":1,"exportado":"2026-01-01T00:00:00Z","solicitudes":[]}"#.utf8)))
        XCTAssertEqual(almacen.solicitudes, antes)
    }

    func testContenidoHostil() throws {
        var larga = Apoyo.solicitud()
        larga.cuerpo = String(repeating: "a", count: Importador.maximoCarta + 1)
        XCTAssertThrowsError(try Importador.leer(try Exportador.datos(solicitudes: [larga], perfil: nil, fecha: envio))) {
            XCTAssertEqual($0 as? ErrorCopia, .contenidoInvalido("texto"))
        }
        var eventos = Apoyo.solicitud()
        eventos.eventos = (0...Importador.maximoEventos).map { _ in Evento(fecha: envio, tipo: .nota) }
        XCTAssertThrowsError(try Importador.leer(try Exportador.datos(solicitudes: [eventos], perfil: nil, fecha: envio))) {
            XCTAssertEqual($0 as? ErrorCopia, .contenidoInvalido("eventos"))
        }
        var enlace = Apoyo.solicitud()
        enlace.destinatarioFormulario = URL(string: "javascript:alert(1)")
        XCTAssertThrowsError(try Importador.leer(try Exportador.datos(solicitudes: [enlace], perfil: nil, fecha: envio))) {
            XCTAssertEqual($0 as? ErrorCopia, .contenidoInvalido("formulario"))
        }
        // Un valor de enumeración desconocido invalida el fichero entero, sin importar nada a medias.
        let json = #"{"version":1,"exportado":"2026-01-01T00:00:00Z","solicitudes":[{"estado":"hackeada"}]}"#
        XCTAssertThrowsError(try Importador.leer(Data(json.utf8)))
    }

    /// Ficheros con forma de copia pero con valores que Acuse nunca escribe.
    func testCopiasManipuladas() throws {
        func fallo(_ cambio: (inout Solicitud) -> Void) -> ErrorCopia? {
            var s = Apoyo.solicitud()
            cambio(&s)
            do {
                _ = try Importador.leer(try Exportador.datos(solicitudes: [s], perfil: nil, fecha: envio))
                return nil
            } catch { return error as? ErrorCopia }
        }
        XCTAssertNil(fallo { $0.destinatarioCorreo = "privacidad@example.com" })
        for malo in ["a@b.com,c@d.com", "a@b.com?bcc=c@d.com", "a@b.com\nBcc: c@d.com", "a b@c.com", "a@b@c.com", "x"] {
            var s = Apoyo.solicitud()
            s.destinatarioCorreo = malo
            let copia = try Importador.leer(try Exportador.datos(solicitudes: [s], perfil: nil, fecha: envio))
            XCTAssertEqual(copia.solicitudes.count, 1)
            XCTAssertNil(copia.solicitudes[0].destinatarioCorreo, malo)
        }
        XCTAssertEqual(fallo { $0.fechaCreacion = Date(timeIntervalSince1970: 90_000_000_000) }, .contenidoInvalido("fechas"))
        XCTAssertEqual(fallo { $0.estado = .enviada; $0.fechaEnvio = nil; $0.fechaBase = nil }, .contenidoInvalido("estado"))
        XCTAssertEqual(fallo { $0.remitente = Perfil(nombre: String(repeating: "a", count: 10_001)) }, .contenidoInvalido("texto"))

        // Un número enorme no arrastra la numeración, y los eventos repetidos reciben otro id.
        var s = Apoyo.solicitud(numero: "2026/999999999")
        s.fechaCreacion = Apoyo.fecha(2026, 1, 1)
        let repetido = Evento(fecha: envio, tipo: .nota)
        s.eventos = [repetido, repetido]
        let destino = try AlmacenSolicitudes(url: nil)
        let datos = try Exportador.datos(solicitudes: [s], perfil: nil, fecha: envio)
        XCTAssertEqual(try destino.importar(datos, calendario: cal).renumeradas, 1)
        XCTAssertEqual(destino.solicitudes.first?.numeroRegistro, "2026/0001")
        XCTAssertEqual(Set(destino.solicitudes[0].eventos.map(\.id)).count, 2)
    }

    /// Los detalles del borrador viajan en la copia y se borran al anotar el envío.
    func testDetallesDelBorrador() throws {
        let almacen = try AlmacenSolicitudes(url: nil)
        var s = try almacen.crearBorrador(Apoyo.nueva(), fecha: envio, calendario: cal)
        s.detalles = DetallesCarta(suprimirTodo: false, datosASuprimir: "Mi teléfono")
        try almacen.guardar(s)
        let copia = try Importador.leer(try almacen.exportar(fecha: envio))
        XCTAssertEqual(copia.solicitudes.first?.detalles?.datosASuprimir, "Mi teléfono")
        XCTAssertNil(try almacen.aplicar(.marcarEnviada(fecha: envio), a: s.id).detalles)
    }

    func testImportacionFallidaNoTocaElDisco() throws {
        let url = Apoyo.ficheroTemporal()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let almacen = try AlmacenSolicitudes(url: url)
        try almacen.crearBorrador(Apoyo.nueva(), fecha: envio, calendario: cal)
        let antes = try Data(contentsOf: url)
        XCTAssertThrowsError(try almacen.importar(Data("{".utf8), calendario: cal))
        XCTAssertEqual(try Data(contentsOf: url), antes)
    }

    // MARK: Expediente

    func testExpediente() throws {
        var s = Apoyo.solicitud(estado: .enviada, numero: "2026/0012", enviada: envio)
        s.asunto = "Solicitud de acceso"
        s.cuerpo = "Texto de la carta."
        s.notas = "Guardar justificante."
        s = try MaquinaEstados.aplicar(.reiteracionEnviada(fecha: Apoyo.fecha(2026, 2, 20)), a: s, nota: "Segunda carta")
        let es = Expediente.texto(de: s, idioma: .es, calendario: cal, hoy: Apoyo.fecha(2026, 2, 26))
        for trozo in ["EXPEDIENTE 2026/0012", "Destinatario: Empresa de Prueba, S.A.", "privacidad@example.com",
                      "derecho de acceso (artículo 15 del RGPD)", "Fecha de envío: 15 de enero de 2026",
                      "Vencimiento del plazo: 16 de febrero de 2026 (fecha orientativa, no cuenta festivos)",
                      "Plazo vencido hace 10 días.", "- 20 de febrero de 2026: reiteración enviada. Segunda carta",
                      "NOTAS", "Guardar justificante.", "Asunto: Solicitud de acceso", "Texto de la carta.",
                      "No es un acuse de recibo"] {
            XCTAssertTrue(es.contains(trozo), trozo)
        }
        let en = Expediente.texto(de: s, idioma: .en, calendario: cal, hoy: Apoyo.fecha(2026, 2, 1))
        for trozo in ["CASE FILE 2026/0012", "right of access (Article 15 GDPR)", "Response due: 16 February 2026", "TIMELINE", "request created", "reminder sent"] {
            XCTAssertTrue(en.contains(trozo), trozo)
        }
        XCTAssertFalse(en.contains("Overdue"))
        XCTAssertEqual(Expediente.nombreFichero(de: s), "acuse-2026-0012.txt")
        var rara = s
        rara.numeroRegistro = "../../etc/passwd"
        XCTAssertFalse(Expediente.nombreFichero(de: rara).contains("/"))
        XCTAssertFalse(Expediente.nombreFichero(de: rara).contains(".."))
        // Todos los casos tienen nombre en los dos idiomas.
        for es in [true, false] {
            XCTAssertTrue(TipoEvento.allCases.allSatisfy { !Expediente.nombre($0, es: es).isEmpty })
            XCTAssertTrue(Estado.allCases.allSatisfy { !Expediente.nombre($0, es: es).isEmpty })
            XCTAssertTrue(Canal.allCases.allSatisfy { !Expediente.nombre($0, es: es).isEmpty })
            XCTAssertTrue(Resultado.allCases.allSatisfy { !Expediente.nombre($0, es: es).isEmpty })
        }
    }

    // MARK: mailto

    func testMailto() throws {
        let url = try XCTUnwrap(EnlaceCorreo.mailto(
            destinatario: " dpd@example.com ", asunto: "Solicitud de acceso (artículo 15) & más",
            cuerpo: "Línea uno\nLínea dos: ¿qué tal? 100 % + a=b&c"
        ))
        let texto = url.absoluteString
        XCTAssertTrue(texto.hasPrefix("mailto:dpd@example.com?subject="))
        XCTAssertTrue(texto.contains("art%C3%ADculo%2015"))
        XCTAssertTrue(texto.contains("%26%20m%C3%A1s"))
        XCTAssertTrue(texto.contains("uno%0D%0AL%C3%ADnea"))
        XCTAssertTrue(texto.contains("100%20%25%20%2B%20a%3Db%26c"))
        XCTAssertEqual(texto.filter { $0 == "&" }.count, 1)
        XCTAssertEqual(texto.filter { $0 == "?" }.count, 1)
        XCTAssertFalse(texto.contains(" "))
        XCTAssertFalse(texto.contains("\n"))
        // Ida y vuelta del cuerpo.
        let cuerpo = try XCTUnwrap(texto.components(separatedBy: "&body=").last?.removingPercentEncoding)
        XCTAssertEqual(cuerpo, "Línea uno\r\nLínea dos: ¿qué tal? 100 % + a=b&c")
    }

    func testMailtoUmbralYDireccionesNoValidas() {
        let base = "mailto:a@b.es?subject=x&body=".count
        XCTAssertNotNil(EnlaceCorreo.mailto(destinatario: "a@b.es", asunto: "x", cuerpo: String(repeating: "a", count: 8000 - base)))
        XCTAssertNil(EnlaceCorreo.mailto(destinatario: "a@b.es", asunto: "x", cuerpo: String(repeating: "a", count: 8000 - base + 1)))
        // Una tilde ocupa seis caracteres codificada.
        XCTAssertNil(EnlaceCorreo.mailto(destinatario: "a@b.es", asunto: "x", cuerpo: String(repeating: "á", count: 1400)))
        for mala in ["", "sin-arroba", "a@b", "a b@c.es", "a@b.es,c@d.es", "a@b.es?bcc=x@y.es", "a@b.es&cc=x@y.es",
                     "a@b.es\nBcc: x@y.es", "@b.es", "a@.es", "a@b.es.", "a@@b.es", "a%0A@b.es"] {
            XCTAssertNil(EnlaceCorreo.mailto(destinatario: mala, asunto: "x", cuerpo: "y"), mala)
            XCTAssertFalse(EnlaceCorreo.esDireccionValida(mala), mala)
        }
        XCTAssertTrue(EnlaceCorreo.esDireccionValida("proteccion.datos+rgpd@sub.example.co.uk"))
    }
}
