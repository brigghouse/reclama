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

struct PantallaAjustes: View {
    @Environment(ModeloApp.self) private var app
    @Environment(\.openURL) private var abrirURL

    @State private var perfil: FichaPerfil?
    @State private var editandoPerfil = false
    @State private var borrandoTodo = false
    @State private var enCopia = true
    @State private var eligiendoCopia = false
    @State private var copiaElegida: FicheroElegido?
    @State private var copia = EstadoCopia()

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        ScrollViewReader { lista in
            formulario
                .onChange(of: copiaElegida) { _, nueva in
                    guard let nueva else { return }
                    copia.preparar(nueva, app)
                    // La pregunta sale al final de la sección: sin subirla, «Importar» queda detrás de las pestañas.
                    Task {
                        try? await Task.sleep(for: .milliseconds(500))
                        withAnimation { lista.scrollTo(FilasCopia.pregunta, anchor: .center) }
                    }
                }
        }
    }

    private var formulario: some View {
        Form {
            misDatos
            pais
            avisos
            Section {
                Toggle(L("ajustes.copia.incluir"), isOn: Binding(
                    get: { enCopia },
                    set: { valor in
                        if !app.entorno.pruebasUI { CopiaDelSistema.fijar(incluida: valor) }
                        enCopia = app.entorno.pruebasUI ? valor : CopiaDelSistema.incluida
                    }
                ))
                .accessibilityIdentifier("ajustes.copia.incluir")
                FilasCopia(eligiendo: $eligiendoCopia, copia: copia)
            } header: {
                Encabezado(L("ajustes.copia"))
            } footer: {
                Pie(L("exportar.nota"))
            }
            acercaDe
            Section {
                Button(L("ajustes.borrarTodo"), role: .destructive) { borrandoTodo = true }
                    .foregroundStyle(Color.destructivo)
                    .accessibilityIdentifier("ajustes.borrarTodo")
                    .confirmationDialog(L("borrarTodo.pregunta"), isPresented: $borrandoTodo, titleVisibility: .visible) {
                        Button(L("ajustes.borrarTodo"), role: .destructive) { app.borrarTodo() }
                            .accessibilityIdentifier("borrarTodo.confirmar")
                        Button(L("comun.cancelar"), role: .cancel) {}
                    } message: {
                        Text(L("borrarTodo.aviso"))
                    }
            }
        }
        .accessibilityIdentifier("pantalla.ajustes")
        .selectorDeArchivos(mostrar: $eligiendoCopia, tipos: [.json]) { copiaElegida = FicheroElegido(url: $0) }
        .fileExporter(
            isPresented: $copia.exportando, document: copia.documento, contentType: .json,
            defaultFilename: app.nucleo.nombreDeCopia(fecha: app.hoy)
        ) { resultado in
            if case .success = resultado { copia.exportada(true) } else { copia.exportada(false) }
        }
        .navigationTitle(L("pestana.ajustes"))
        .navigationDestination(for: PaginaAjustes.self) { pagina in
            switch pagina {
            case .avisoLegal:
                PaginaTexto(titulo: L("ajustes.avisoLegal"), parrafos: [L("legal.p1"), L("legal.p2"), L("legal.p3")])
            case .privacidad:
                PaginaTexto(titulo: L("ajustes.privacidad"),
                            parrafos: [L("privacidad.p1"), L("privacidad.p2"), L("privacidad.p3"), L("privacidad.p4")],
                            enlace: (L("ajustes.politica"), EnlacesWeb.privacidad))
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
        .onAppear {
            perfil = app.nucleo.perfil()
            enCopia = CopiaDelSistema.incluida
        }
        .task { await app.refrescarPermisoAvisos() }
    }

    // MARK: Secciones

    private var misDatos: some View {
        Section {
            Button { editandoPerfil = true } label: {
                HStack(spacing: 14) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.largeTitle)
                        .foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        if let perfil, !perfil.vacio {
                            Text(perfil.nombre.isEmpty ? L("ajustes.misDatos") : perfil.nombre)
                                .font(.headline)
                                .foregroundStyle(Color.primary)
                            if !perfil.correo.isEmpty {
                                Text(perfil.correo).font(.subheadline).foregroundStyle(Color.secundario)
                            }
                        } else {
                            Text(L("ajustes.misDatos")).font(.headline).foregroundStyle(Color.primary)
                            Text(L("ajustes.misDatos.vacio")).font(.subheadline).foregroundStyle(Color.secundario)
                        }
                    }
                    .multilineTextAlignment(.leading)
                }
                .padding(.vertical, 4)
            }
            .accessibilityIdentifier("ajustes.perfil.editar")
        } footer: {
            Pie(L("ajustes.misDatos.texto"))
        }
    }

    private var pais: some View {
        Section {
            Picker(L("ajustes.pais"), selection: Binding(get: { app.pais ?? .es }, set: { app.fijarPais($0) })) {
                ForEach(Pais.allCases) { Text($0.nombre).tag($0) }
            }
            .tint(Color.secundario)
            .accessibilityIdentifier("ajustes.pais")
        } footer: {
            Pie(L("ajustes.pais.norma", app.regimenPorDefecto.nombre))
        }
    }

    private var avisos: some View {
        Section {
            Toggle(L("ajustes.avisos.conNombre"), isOn: Binding(
                get: { app.avisosConNombre }, set: { app.fijarAvisosConNombre($0) }
            ))
            .accessibilityIdentifier("ajustes.avisos.conNombre")
            if app.permisoAvisos == .denegado {
                Button(L("avisos.abrirAjustes")) {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { abrirURL(url) }
                }
                .accessibilityIdentifier("ajustes.abrirAjustes")
            }
        } header: {
            Encabezado(L("ajustes.avisos"))
        } footer: {
            if app.permisoAvisos == .denegado { Pie(L("avisos.denegado")) }
        }
    }

    private var acercaDe: some View {
        Section {
            enlace(L("ajustes.privacidad"), .privacidad)
            enlace(L("ajustes.avisoLegal"), .avisoLegal)
            enlace(L("ajustes.licencias"), .licencias)
            // Se abre en Safari: la app no carga nada de internet por su cuenta.
            Link(L("ajustes.soporte"), destination: EnlacesWeb.soporte)
                .accessibilityHint(L("guias.fuente.pista"))
                .accessibilityIdentifier("ajustes.soporte")
        } header: {
            Encabezado(L("ajustes.acercaDe"))
        } footer: {
            Pie(app.nucleo.metaDirectorio().map { L("ajustes.versiones", version, $0.fecha) } ?? L("ajustes.version", version))
        }
    }

    private func enlace(_ titulo: String, _ pagina: PaginaAjustes) -> some View {
        NavigationLink(titulo, value: pagina).accessibilityIdentifier("ajustes.\(pagina.rawValue)")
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
    var enlace: (titulo: String, url: URL)?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(parrafos.enumerated()), id: \.offset) { _, parrafo in Text(parrafo) }
                if let enlace {
                    Link(enlace.titulo, destination: enlace.url)
                        .frame(minHeight: 44)
                        .accessibilityHint(L("guias.fuente.pista"))
                        .accessibilityIdentifier("ajustes.politica")
                }
            }
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .accessibilityIdentifier("pantalla.texto")
        .navigationTitle(titulo)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// «Mis datos»: lo que se precarga al firmar una solicitud.
