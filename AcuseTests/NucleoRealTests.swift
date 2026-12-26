import AcuseNucleo
import XCTest
@testable import Acuse

/// La app arranca con el núcleo de verdad: paquete `AcuseNucleo`, directorio y plantillas.
final class NucleoRealTests: XCTestCase {
    /// Falla si alguien vuelve a conectar un sustituto, en pruebas o en la app instalada.
    @MainActor
    func testLaAppArrancaConElNucleoReal() {
        XCTAssertTrue(ModeloApp.deArranque(entorno: Entorno()).nucleo is NucleoReal)
        var pruebas = Entorno()
        pruebas.pruebasUI = true
        XCTAssertTrue(ModeloApp.deArranque(entorno: pruebas).nucleo is NucleoReal)
        pruebas.sembrar = true
        let sembrado = ModeloApp.deArranque(entorno: pruebas)
        XCTAssertTrue(sembrado.nucleo is NucleoReal)
        XCTAssertEqual(sembrado.solicitudes.count, 5)
        XCTAssertNil(sembrado.error)
    }

    @MainActor
    func testElBuscadorEncuentraEmpresasReales() async throws {
        let nucleo = NucleoReal(enMemoria: true)
        let spotify = await nucleo.buscarEmpresas("spotify", pais: .es, soloMiPais: true)
        XCTAssertEqual(spotify.first?.nombre, "Spotify AB")
        XCTAssertEqual(spotify.first?.correo, "privacy@spotify.com")
        XCTAssertEqual(spotify.first?.camposRequeridos, [L("datos.nombre"), L("datos.correo")])
        // Del suplemento propio, por su marca y sin tilde.
        let propia = await nucleo.buscarEmpresas("linea directa", pais: .es, soloMiPais: true)
        XCTAssertEqual(propia.first?.slug, "linea-directa")
        // El filtro de país se respeta.
        let fuera = await nucleo.buscarEmpresas("eroski", pais: .gb, soloMiPais: true)
        XCTAssertFalse(fuera.contains { $0.slug == "eroski" })
        let sinFiltro = await nucleo.buscarEmpresas("eroski", pais: .gb, soloMiPais: false)
        XCTAssertEqual(sinFiltro.first?.slug, "eroski")
        let sugeridas = await nucleo.buscarEmpresas("", pais: .es, soloMiPais: true)
        XCTAssertFalse(sugeridas.isEmpty)
        // Solo con formulario: Meta no publica correo.
        let meta = await nucleo.buscarEmpresas("facebook", pais: .es, soloMiPais: true)
        XCTAssertEqual(meta.first { $0.slug == "facebook" }?.canalSugerido, .formulario)
    }

    @MainActor
    func testLosRecursosVanEnLaApp() throws {
        let meta = try XCTUnwrap(NucleoReal(enMemoria: true).metaDirectorio())
        XCTAssertEqual(meta.total, 3074)
        XCTAssertNotNil(Bundle.main.url(forResource: "empresas-propias", withExtension: "json"))
        for tipo in TipoCarta.allCases {
            for regimen in AcuseNucleo.Regimen.allCases {
                for idioma in IdiomaCarta.allCases {
                    XCTAssertNoThrow(try Plantillas(bundle: .main).texto(tipo, regimen: regimen, idioma: idioma))
                }
            }
        }
    }

    func testLosTiposDeLaInterfazYDelPaqueteCoinciden() {
        XCTAssertEqual(Acuse.Derecho.allCases.map(\.rawValue), AcuseNucleo.Derecho.allCases.map(\.rawValue))
        XCTAssertEqual(Acuse.Regimen.allCases.map(\.rawValue), AcuseNucleo.Regimen.allCases.map(\.rawValue))
        XCTAssertEqual(Acuse.Estado.allCases.map(\.rawValue), AcuseNucleo.Estado.allCases.map(\.rawValue))
        XCTAssertEqual(Acuse.Canal.allCases.map(\.rawValue), AcuseNucleo.Canal.allCases.map(\.rawValue))
        XCTAssertEqual(Acuse.Resultado.allCases.map(\.rawValue), AcuseNucleo.Resultado.allCases.map(\.rawValue))
        XCTAssertEqual(Acuse.TipoEvento.allCases.map(\.rawValue), AcuseNucleo.TipoEvento.allCases.map(\.rawValue))
        for tipo in Acuse.TipoEvento.allCases {
            XCTAssertNotEqual(tipo.titulo, "evento.\(tipo.rawValue)", "Falta el texto del evento")
        }
    }

