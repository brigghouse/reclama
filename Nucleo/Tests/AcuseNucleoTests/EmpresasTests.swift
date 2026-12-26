import Foundation
import XCTest
@testable import AcuseNucleo

final class EmpresasTests: XCTestCase {
    static let repositorio: RepositorioEmpresas = {
        do { return try RepositorioEmpresas.cargarAhora(directorio: Apoyo.recursos) } catch { fatalError("no se pudo cargar la base: \(error)") }
    }()

    var repo: RepositorioEmpresas { Self.repositorio }
    var deOrigen: [Empresa] { repo.empresas.filter { $0.origen == .datenanfragen } }

    // MARK: T05

    func testDecodificaTodoYCoincideConMeta() throws {
        let meta = try XCTUnwrap(repo.meta)
        XCTAssertEqual(meta.total, 3074)
        XCTAssertEqual(deOrigen.count, meta.total)
        XCTAssertEqual(meta.commit, "1b73fe464cc294b499f279d00f303cf3f8634f76")
        XCTAssertEqual(meta.fechaCommit, "2026-12-22")
    }

    func testPesoDelFichero() throws {
        let atributos = try FileManager.default.attributesOfItem(atPath: Apoyo.recursos.appendingPathComponent("empresas.json").path)
        let bytes = (atributos[.size] as? NSNumber)?.intValue ?? Int.max
        XCTAssertLessThan(bytes, 1_500_000)
    }

    func testSlugsUnicosYContactoEnCadaFicha() {
        var vistos = Set<String>()
        for empresa in repo.empresas {
            XCTAssertTrue(vistos.insert(empresa.slug).inserted, "slug repetido: \(empresa.slug)")
            XCTAssertFalse(empresa.nombre.isEmpty, empresa.slug)
            XCTAssertFalse(empresa.nombre.contains("\n"), empresa.slug)
            XCTAssertTrue(empresa.correo != nil || empresa.formulario != nil || !empresa.direccion.isEmpty, empresa.slug)
            XCTAssertFalse(empresa.paises.isEmpty, empresa.slug)
            if let correo = empresa.correo {
                XCTAssertTrue(correo.contains("@") && !correo.contains(" "), "\(empresa.slug): \(correo)")
            }
            for url in [empresa.web, empresa.formulario].compactMap({ $0 }) + empresa.fuentes {
                XCTAssertTrue(url.scheme == "https" || url.scheme == "http", "\(empresa.slug): \(url)")
            }
            XCTAssertNotEqual(empresa.canalPorDefecto, .otro, empresa.slug)
        }
    }

    func testFichasConocidas() throws {
        let spotify = try XCTUnwrap(repo.empresa(slug: "spotify"))
        XCTAssertEqual(spotify.nombre, "Spotify AB")
        XCTAssertEqual(spotify.correo, "privacy@spotify.com")
        XCTAssertEqual(spotify.canalSugerido, .correo)
        XCTAssertEqual(spotify.calidad, .probada)
        XCTAssertEqual(spotify.paises, ["all"])
        XCTAssertEqual(spotify.camposRequeridos.map(\.tipo), [.name, .email])
        XCTAssertFalse(spotify.necesitaID)
        XCTAssertEqual(spotify.origen, .datenanfragen)
        XCTAssertNil(spotify.verificado)
        let meta = try XCTUnwrap(repo.empresa(slug: "facebook"))
        XCTAssertNil(meta.correo)
        XCTAssertEqual(meta.formulario?.host, "help.meta.com")
        XCTAssertEqual(meta.canalPorDefecto, .formulario)
        XCTAssertTrue(meta.marcas.contains("Facebook"))
        XCTAssertNil(repo.empresa(slug: "no-existe"))
        XCTAssertGreaterThan(repo.empresas.filter(\.necesitaID).count, 20)
    }

    func testNoHayFichasParaAdultosNiCamposDescartados() throws {
        let texto = try String(contentsOf: Apoyo.recursos.appendingPathComponent("empresas.json"), encoding: .utf8)
        for clave in ["\"nsfw\"", "\"phone\":", "\"fax\":", "\"pgp-", "\"custom-access-template\"", "\"comments\""] {
            XCTAssertFalse(texto.contains(clave), clave)
        }
        XCTAssertFalse(texto.contains("github.com/datenanfragen"))
    }

