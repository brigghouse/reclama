import Foundation
import XCTest
@testable import AcuseNucleo

final class PlantillasTests: XCTestCase {
    let plantillas = Plantillas(directorio: Apoyo.plantillas)
    let cal = Apoyo.calendario()

    private func resolver(_ texto: String, _ valores: [String: String] = [:], _ condiciones: [String: Bool] = [:]) throws -> Carta {
        try MotorPlantillas.resolver(plantilla: texto, valores: valores, condiciones: condiciones)
    }

    private func contextoMinimo() -> ContextoCarta {
        var c = ContextoCarta(fecha: Apoyo.fecha(2026, 1, 15), nombre: "Lucía Peña Ortiz", destinatario: "Empresa de Prueba, S.A.")
        c.datoIncorrecto = "Calle Vieja 1"
        c.datoCorrecto = "Calle Nueva 2"
        c.fechaSolicitud = Apoyo.fecha(2025, 12, 1)
        c.numeroRegistro = "2025/0007"
        c.derechoOriginal = .supresion
        return c
    }

    private func contextoMaximo() -> ContextoCarta {
        var c = contextoMinimo()
        c.correo = "lucia@example.com"
        c.direccion = "Calle Mayor 1, 2.º B\n28013 Madrid\nEspaña"
        c.otrosDatos = "Cliente n.º 123456"
        c.marcas = ["Marca Uno", "Marca Dos"]
        c.datosASuprimir = "Mi historial de pedidos\nMi número de teléfono"
        c.motivo = "Ya no soy cliente y no quiero que se elaboren perfiles con mis compras."
        return c
    }

    // MARK: Motor

    func testSustitucionYAsunto() throws {
        let carta = try resolver("ASUNTO: Hola {{nombre}}\nCuerpo para {{ nombre }}.\n", ["nombre": " Ana "])
        XCTAssertEqual(carta.asunto, "Hola Ana")
        XCTAssertEqual(carta.cuerpo, "Cuerpo para Ana.")
    }

    func testSinAsunto() {
        XCTAssertThrowsError(try resolver("Hola\nCuerpo")) { XCTAssertEqual($0 as? ErrorPlantilla, .sinAsunto) }
        XCTAssertThrowsError(try resolver("ASUNTO:   \nCuerpo")) { XCTAssertEqual($0 as? ErrorPlantilla, .sinAsunto) }
    }

    func testVariableAusenteEsError() {
        XCTAssertThrowsError(try resolver("ASUNTO: a\n{{nombre}}", ["nombre": "  "])) {
            XCTAssertEqual($0 as? ErrorPlantilla, .variableSinValor("nombre"))
        }
        XCTAssertThrowsError(try resolver("ASUNTO: a\n{{inventada}}", ["nombre": "Ana"])) {
            XCTAssertEqual($0 as? ErrorPlantilla, .variableDesconocida("inventada"))
        }
        XCTAssertThrowsError(try resolver("ASUNTO: a\n{{nombre", ["nombre": "Ana"]))
    }

    func testCondicionalVerdaderoYFalso() throws {
        let texto = "ASUNTO: a\nUno\n[[si extra]]\nDos {{x}}\n[[fin]]\nTres"
        XCTAssertEqual(try resolver(texto, ["x": "X"], ["extra": true]).cuerpo, "Uno\nDos X\nTres")
        // En el bloque descartado la variable sin valor no es un error.
        XCTAssertEqual(try resolver(texto, ["x": ""], ["extra": false]).cuerpo, "Uno\nTres")
        XCTAssertEqual(try resolver("ASUNTO: a\nA [[si c]]B[[fin]] C", [:], ["c": true]).cuerpo, "A B C")
        XCTAssertEqual(try resolver("ASUNTO: a\nA [[si c]]B[[fin]] C", [:], ["c": false]).cuerpo, "A  C")
    }