struct EditorPerfil: View {
    @Environment(\.dismiss) private var cerrar
    @State private var perfil: FichaPerfil
    private let habia: Bool
    let guardar: (FichaPerfil) -> Void

    init(inicial: FichaPerfil, guardar: @escaping (FichaPerfil) -> Void) {
        _perfil = State(initialValue: inicial)
        habia = !inicial.vacio
        self.guardar = guardar
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Campo(nombre: L("datos.nombre.corto"), accesible: L("datos.nombre"), sugerencia: L("datos.nombre"),
                          texto: $perfil.nombre, id: "perfil.nombre", contenido: .name, mayusculas: .words)
                    Campo(nombre: L("datos.correo.corto"), accesible: L("datos.correo"), sugerencia: L("datos.opcional"),
                          texto: $perfil.correo, id: "perfil.correo", teclado: .emailAddress,
                          contenido: .emailAddress, mayusculas: .never)
                    Campo(nombre: L("datos.direccion.corto"), accesible: L("datos.direccion"), sugerencia: L("datos.opcional"),
                          texto: $perfil.direccion, id: "perfil.direccion", varias: true, contenido: .fullStreetAddress)
                }
                if habia {
                    Section {
                        Button(L("ajustes.misDatos.borrar"), role: .destructive) { guardar(FichaPerfil()) }
                            .foregroundStyle(Color.destructivo)
                            .accessibilityIdentifier("ajustes.perfil.borrar")
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(L("ajustes.misDatos"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("comun.cancelar")) { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("comun.guardar")) { guardar(perfil) }.accessibilityIdentifier("perfil.guardar")
                }
            }
        }
    }
}
