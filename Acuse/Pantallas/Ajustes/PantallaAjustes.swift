import SwiftUI
import UIKit

enum PaginaAjustes: String, Hashable, Sendable {
    case avisoLegal, privacidad, licencias
}

/// Páginas públicas de la app (`docs/`, GitHub Pages).
enum EnlacesWeb {
    private static let raiz = "https://brigghouse.github.io/reclama/"
    static var privacidad: URL { URL(string: raiz + (Guias.idioma == "en" ? "privacy.html" : "privacidad.html"))! }
    static var soporte: URL { URL(string: raiz + "soporte.html" + (Guias.idioma == "en" ? "#en" : "#es"))! }
}

/// P8. Ajustes.
struct PantallaAjustes: View {
    @Environment(ModeloApp.self) private var app
    @Environment(\.openURL) private var abrirURL

    @State private var perfil: FichaPerfil?
    @State private var editandoPerfil = false
    @State private var borrandoTodo = false
    @State private var enCopia = true

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        Lienzo(id: "pantalla.ajustes", tapaBarraDeEstado: true) {
            Cabecera(rotulo: L("ajustes.rotulo", version), titulo: L("ajustes.titulo"))
            misDatos
            paisYNorma
            avisos
            copia
            Rotulo(L("ajustes.tusDatos"))
            Text(L("ajustes.tusDatos.texto"))
                .texto(.cuerpo, .tinta2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
            SeccionCopia()
            BotonTexto(L("ajustes.borrarTodo"), id: "ajustes.borrarTodo", destructivo: true) {
                borrandoTodo = true
            }
            acercaDe
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationTitle(L("ajustes.titulo"))
        .navigationDestination(for: PaginaAjustes.self) { pagina in
            switch pagina {
            case .avisoLegal:
                PaginaTexto(titulo: L("ajustes.avisoLegal"), parrafos: [L("legal.p1"), L("legal.p2"), L("legal.p3")])
            case .privacidad:
                PaginaTexto(titulo: L("ajustes.privacidad"),
                            parrafos: [L("privacidad.p1"), L("privacidad.p2"), L("privacidad.p3"), L("privacidad.p4")])
            case .licencias:
                PantallaLicencias()
            }
        }
        .sheet(isPresented: $editandoPerfil) {
            EditorPerfil(inicial: perfil ?? FichaPerfil()) { nuevo in
                app.cambiar { try $0.guardarPerfil(nuevo.vacio ? nil : nuevo) }
                perfil = app.nucleo.perfil()
                editandoPerfil = false
            }
        }
        .sheet(isPresented: $borrandoTodo) {
            HojaBorrarTodo {
                borrandoTodo = false
                app.borrarTodo()
            }
            .presentationDetents([.medium, .large])
        }
        .onAppear {
            perfil = app.nucleo.perfil()
            enCopia = CopiaDelSistema.incluida
        }
        .task { await app.refrescarPermisoAvisos() }
    }

    // MARK: Secciones

    @ViewBuilder private var misDatos: some View {
        Rotulo(L("ajustes.misDatos"), separacion: 8)
        VStack(alignment: .leading, spacing: 4) {
            if let perfil, !perfil.vacio {
                Text(perfil.nombre).texto(.cuerpoFuerte, .tinta)
                if !perfil.correo.isEmpty { Text(perfil.correo).texto(.dato, .tinta2) }
                if !perfil.direccion.isEmpty { Text(perfil.direccion).texto(.cuerpo, .tinta2) }
            } else {
                Text(L("ajustes.misDatos.vacio")).texto(.cuerpo, .tinta2)
            }
        }
        .padding(.top, 8)
        HStack(spacing: 24) {
            BotonTexto(L("comun.editar"), id: "ajustes.perfil.editar") { editandoPerfil = true }
            if let perfil, !perfil.vacio {
                BotonTexto(L("comun.borrar"), id: "ajustes.perfil.borrar", destructivo: true) {
                    app.cambiar { try $0.guardarPerfil(nil) }
                    self.perfil = nil
                }
            }
        }
    }

    @ViewBuilder private var paisYNorma: some View {
        Rotulo(L("ajustes.pais"))
        ForEach(Pais.allCases) { opcion in
            FilaOpcion(elegida: app.pais == opcion, altoMinimo: 56, id: "ajustes.pais.\(opcion.rawValue)",
                       accion: { app.fijarPais(opcion) }) {
                HStack {
                    Text(opcion.nombre).texto(.cuerpo, .tinta)
                    Spacer(minLength: 8)
                    Text(opcion.regimen.nombreCorto).texto(.dato, .tinta2)
                }
            }
        }
    }

    @ViewBuilder private var avisos: some View {
        Rotulo(L("ajustes.avisos"))
        FilaConmutador(
            titulo: L("ajustes.avisos.conNombre"),
            activo: Binding(get: { app.avisosConNombre }, set: { app.fijarAvisosConNombre($0) }),
            id: "ajustes.avisos.conNombre"
        )
        Filete()
        fila(L("ajustes.avisos.permiso"), valor: textoPermiso)
        if app.permisoAvisos == .denegado {
            Aviso(texto: L("avisos.denegado"), error: true) {
                BotonTexto(L("avisos.abrirAjustes"), id: "ajustes.abrirAjustes") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { abrirURL(url) }
                }
            }
            .padding(.top, 12)
        } else {
            Text(L("ajustes.avisos.nota")).texto(.nota, .tinta2).padding(.top, 8)
        }
    }