    func testErroresDeBloques() {
        XCTAssertThrowsError(try resolver("ASUNTO: a\n[[si x]]\nhola", [:], ["x": true])) {
            XCTAssertEqual($0 as? ErrorPlantilla, .bloqueSinCerrar)
        }
        XCTAssertThrowsError(try resolver("ASUNTO: a\n[[si x]][[si y]]a[[fin]][[fin]]", [:], ["x": true, "y": true])) {
            XCTAssertEqual($0 as? ErrorPlantilla, .bloqueAnidado)
        }
        XCTAssertThrowsError(try resolver("ASUNTO: a\nhola[[fin]]")) {
            XCTAssertEqual($0 as? ErrorPlantilla, .finSinBloque)
        }
        XCTAssertThrowsError(try resolver("ASUNTO: a\n[[si rara]]a[[fin]]")) {
            XCTAssertEqual($0 as? ErrorPlantilla, .condicionDesconocida("rara"))
        }
        XCTAssertThrowsError(try resolver("ASUNTO: a\n[[otra cosa]]")) {
            XCTAssertEqual($0 as? ErrorPlantilla, .condicionDesconocida("otra cosa"))
        }
        XCTAssertThrowsError(try resolver("ASUNTO: a\n[[si x"))
    }

    func testLosValoresDelUsuarioNoSeInterpretan() throws {
        let carta = try resolver(
            "ASUNTO: a\n{{nombre}}\n[[si c]]{{otro}}[[fin]]",
            ["nombre": "[[si c]]{{otro}}[[fin]] {{nombre}}", "otro": "Z"], ["c": false]
        )
        XCTAssertEqual(carta.cuerpo, "[[si c]]{{otro}}[[fin]] {{nombre}}")
    }

    func testLimpiezaDeLineasEnBlanco() throws {
        let carta = try resolver("ASUNTO: a\r\n\r\n\r\nUno  \r\n\r\n\r\n\r\nDos\r\n\r\n")
        XCTAssertEqual(carta.cuerpo, "Uno\n\nDos")
    }

    func testFechaLarga() {
        XCTAssertEqual(FechaTexto.larga(Apoyo.fecha(2026, 1, 5), idioma: .es, calendario: cal), "5 de enero de 2026")
        XCTAssertEqual(FechaTexto.larga(Apoyo.fecha(2026, 12, 31), idioma: .en, calendario: cal), "31 December 2026")
        XCTAssertEqual(FechaTexto.larga(Apoyo.fecha(2026, 9, 1), idioma: .es, calendario: cal), "1 de septiembre de 2026")
        // 31/12 a las 23:30 en Londres ya es 1 de enero en Madrid.
        let instante = Apoyo.fecha(2026, 12, 31, 23, 30, zona: Apoyo.londres)
        XCTAssertEqual(FechaTexto.larga(instante, idioma: .es, calendario: Apoyo.calendario(Apoyo.madrid)), "1 de enero de 2027")
        XCTAssertEqual(FechaTexto.iso(Apoyo.fecha(2026, 3, 7), calendario: cal), "2026-03-07")
    }

    // MARK: Los 20 ficheros

    func testExistenLosVeinteFicheros() throws {
        let ficheros = try FileManager.default.contentsOfDirectory(atPath: Apoyo.plantillas.path).filter { $0.hasSuffix(".txt") }
        XCTAssertEqual(ficheros.count, 20)
        for tipo in TipoCarta.allCases {
            for regimen in Regimen.allCases {
                for idioma in IdiomaCarta.allCases {
                    XCTAssertTrue(ficheros.contains(Plantillas.nombreFichero(tipo, regimen: regimen, idioma: idioma)))
                }
            }
        }
    }