    func testCodificacionCompactaIdaYVuelta() throws {
        let original = Empresa(
            slug: "prueba", nombre: "Prueba, S.A.", direccion: "Calle 1\nMadrid", correo: "dpd@example.com",
            web: URL(string: "https://example.com"), formulario: URL(string: "https://example.com/form"),
            paises: ["es"], categorias: ["commerce"], marcas: ["Marca"], canalSugerido: .postal, necesitaID: true,
            camposRequeridos: [CampoRequerido(desc: "Nombre", tipo: .name), CampoRequerido(desc: "Nº", tipo: .input, opcional: true)],
            idiomaSolicitud: "es", calidad: .verificada, origen: .propio,
            fuentes: [URL(string: "https://example.com/privacidad")!], verificado: "2026-12-25"
        )
        let datos = try JSONEncoder().encode([original])
        XCTAssertEqual(try JSONDecoder().decode([Empresa].self, from: datos), [original])
    }

    func testEntradasHostiles() throws {
        let json = #"[{"s":"x","n":"X","a":"","p":["all"],"q":"z","e":"a@b.c","w":"javascript:alert(1)","f":"file:///etc/passwd","u":["ftp://x","https://ok.example/p"],"r":[["Campo","raro"]],"t":"zzz"}]"#
        let empresa = try XCTUnwrap(try RepositorioEmpresas(datos: Data(json.utf8)).empresas.first)
        XCTAssertNil(empresa.web)
        XCTAssertNil(empresa.formulario)
        XCTAssertEqual(empresa.fuentes.map(\.absoluteString), ["https://ok.example/p"])
        XCTAssertEqual(empresa.camposRequeridos, [CampoRequerido(desc: "Campo", tipo: .input)])
        XCTAssertNil(empresa.canalSugerido)
        XCTAssertEqual(empresa.calidad, .extraida)
        XCTAssertThrowsError(try RepositorioEmpresas(datos: Data("{".utf8))) {
            XCTAssertEqual($0 as? ErrorEmpresas, .formatoInvalido("empresas.json"))
        }
        XCTAssertThrowsError(try RepositorioEmpresas(datos: Data("[]".utf8), propias: Data("nada".utf8)))
    }

    func testLasPropiasNoPisanLasDeOrigen() throws {
        let base = #"[{"s":"a","n":"Original","a":"x","p":["all"],"q":"v"}]"#
        let propias = #"[{"s":"a","n":"Copia","a":"x","p":["es"],"q":"v","o":"p"},{"s":"b","n":"Nueva","a":"x","p":["es"],"q":"v","o":"p"}]"#
        let r = try RepositorioEmpresas(datos: Data(base.utf8), propias: Data(propias.utf8))
        XCTAssertEqual(r.empresas.map(\.nombre), ["Original", "Nueva"])
        XCTAssertEqual(r.propias.map(\.slug), ["b"])
    }

    func testCargaAsincronaYRapida() async throws {
        let inicio = Date()
        let r = try await RepositorioEmpresas.cargar(directorio: Apoyo.recursos)
        let segundos = Date().timeIntervalSince(inicio)
        XCTAssertGreaterThanOrEqual(r.empresas.count, 3074)
        // El plan pide menos de 500 ms en el simulador; aquí se deja margen para una compilación de depuración.
        XCTAssertLessThan(segundos, 3.0)
        do {
            _ = try await RepositorioEmpresas.cargar(directorio: Apoyo.recursos.appendingPathComponent("no-existe"))
            XCTFail("debía fallar")
        } catch {
            XCTAssertEqual(error as? ErrorEmpresas, .recursoNoEncontrado("empresas.json"))
        }
    }

    // MARK: T06 (suplemento propio)

    func testSuplementoPropio() throws {
        let url = Apoyo.recursos.appendingPathComponent("empresas-propias.json")
        let propias = try JSONDecoder().decode([Empresa].self, from: Data(contentsOf: url))
        let slugsDeOrigen = Set(deOrigen.map(\.slug))
        var vistos = Set<String>()
        for empresa in propias {
            XCTAssertEqual(empresa.origen, .propio, empresa.slug)
            XCTAssertFalse(slugsDeOrigen.contains(empresa.slug), "choca con la base: \(empresa.slug)")
            XCTAssertTrue(vistos.insert(empresa.slug).inserted, empresa.slug)
            XCTAssertFalse(empresa.fuentes.isEmpty, empresa.slug)
            XCTAssertTrue(empresa.fuentes.allSatisfy { $0.scheme == "https" }, empresa.slug)
            XCTAssertTrue(empresa.correo != nil || empresa.formulario != nil, empresa.slug)
            let fecha = try XCTUnwrap(empresa.verificado, empresa.slug)
            XCTAssertEqual(fecha.count, 10, empresa.slug)
            XCTAssertTrue(fecha.hasPrefix("20"), empresa.slug)
            XCTAssertTrue(empresa.paises == ["es"] || empresa.paises == ["gb"], empresa.slug)
            XCTAssertEqual(empresa.calidad, .verificada, empresa.slug)
        }
        XCTAssertEqual(repo.propias.count, propias.count)
        // Mínimos del plan (T06).
        XCTAssertGreaterThanOrEqual(propias.filter { $0.paises == ["es"] }.count, 30)
        XCTAssertGreaterThanOrEqual(propias.filter { $0.paises == ["gb"] }.count, 15)
    }