    /// Todo lo que guarda la interfaz sobrevive a cerrar y abrir la app.
    @MainActor
    func testPersisteYVuelveIgual() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("acuse-\(UUID().uuidString)").appendingPathComponent("almacen.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let hoy = try XCTUnwrap(Entorno.fecha("2026-01-15"))
        let nucleo = NucleoReal(enMemoria: false, url: url)
        var s = try nucleo.crearBorrador(derecho: .oposicion, regimen: .ukGDPR, hoy: hoy)
        s.destinatarioNombre = "Empresa de Prueba"
        s.destinatarioFormulario = URL(string: "https://example.com/privacidad")
        s.idiomaCarta = "en"
        s.remitente = FichaPerfil(nombre: "Ana Ejemplo")
        try nucleo.guardar(s)
        try nucleo.marcarEnviada(id: s.id, fecha: hoy)
        try nucleo.anotarRespuesta(id: s.id, tipo: .pidenAclaracion, fecha: hoy, nota: "Qué datos")
        XCTAssertEqual(NucleoReal(enMemoria: false, url: url).solicitudes(), nucleo.solicitudes())
        XCTAssertEqual(nucleo.solicitudes().first?.remitente?.nombre, "Ana Ejemplo")
    }

    /// Un registro ilegible no se pisa ni se da por vacío en silencio; «Borrar todo» lo resuelve.
    @MainActor
    func testRegistroDanado() throws {
        let carpeta = FileManager.default.temporaryDirectory.appendingPathComponent("acuse-\(UUID().uuidString)")
        let url = carpeta.appendingPathComponent("almacen.json")
        defer { try? FileManager.default.removeItem(at: carpeta) }
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        try Data("roto".utf8).write(to: url)
        let nucleo = NucleoReal(enMemoria: false, url: url)
        XCTAssertFalse(nucleo.almacenDisponible)
        let app = ModeloApp(entorno: Entorno(), nucleo: nucleo, avisos: AvisosSimulados(), preferencias: nil)
        XCTAssertNotNil(app.error)
        XCTAssertThrowsError(try nucleo.crearBorrador(derecho: .acceso, regimen: .rgpdUE, hoy: Date()))
        XCTAssertEqual(try Data(contentsOf: url), Data("roto".utf8))
        app.borrarTodo()
        XCTAssertNil(app.error)
        XCTAssertNoThrow(try nucleo.crearBorrador(derecho: .acceso, regimen: .rgpdUE, hoy: Date()))
    }

    /// Un borrador con empresa del directorio conserva su formulario al retomarlo.
    @MainActor
    func testRetomarUnBorradorConservaLaEmpresa() async throws {
        var entorno = Entorno()
        entorno.saltarBienvenida = true
        let nucleo = NucleoReal(enMemoria: true)
        let app = ModeloApp(entorno: entorno, nucleo: nucleo, avisos: AvisosSimulados(), preferencias: nil)
        let encontradas = await nucleo.buscarEmpresas("facebook", pais: .es, soloMiPais: true)
        let m = ModeloNueva(regimen: .rgpdUE, idioma: "es", perfil: nil, borrador: nil)
        m.derecho = .acceso
        m.elegir(try XCTUnwrap(encontradas.first { $0.slug == "facebook" }))
        m.remitente.nombre = "Ana Ejemplo"
        m.redactar(con: app)
        XCTAssertNil(m.error)
        let borrador = try XCTUnwrap(m.guardarBorrador(en: app))
        XCTAssertEqual(borrador.canal, .formulario)
        let retomado = ModeloNueva(regimen: .rgpdUE, idioma: "es", perfil: nil, borrador: borrador)
        XCTAssertFalse(retomado.manual)
        XCTAssertEqual(retomado.formulario, m.formulario)
        XCTAssertEqual(retomado.remitente.nombre, "Ana Ejemplo")
        XCTAssertTrue(retomado.destinatarioValido)
    }
}