    func testCadaPlantillaConContextoMinimoYMaximo() throws {
        for tipo in TipoCarta.allCases {
            for regimen in Regimen.allCases {
                for idioma in IdiomaCarta.allCases {
                    for (etiqueta, base) in [("mínimo", contextoMinimo()), ("máximo", contextoMaximo())] {
                        for publicidad in [true, false] {
                            var contexto = base
                            contexto.publicidadDirecta = publicidad
                            let nombre = "\(Plantillas.nombreFichero(tipo, regimen: regimen, idioma: idioma)) \(etiqueta)"
                            let carta = try plantillas.carta(tipo, regimen: regimen, idioma: idioma, contexto: contexto, calendario: cal)
                            for texto in [carta.asunto, carta.cuerpo] {
                                XCTAssertFalse(texto.contains("{{"), nombre)
                                XCTAssertFalse(texto.contains("}}"), nombre)
                                XCTAssertFalse(texto.contains("[["), nombre)
                                XCTAssertFalse(texto.contains("]]"), nombre)
                            }
                            XCTAssertFalse(carta.cuerpo.contains("\n\n\n"), nombre)
                            XCTAssertFalse(carta.asunto.contains("\n"), nombre)
                            XCTAssertFalse(carta.asunto.isEmpty, nombre)
                            XCTAssertTrue(carta.cuerpo.contains("Lucía Peña Ortiz"), nombre)
                            XCTAssertTrue(carta.cuerpo.contains("Empresa de Prueba, S.A."), nombre)
                            XCTAssertTrue(carta.cuerpo.hasPrefix("Lucía Peña Ortiz\n"), nombre)
                            XCTAssertTrue(carta.cuerpo.hasSuffix("\n\nLucía Peña Ortiz"), nombre)
                            XCTAssertGreaterThan(carta.cuerpo.count, 400, nombre)
                            // Trato de usted, nunca de vosotros.
                            if idioma == .es {
                                for palabra in [" vosotros", " habéis", " vuestr", " os "] {
                                    XCTAssertFalse(carta.cuerpo.lowercased().contains(palabra), "\(nombre): \(palabra)")
                                }
                                XCTAssertTrue(carta.cuerpo.contains("15 de enero de 2026"), nombre)
                            } else {
                                XCTAssertTrue(carta.cuerpo.contains("15 January 2026"), nombre)
                            }
                            // Régimen.
                            if regimen == .ukGDPR {
                                XCTAssertTrue(carta.cuerpo.contains("UK GDPR"), nombre)
                                XCTAssertTrue(carta.asunto.contains("UK GDPR") || tipo == .reiteracion, nombre)
                                XCTAssertFalse(carta.cuerpo.contains("RGPD"), nombre)
                                XCTAssertFalse(carta.cuerpo.contains("2016/679"), nombre)
                                XCTAssertFalse(carta.cuerpo.contains("12.3"), nombre)
                                XCTAssertFalse(carta.cuerpo.contains("12(3)"), nombre)
                                XCTAssertFalse(carta.cuerpo.contains("Agencia Española"), nombre)
                            } else {
                                XCTAssertFalse(carta.cuerpo.contains("UK GDPR"), nombre)
                                XCTAssertTrue(carta.cuerpo.contains(idioma == .es ? "RGPD" : "GDPR"), nombre)
                                XCTAssertFalse(carta.cuerpo.contains("ICO"), nombre)
                            }
                            // Artículo de cada carta.
                            if tipo != .reiteracion {
                                let articulo = Derecho(rawValue: tipo.rawValue)!.articulo
                                XCTAssertTrue(carta.asunto.contains("\(articulo)"), nombre)
                                XCTAssertTrue(carta.cuerpo.contains(idioma == .es ? "artículo \(articulo)" : "Article \(articulo)"), nombre)
                                XCTAssertTrue(carta.cuerpo.contains(idioma == .es ? "un mes" : "one month"), nombre)
                                XCTAssertTrue(carta.cuerpo.contains(idioma == .es ? "gratuita" : "free of charge"), nombre)
                            }
                        }
                    }
                }
            }
        }
    }