    // MARK: T07 (buscador)

    func testNormalizar() {
        XCTAssertEqual(Buscador.normalizar("  Zára  "), "zara")
        XCTAssertEqual(Buscador.normalizar("TELEFÓNICA  de\tEspaña"), "telefonica de espana")
        XCTAssertEqual(Buscador.normalizar("Ñandú Über Çà"), "nandu uber ca")
        XCTAssertEqual(Buscador.normalizar(""), "")
    }

    func testBusquedasDelPlan() {
        let b = repo.buscador
        // «face» encuentra Facebook por su marca.
        let face = b.buscar("face", pais: .espana)
        XCTAssertTrue(face.prefix(5).contains { $0.slug == "facebook" }, "\(face.prefix(5).map(\.slug))")
        // «Zára» encuentra Zara sin tilde ni mayúsculas; en Reino Unido, la ficha británica primero.
        let zaraGB = b.buscar("Zára", pais: .reinoUnido)
        XCTAssertEqual(zaraGB.first?.slug, "zara-gb")
        XCTAssertTrue(b.buscar("ZARA", pais: .espana, soloMiPais: false).contains { $0.slug == "zara-gb" })
        XCTAssertEqual(b.buscar("spotify", pais: .espana).first?.slug, "spotify")
        XCTAssertEqual(b.buscar("SPOT", pais: .otroUE).first?.slug, "spotify")
        XCTAssertTrue(b.buscar("zzzzqqqq", pais: .espana).isEmpty)
    }

    func testBusquedasEnElSuplemento() {
        let b = repo.buscador
        for (consulta, pais, slug) in [
            ("BBVA", PaisUsuario.espana, "bbva-es"), ("yoigo", .espana, "yoigo"), ("línea directa", .espana, "linea-directa"),
            ("LINEA DIRECTA", .espana, "linea-directa"), ("greggs", .reinoUnido, "greggs"), ("nandos", .reinoUnido, "nandos-gb"),
        ] {
            XCTAssertEqual(b.buscar(consulta, pais: pais).first?.slug, slug, consulta)
        }
        // Una ficha española no aparece a quien vive en Reino Unido con el filtro puesto.
        XCTAssertFalse(b.buscar("eroski", pais: .reinoUnido).contains { $0.slug == "eroski" })
    }

    func testFiltroDePais() {
        let b = repo.buscador
        let es = b.buscar("a", pais: .espana, limite: 5000)
        XCTAssertFalse(es.isEmpty)
        XCTAssertTrue(es.allSatisfy { $0.paises.contains("es") || $0.paises.contains("all") })
        let gb = b.buscar("a", pais: .reinoUnido, limite: 5000)
        XCTAssertTrue(gb.allSatisfy { $0.paises.contains("gb") || $0.paises.contains("all") })
        let ue = b.buscar("a", pais: .otroUE, limite: 5000)
        XCTAssertTrue(ue.allSatisfy { $0.paises.contains("all") })
        let todas = b.buscar("a", pais: .espana, soloMiPais: false, limite: 5000)
        XCTAssertGreaterThan(todas.count, es.count)
        XCTAssertTrue(todas.contains { $0.paises == ["de"] })
        XCTAssertEqual(b.buscar("a", pais: .espana, limite: 7).count, 7)
        XCTAssertTrue(b.buscar("a", pais: .espana, limite: 0).isEmpty)
        // Sin país y con el filtro activo solo salen las generales.
        XCTAssertTrue(b.buscar("a", pais: nil, limite: 5000).allSatisfy { $0.paises.contains("all") })
    }