    private var textoPermiso: String {
        switch app.permisoAvisos {
        case .noPedido: L("ajustes.avisos.noPedido")
        case .concedido: L("ajustes.avisos.concedido")
        case .denegado: L("ajustes.avisos.denegadoCorto")
        }
    }

    @ViewBuilder private var copia: some View {
        Rotulo(L("ajustes.copia"))
        FilaConmutador(
            titulo: L("ajustes.copia.incluir"),
            activo: Binding(
                get: { enCopia },
                set: { valor in
                    if !app.entorno.pruebasUI { CopiaDelSistema.fijar(incluida: valor) }
                    enCopia = app.entorno.pruebasUI ? valor : CopiaDelSistema.incluida
                }
            ),
            id: "ajustes.copia.incluir"
        )
        Filete()
        Text(L("ajustes.copia.nota")).texto(.nota, .tinta2).padding(.top, 8)
    }

    @ViewBuilder private var acercaDe: some View {
        Rotulo(L("ajustes.acercaDe"))
        fila(L("ajustes.version"), valor: version)
        enlace(L("ajustes.avisoLegal"), .avisoLegal)
        enlace(L("ajustes.privacidad"), .privacidad)
        enlace(L("ajustes.licencias"), .licencias)
        enlaceWeb(L("ajustes.politica"), EnlacesWeb.privacidad, id: "ajustes.politica")
        enlaceWeb(L("ajustes.soporte"), EnlacesWeb.soporte, id: "ajustes.soporte")
        if let meta = app.nucleo.metaDirectorio() {
            fila(L("ajustes.base"), valor: "\(meta.fecha) · \(String(meta.commit.prefix(7)))")
        } else {
            fila(L("ajustes.base"), valor: L("ajustes.base.pendiente"))
        }
        Aviso(L("bienvenida.aviso")).padding(.top, 24)
    }