    func testContenidoObligatorioDeAcceso() throws {
        let es = try plantillas.carta(.acceso, regimen: .rgpdUE, idioma: .es, contexto: contextoMaximo(), calendario: cal).cuerpo
        for trozo in ["confirmen si tratan", "copia de mis datos", "fines del tratamiento", "categorías de datos",
                      "destinatarios", "plazo previsto de conservación", "origen de los datos", "decisiones automatizadas",
                      "garantías adecuadas", "artículo 12.3", "artículo 12.5", "Marca Uno, Marca Dos",
                      "Cliente n.º 123456", "Calle Mayor 1, 2.º B, 28013 Madrid, España", "lucia@example.com"] {
            XCTAssertTrue(es.contains(trozo), trozo)
        }
        let en = try plantillas.carta(.acceso, regimen: .ukGDPR, idioma: .en, contexto: contextoMaximo(), calendario: cal).cuerpo
        for trozo in ["confirm whether you process", "copy of my personal data", "purposes", "categories", "recipients",
                      "period for which the data will be stored", "source of the data", "automated decision-making",
                      "appropriate safeguards", "Article 15"] {
            XCTAssertTrue(en.contains(trozo), trozo)
        }
        // Sin datos opcionales no quedan etiquetas huérfanas.
        let minimo = try plantillas.carta(.acceso, regimen: .rgpdUE, idioma: .es, contexto: contextoMinimo(), calendario: cal).cuerpo
        for trozo in ["Correo electrónico:", "Dirección:", "Otros datos:", "marcas"] {
            XCTAssertFalse(minimo.contains(trozo), trozo)
        }
    }

    func testRectificacion() throws {
        let carta = try plantillas.carta(.rectificacion, regimen: .rgpdUE, idioma: .es, contexto: contextoMinimo(), calendario: cal).cuerpo
        XCTAssertTrue(carta.contains("Dato incorrecto: Calle Vieja 1"))
        XCTAssertTrue(carta.contains("Dato correcto: Calle Nueva 2"))
        XCTAssertTrue(carta.contains("artículo 19"))
        var sinDato = contextoMinimo()
        sinDato.datoCorrecto = ""
        XCTAssertThrowsError(try plantillas.carta(.rectificacion, regimen: .rgpdUE, idioma: .es, contexto: sinDato, calendario: cal)) {
            XCTAssertEqual($0 as? ErrorPlantilla, .variableSinValor("dato_correcto"))
        }
    }

    func testSupresionTodoOParte() throws {
        let todo = try plantillas.carta(.supresion, regimen: .rgpdUE, idioma: .es, contexto: contextoMinimo(), calendario: cal).cuerpo
        XCTAssertTrue(todo.contains("todos los datos personales"))
        XCTAssertFalse(todo.contains("los siguientes datos"))
        XCTAssertTrue(todo.contains("artículo 19"))
        XCTAssertTrue(todo.contains("consentimiento"))
        let parte = try plantillas.carta(.supresion, regimen: .rgpdUE, idioma: .es, contexto: contextoMaximo(), calendario: cal).cuerpo
        XCTAssertFalse(parte.contains("todos los datos personales"))
        XCTAssertTrue(parte.contains("los siguientes datos personales que me conciernen:\n\nMi historial de pedidos\nMi número de teléfono"))
        let en = try plantillas.carta(.supresion, regimen: .ukGDPR, idioma: .en, contexto: contextoMinimo(), calendario: cal).cuerpo
        XCTAssertTrue(en.contains("erase all personal data"))
        XCTAssertTrue(en.contains("Article 19"))
    }