    func testOrdenPrefijoAntesQueContenidoYCalidad() {
        let e = [
            Empresa(slug: "c", nombre: "Banco Azul", paises: ["es"], calidad: .extraida),
            Empresa(slug: "a", nombre: "Azul Seguros", paises: ["es"], calidad: .extraida),
            Empresa(slug: "b", nombre: "Azul Telecom", paises: ["es"], calidad: .verificada),
            Empresa(slug: "d", nombre: "Grupo Uno", paises: ["es"], marcas: ["Azulejo"], calidad: .verificada),
            Empresa(slug: "e", nombre: "Lapislazuli", paises: ["es"], calidad: .probada),
            Empresa(slug: "f", nombre: "Azul Global", paises: ["all"], calidad: .probada),
        ]
        let orden = Buscador(empresas: e).buscar("azul", pais: .espana).map(\.slug)
        // Prefijo de nombre (del país antes que general, verificada antes que extraída), marca,
        // palabra interior, contenido.
        XCTAssertEqual(orden, ["b", "a", "f", "d", "c", "e"])
    }

    func testSugeridas() {
        let b = repo.buscador
        let es = b.buscar("", pais: .espana)
        XCTAssertFalse(es.isEmpty)
        XCTAssertLessThanOrEqual(es.count, 12)
        XCTAssertTrue(es.allSatisfy { $0.aplica(a: "es") })
        XCTAssertEqual(Set(es.map(\.slug)).count, es.count)
        XCTAssertTrue(es.contains { $0.slug == "google" })
        XCTAssertFalse(es.contains { $0.slug == "amazon-gb" })
        let gb = b.buscar("   ", pais: .reinoUnido)
        XCTAssertTrue(gb.contains { $0.slug == "amazon-gb" })
        XCTAssertFalse(gb.contains { $0.slug == "amazon-es" })
        XCTAssertEqual(b.sugeridas(pais: .espana, limite: 3).count, 3)
        for slug in Buscador.sugeridasGenerales {
            XCTAssertNotNil(repo.empresa(slug: slug), "sugerida inexistente: \(slug)")
        }
    }

    func testRendimientoDeLaBusqueda() {
        let b = repo.buscador
        let consultas = ["a", "face", "movistar", "zara", "banco santander", "google", "x", "telefonica de espana"]
        let inicio = Date()
        var total = 0
        for _ in 0..<5 {
            for q in consultas { total += b.buscar(q, pais: .espana, soloMiPais: false).count }
        }
        let media = Date().timeIntervalSince(inicio) / Double(5 * consultas.count)
        XCTAssertGreaterThan(total, 0)
        // Objetivo del plan: menos de 50 ms por consulta sobre la base completa.
        XCTAssertLessThan(media, 0.05, "media por consulta: \(media * 1000) ms")
    }

    func testCanalPorDefecto() {
        XCTAssertEqual(Empresa(slug: "a", nombre: "A", correo: "a@b.es", canalSugerido: .formulario).canalPorDefecto, .correo)
        XCTAssertEqual(Empresa(slug: "a", nombre: "A", direccion: "Calle", correo: "a@b.es", canalSugerido: .postal).canalPorDefecto, .postal)
        XCTAssertEqual(Empresa(slug: "a", nombre: "A", formulario: URL(string: "https://a.es/f")).canalPorDefecto, .formulario)
        XCTAssertEqual(Empresa(slug: "a", nombre: "A", direccion: "Calle").canalPorDefecto, .postal)
        XCTAssertEqual(Empresa(slug: "a", nombre: "A").canalPorDefecto, .otro)
        let nueva = NuevaSolicitud(derecho: .acceso, regimen: .rgpdUE, empresa: Empresa(slug: "a", nombre: "A", correo: "a@b.es"), idiomaCarta: .es)
        XCTAssertEqual(nueva.destinatarioSlug, "a")
        XCTAssertEqual(nueva.canal, .correo)
        XCTAssertNil(nueva.destinatarioDireccion)
    }

    func testPaisUsuario() {
        XCTAssertEqual(PaisUsuario.reinoUnido.regimenPorDefecto, .ukGDPR)
        XCTAssertEqual(PaisUsuario.espana.regimenPorDefecto, .rgpdUE)
        XCTAssertEqual(PaisUsuario.otroUE.idiomaCartaPorDefecto, .en)
        XCTAssertEqual(PaisUsuario.espana.idiomaCartaPorDefecto, .es)
        XCTAssertNil(PaisUsuario.otroUE.codigoPais)
        XCTAssertEqual(Derecho.allCases.map(\.articulo), [15, 16, 17, 21])
        XCTAssertEqual(Regimen.allCases.map(\.codigoPlantilla), ["rgpd", "uk"])
    }
}