    private func fila(_ titulo: String, valor: String) -> some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Text(titulo).texto(.cuerpo, .tinta)
                    Spacer(minLength: 12)
                    Text(valor).texto(.dato, .tinta2)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo).texto(.cuerpo, .tinta)
                    Text(valor).texto(.dato, .tinta2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 8)
            .frame(minHeight: 56)
            Filete()
        }
        .accessibilityElement(children: .combine)
    }

    /// Se abre en Safari: la app no carga nada de internet por su cuenta.
    private func enlaceWeb(_ titulo: String, _ url: URL, id: String) -> some View {
        Button { abrirURL(url) } label: {
            VStack(spacing: 0) {
                HStack {
                    Text(titulo).texto(.cuerpo, .tinta).multilineTextAlignment(.leading)
                    Spacer(minLength: 12)
                    Image(systemName: "arrow.up.right")
                        .foregroundStyle(Color.azulCalco)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 8)
                .frame(minHeight: 56)
                Filete()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(EstiloFilaPulsable())
        .accessibilityHint(L("guias.fuente.pista"))
        .accessibilityAddTraits(.isLink)
        .accessibilityIdentifier(id)
    }

    private func enlace(_ titulo: String, _ pagina: PaginaAjustes) -> some View {
        NavigationLink(value: pagina) {
            VStack(spacing: 0) {
                HStack {
                    Text(titulo).texto(.cuerpo, .tinta)
                    Spacer(minLength: 12)
                    Image(systemName: "chevron.right")
                        .foregroundStyle(Color.tinta2)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 8)
                .frame(minHeight: 56)
                Filete()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(EstiloFilaPulsable())
        .accessibilityIdentifier("ajustes.\(pagina.rawValue)")
    }
}

/// Incluir o excluir los datos de Acuse de la copia de seguridad del iPhone (PLAN.md 4.4).
enum CopiaDelSistema {
    private static var carpeta: URL? {
        guard let base = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ) else { return nil }
        return base.appendingPathComponent("Acuse", isDirectory: true)
    }

    static var incluida: Bool {
        guard let carpeta = Self.carpeta, let valores = try? carpeta.resourceValues(forKeys: [.isExcludedFromBackupKey]) else {
            return true
        }
        return !(valores.isExcludedFromBackup ?? false)
    }

    static func fijar(incluida: Bool) {
        guard var carpeta = Self.carpeta else { return }
        var valores = URLResourceValues()
        valores.isExcludedFromBackup = !incluida
        try? carpeta.setResourceValues(valores)
    }
}

/// Página de texto corrido (aviso legal, privacidad).
struct PaginaTexto: View {
    let titulo: String
    let parrafos: [String]

    var body: some View {
        Lienzo(id: "pantalla.texto") {
            Cabecera(rotulo: L("ajustes.acercaDe"), titulo: titulo)
            ForEach(Array(parrafos.enumerated()), id: \.offset) { _, parrafo in
                Text(parrafo)
                    .texto(.cuerpo, .tinta)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 6)
            }
        }
        .tituloDeBarra(titulo)
    }
}

/// «Mis datos»: lo que se precarga al firmar una solicitud.
struct EditorPerfil: View {
    @State private var perfil: FichaPerfil
    let guardar: (FichaPerfil) -> Void

    init(inicial: FichaPerfil, guardar: @escaping (FichaPerfil) -> Void) {
        _perfil = State(initialValue: inicial)
        self.guardar = guardar
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(L("ajustes.misDatos.editar"))
                    .texto(.titulo, .tinta)
                    .accessibilityAddTraits(.isHeader)
                Text(L("ajustes.misDatos.texto"))
                    .texto(.cuerpo, .tinta2)
                    .fixedSize(horizontal: false, vertical: true)
                Campo(rotulo: L("datos.nombre"), texto: $perfil.nombre, id: "perfil.nombre",
                      contenido: .name, mayusculas: .words)
                Campo(rotulo: L("datos.correo"), texto: $perfil.correo, id: "perfil.correo",
                      teclado: .emailAddress, contenido: .emailAddress, mayusculas: .never)
                Campo(rotulo: L("datos.direccion"), texto: $perfil.direccion, id: "perfil.direccion",
                      multilinea: true, contenido: .fullStreetAddress)
                BotonPrincipal(L("comun.guardar"), id: "perfil.guardar") { guardar(perfil) }
            }
            .padding(Medida.margen)
            .padding(.top, 8)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.papel.ignoresSafeArea())
    }
}

/// Confirmación de «Borrar todo»: hay que escribir la palabra indicada.
struct HojaBorrarTodo: View {
    let borrar: () -> Void
    @State private var escrito = ""

    private var palabra: String { L("borrarTodo.palabra") }

    private var coincide: Bool {
        escrito.trimmingCharacters(in: .whitespaces).compare(palabra, options: [.caseInsensitive]) == .orderedSame
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(L("borrarTodo.titulo"))
                    .texto(.titulo, .tinta)
                    .accessibilityAddTraits(.isHeader)
                Aviso(L("borrarTodo.aviso"), error: true)
                Campo(rotulo: L("borrarTodo.campo", palabra), texto: $escrito, id: "borrarTodo.campo",
                      mayusculas: .characters)
                BotonPrincipal(L("borrarTodo.boton"), id: "borrarTodo.confirmar", destructivo: true, accion: borrar)
                    .disabled(!coincide)
            }
            .padding(Medida.margen)
            .padding(.top, 8)
        }
        .background(Color.papel.ignoresSafeArea())
    }
}