    func testOposicionPublicidadYGeneral() throws {
        var c = contextoMaximo()
        c.publicidadDirecta = true
        let publicidad = try plantillas.carta(.oposicion, regimen: .rgpdUE, idioma: .es, contexto: c, calendario: cal).cuerpo
        XCTAssertTrue(publicidad.contains("mercadotecnia directa"))
        XCTAssertTrue(publicidad.contains("apartados 2 y 3"))
        XCTAssertFalse(publicidad.contains("Motivos:"))
        XCTAssertFalse(publicidad.contains("situación particular"))
        c.publicidadDirecta = false
        let general = try plantillas.carta(.oposicion, regimen: .rgpdUE, idioma: .es, contexto: c, calendario: cal).cuerpo
        XCTAssertTrue(general.contains("apartado 1"))
        XCTAssertTrue(general.contains("situación particular"))
        XCTAssertTrue(general.contains("Motivos: Ya no soy cliente"))
        XCTAssertFalse(general.contains("mercadotecnia"))
        c.motivo = ""
        let sinMotivo = try plantillas.carta(.oposicion, regimen: .rgpdUE, idioma: .es, contexto: c, calendario: cal).cuerpo
        XCTAssertFalse(sinMotivo.contains("Motivos:"))
        XCTAssertTrue(sinMotivo.contains("motivos legítimos imperiosos"))
    }

    func testReiteracion() throws {
        let es = try plantillas.carta(.reiteracion, regimen: .rgpdUE, idioma: .es, contexto: contextoMinimo(), calendario: cal)
        XCTAssertEqual(es.asunto, "Reiteración de mi solicitud del 1 de diciembre de 2025 (referencia 2025/0007)")
        for trozo in ["derecho de supresión (artículo 17 del RGPD)", "2025/0007", "artículo 12.3", "14 días", "artículo 77",
                      "Agencia Española de Protección de Datos"] {
            XCTAssertTrue(es.cuerpo.contains(trozo), trozo)
        }
        let uk = try plantillas.carta(.reiteracion, regimen: .ukGDPR, idioma: .en, contexto: contextoMinimo(), calendario: cal)
        for trozo in ["right to erasure (Article 17 UK GDPR)", "14 days", "section 164A of the Data Protection Act 2018", "Information Commission (formerly the ICO)", "section 165", "1 December 2025"] {
            XCTAssertTrue(uk.cuerpo.contains(trozo), trozo)
        }
        // Derogado desde el 19/06/2026 (Data (Use and Access) Act 2025, s. 103(6)).
        for idioma in [IdiomaCarta.es, .en] {
            let carta = try plantillas.carta(.reiteracion, regimen: .ukGDPR, idioma: idioma, contexto: contextoMinimo(), calendario: cal)
            XCTAssertFalse(carta.cuerpo.contains("77"))
            XCTAssertTrue(carta.cuerpo.contains("164A"))
        }
        var sinDatos = contextoMinimo()
        sinDatos.derechoOriginal = nil
        XCTAssertThrowsError(try plantillas.carta(.reiteracion, regimen: .rgpdUE, idioma: .es, contexto: sinDatos, calendario: cal)) {
            XCTAssertEqual($0 as? ErrorPlantilla, .variableSinValor("derecho_citado"))
        }
    }

    func testReiteracionDesdeUnaSolicitud() throws {
        var s = Apoyo.solicitud(estado: .enviada, numero: "2026/0003", enviada: Apoyo.fecha(2026, 1, 15))
        s.regimen = .ukGDPR
        s.idiomaCarta = .en
        s.derecho = .oposicion
        let carta = try plantillas.reiteracion(de: s, perfil: Perfil(nombre: "Lucy Smith"), fecha: Apoyo.fecha(2026, 2, 20), calendario: cal)
        XCTAssertTrue(carta.asunto.contains("15 January 2026"))
        XCTAssertTrue(carta.asunto.contains("2026/0003"))
        XCTAssertTrue(carta.cuerpo.contains("right to object (Article 21 UK GDPR)"))
        XCTAssertTrue(carta.cuerpo.contains("20 February 2026"))
        // Si la solicitud guarda quién la firmó, firma esa persona aunque no haya perfil.
        s.remitente = Perfil(nombre: "Ana Ejemplo")
        XCTAssertTrue(carta.cuerpo.contains("one-month"))
        var larga = s
        larga.prorrogada = true
        for (regimen, idioma) in [(Regimen.rgpdUE, IdiomaCarta.es), (.rgpdUE, .en), (.ukGDPR, .es), (.ukGDPR, .en)] {
            larga.regimen = regimen
            larga.idiomaCarta = idioma
            let cuerpo = try plantillas.reiteracion(
                de: larga, perfil: Perfil(nombre: "Lucy Smith"), fecha: Apoyo.fecha(2026, 5, 20), calendario: cal
            ).cuerpo
            XCTAssertTrue(cuerpo.contains(idioma == .es ? "incluida la prórroga" : "including the extension"))
            XCTAssertFalse(cuerpo.contains("one-month") || cuerpo.contains("plazo de un mes"), "Con prórroga no venció «un mes»")
        }
        let sinPerfil = try plantillas.reiteracion(de: s, perfil: Perfil(), fecha: Apoyo.fecha(2026, 2, 20), calendario: cal)
        XCTAssertTrue(sinPerfil.cuerpo.hasSuffix("Ana Ejemplo"))
    }

    func testNombreObligatorioYPlantillaInexistente() {
        var c = contextoMinimo()
        c.nombre = ""
        XCTAssertThrowsError(try plantillas.carta(.acceso, regimen: .rgpdUE, idioma: .es, contexto: c, calendario: cal)) {
            XCTAssertEqual($0 as? ErrorPlantilla, .variableSinValor("nombre"))
        }
        let vacias = Plantillas(directorio: FileManager.default.temporaryDirectory.appendingPathComponent("no-existe-\(UUID().uuidString)"))
        XCTAssertThrowsError(try vacias.carta(.acceso, regimen: .rgpdUE, idioma: .es, contexto: contextoMinimo(), calendario: cal)) {
            XCTAssertEqual($0 as? ErrorPlantilla, .plantillaNoEncontrada("acceso.rgpd.es.txt"))
        }
    }

    func testContextoDesdePerfilYEmpresa() {
        let empresa = Empresa(slug: "x", nombre: "Equis, S.L.", marcas: ["Equis Móvil"])
        let perfil = Perfil(nombre: "Ana", correo: "ana@example.com", direccion: "Calle 1", otrosDatos: "Usuario ana1")
        let c = ContextoCarta(fecha: Apoyo.fecha(2026, 1, 1), perfil: perfil, empresa: empresa)
        XCTAssertEqual(c.destinatario, "Equis, S.L.")
        XCTAssertEqual(c.marcas, ["Equis Móvil"])
        XCTAssertEqual(c.condiciones["tiene_correo"], true)
        XCTAssertEqual(c.condiciones["suprimir_todo"], true)
        XCTAssertEqual(c.condiciones["oposicion_general"], true)
        XCTAssertEqual(TipoCarta(.oposicion), .oposicion)
    }

    func testPlantillasSinTextoProhibido() throws {
        // El plan pide tono firme y cortés, sin amenazas, y no prometer resultados.
        for fichero in try FileManager.default.contentsOfDirectory(atPath: Apoyo.plantillas.path) where fichero.hasSuffix(".txt") {
            let texto = try String(contentsOf: Apoyo.plantillas.appendingPathComponent(fichero), encoding: .utf8).lowercased()
            for palabra in ["denuncia", "demanda", "abogado", "lawyer", "sue ", "legal action", "acciones legales", "gdpr-", "háis"] {
                XCTAssertFalse(texto.contains(palabra), "\(fichero): \(palabra)")
            }
            XCTAssertTrue(texto.hasPrefix("asunto: "), fichero)
            XCTAssertFalse(texto.contains("\r"), fichero)
        }
    }
}
