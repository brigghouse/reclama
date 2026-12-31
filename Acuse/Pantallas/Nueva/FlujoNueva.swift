import SwiftUI

/// «Nueva solicitud»: un formulario y la carta. Nada más.
struct FlujoNueva: View {
    @Environment(ModeloApp.self) private var app
    @Environment(\.dismiss) private var cerrar
    let borrador: FichaSolicitud?

    @State private var modelo: ModeloNueva?
    @State private var ruta: [RutaNueva] = []
    @State private var preguntarBorrador = false

    var body: some View {
        NavigationStack(path: $ruta) {
            Group {
                if let modelo {
                    FormularioNueva(modelo: modelo, ruta: $ruta)
                        .navigationDestination(for: RutaNueva.self) { destino in
                            switch destino {
                            case .empresas: PantallaEmpresas(modelo: modelo, ruta: $ruta)
                            case .manual: PantallaManual(modelo: modelo, ruta: $ruta)
                            case .carta: PasoCarta(modelo: modelo, alTerminar: { cerrar() })
                            }
                        }
                } else {
                    Color(.systemGroupedBackground).ignoresSafeArea()
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("comun.cancelar")) { cancelar() }
                        .accessibilityIdentifier("nueva.cancelar")
                        .confirmationDialog(L("nueva.cancelar.pregunta"), isPresented: $preguntarBorrador,
                                            titleVisibility: .visible) {
                            Button(L("nueva.cancelar.guardar")) {
                                modelo?.guardarBorrador(en: app)
                                cerrar()
                            }
                            Button(L("nueva.cancelar.descartar"), role: .destructive) { descartar() }
                            Button(L("nueva.cancelar.seguir"), role: .cancel) {}
                        }
                }
            }
        }
        .interactiveDismissDisabled(modelo.map { $0.hayDatos && !$0.terminada } ?? false)
        .onAppear {
            guard modelo == nil else { return }
            modelo = ModeloNueva(
                regimen: app.regimenPorDefecto, idioma: app.idiomaCartaPorDefecto,
                perfil: app.nucleo.perfil(), borrador: borrador
            )
            if let borrador, !borrador.cuerpo.isEmpty { ruta = [.carta] }
        }
    }

    private func cancelar() {
        if let modelo, modelo.hayDatos, !modelo.terminada {
            preguntarBorrador = true
        } else {
            cerrar()
        }
    }

    private func descartar() {
        if let borrador {
            app.cambiar { try $0.guardar(borrador) } // como estaba antes de abrirlo
        } else if let id = modelo?.borrador?.id {
            app.cambiar { try $0.eliminar(id: id) }
        }
        cerrar()
    }
}

// MARK: - Formulario

/// A quién, qué y quién firma. Lo que tiene un valor razonable ya viene puesto.
struct FormularioNueva: View {
    @Bindable var modelo: ModeloNueva
    @Binding var ruta: [RutaNueva]
    @State private var masDatos = false

    var body: some View {
        Form {
            empresa
            Section {
                ForEach(Derecho.allCases) { derecho in
                    FilaMarcable(
                        titulo: derecho.titulo, detalle: L("nueva.derecho.detalle", derecho.nombre, derecho.articulo),
                        marcada: modelo.derecho == derecho, id: "nueva.derecho.\(derecho.rawValue)"
                    ) { modelo.derecho = derecho }
                }
            } header: {
                Encabezado(L("nueva.derecho.titular"))
            } footer: {
                if let derecho = modelo.derecho { Pie(derecho.frase) }
            }
            delDerecho
            firma
            Section {
                Picker(L("nueva.norma"), selection: $modelo.regimen) {
                    ForEach(Regimen.allCases, id: \.self) { Text($0.nombre).tag($0) }
                }
                .tint(Color.secundario)
                .accessibilityIdentifier("nueva.regimen")
                Picker(L("nueva.carta.idioma"), selection: $modelo.idioma) {
                    Text(L("idioma.es")).tag("es")
                    Text(L("idioma.en")).tag("en")
                }
                .tint(Color.secundario)
                .accessibilityIdentifier("nueva.idioma")
            } footer: {
                Pie(modelo.regimen == .rgpdUE ? L("nueva.norma.rgpd") : L("nueva.norma.uk"))
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .accessibilityIdentifier("nueva.formulario")
        .navigationTitle(L("nueva.titulo"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L("comun.siguiente")) {
                    modelo.pendienteDeRedactar = true
                    ruta.append(.carta)
                }
                .disabled(!modelo.puedeContinuar)
                .accessibilityIdentifier("nueva.continuar")
            }
        }
        .onAppear { masDatos = !modelo.remitente.direccion.isEmpty || !modelo.remitente.otrosDatos.isEmpty }
    }

    private var empresa: some View {
        Section {
            NavigationLink(value: RutaNueva.empresas) {
                if modelo.destinatarioValido {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(modelo.destinatarioNombre).font(.headline)
                        Text(verbatim: modelo.destinoVisible)
                            .font(.subheadline)
                            .foregroundStyle(Color.secundario)
                    }
                } else {
                    Label(L("nueva.elegirEmpresa"), systemImage: "building.2")
                }
            }
            .accessibilityIdentifier("nueva.elegida")
        } footer: {
            if modelo.destinatarioValido {
                VStack(alignment: .leading, spacing: 6) {
                    Pie(L("nueva.destinatario.comprueba"))
                    if !modelo.manual, let empresa = modelo.empresa {
                        if empresa.necesitaID { Pie(L("nueva.empresa.pideID")) }
                        if !empresa.camposRequeridos.isEmpty {
                            Pie(L("nueva.empresa.pideCampos", empresa.camposRequeridos.joined(separator: ", ")))
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private var delDerecho: some View {
        switch modelo.derecho {
        case .rectificacion:
            Section {
                Campo(nombre: L("nueva.datos.dice"), accesible: L("nueva.datos.incorrecto"),
                      sugerencia: L("nueva.datos.incorrecto"), texto: $modelo.datoIncorrecto,
                      id: "nueva.datos.incorrecto", varias: true)
                Campo(nombre: L("nueva.datos.debeDecir"), accesible: L("nueva.datos.correcto"),
                      sugerencia: L("nueva.datos.correcto"), texto: $modelo.datoCorrecto,
                      id: "nueva.datos.correcto", varias: true)
            } header: {
                Encabezado(L("nueva.datos.corregir"))
            } footer: {
                // LOPDGDD, artículo 14.
                if modelo.regimen == .rgpdUE { Pie(L("nueva.datos.corregir.pie")) }
            }
        case .supresion:
            Section {
                FilaMarcable(titulo: L("nueva.datos.borrar.todo"), marcada: modelo.suprimirTodo,
                             id: "nueva.datos.suprimirTodo") { modelo.suprimirTodo = true }
                FilaMarcable(titulo: L("nueva.datos.borrar.parte"), marcada: !modelo.suprimirTodo,
                             id: "nueva.datos.suprimirParte") { modelo.suprimirTodo = false }
                if !modelo.suprimirTodo {
                    abierto(L("nueva.datos.borrar.lista"), $modelo.datosASuprimir, "nueva.datos.aSuprimir")
                }
            } header: {
                Encabezado(L("nueva.datos.borrar"))
            }
        case .oposicion:
            Section {
                FilaMarcable(titulo: L("nueva.datos.oponer.publicidad"), marcada: modelo.publicidadDirecta,
                             id: "nueva.datos.publicidad") { modelo.publicidadDirecta = true }
                FilaMarcable(titulo: L("nueva.datos.oponer.otro"), marcada: !modelo.publicidadDirecta,
                             id: "nueva.datos.otroTratamiento") { modelo.publicidadDirecta = false }
                if !modelo.publicidadDirecta {
                    abierto(L("nueva.datos.motivo"), $modelo.motivo, "nueva.datos.motivo")
                }
            } header: {
                Encabezado(L("nueva.datos.oponer"))
            } footer: {
                if !modelo.publicidadDirecta { Pie(L("nueva.datos.motivo.pie")) }
            }
        default:
            EmptyView()
        }
    }

    private func abierto(_ nombre: String, _ texto: Binding<String>, _ id: String) -> some View {
        TextField(nombre, text: texto, prompt: Text(nombre).foregroundStyle(Color.secundario), axis: .vertical)
            .lineLimit(2...)
            .accessibilityLabel(nombre)
            .accessibilityIdentifier(id)
    }

    private var firma: some View {
        Section {
            Campo(nombre: L("datos.nombre.corto"), accesible: L("datos.nombre"), sugerencia: L("datos.nombre"),
                  texto: $modelo.remitente.nombre, id: "nueva.datos.nombre", contenido: .name, mayusculas: .words)
            Campo(nombre: L("datos.correo.corto"), accesible: L("datos.correo"), sugerencia: L("datos.opcional"),
                  texto: $modelo.remitente.correo, id: "nueva.datos.correo", teclado: .emailAddress,
                  contenido: .emailAddress, mayusculas: .never)
            if masDatos {
                Campo(nombre: L("datos.direccion.corto"), accesible: L("datos.direccion"), sugerencia: L("datos.opcional"),
                      texto: $modelo.remitente.direccion, id: "nueva.datos.direccion", varias: true,
                      contenido: .fullStreetAddress)
                Campo(nombre: L("datos.otros.corto"), accesible: L("datos.otros"), sugerencia: L("datos.otros.ayuda"),
                      texto: $modelo.remitente.otrosDatos, id: "nueva.datos.otros", varias: true)
            } else {
                Button(L("nueva.datos.mas")) { withAnimation { masDatos = true } }
                    .accessibilityIdentifier("nueva.datos.mas")
            }
            Toggle(L("nueva.datos.recordar"), isOn: $modelo.recordar)
                .accessibilityIdentifier("nueva.datos.recordar")
        } header: {
            Encabezado(L("nueva.datos.titular"))
        } footer: {
            Pie(L("nueva.datos.dni"))
        }
    }
}

// MARK: - Empresa

/// El directorio, con buscador. Tocar una empresa la elige y vuelve al formulario.
struct PantallaEmpresas: View {
    @Environment(ModeloApp.self) private var app
    @Bindable var modelo: ModeloNueva
    @Binding var ruta: [RutaNueva]

    private var sinResultados: Bool { modelo.resultados.isEmpty && !modelo.cargando && !modelo.consulta.isEmpty }

    var body: some View {
        List {
            Section {
                NavigationLink(value: RutaNueva.manual) {
                    Label(L("nueva.destinatarioManual"), systemImage: "square.and.pencil")
                }
                .accessibilityIdentifier("nueva.destinatarioManual")
            } footer: {
                if sinResultados {
                    Pie(L("nueva.sinResultados")).accessibilityIdentifier("nueva.sinResultados")
                }
            }
            if modelo.cargando {
                Section {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text(L("nueva.cargando")).foregroundStyle(Color.secundario)
                    }
                }
            } else if !modelo.resultados.isEmpty {
                Section {
                    ForEach(modelo.resultados) { empresa in fila(empresa) }
                } header: {
                    if modelo.consulta.isEmpty { Encabezado(L("nueva.sugeridas")) }
                }
            }
        }
        .accessibilityIdentifier("nueva.empresas")
        .searchable(text: $modelo.consulta, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: L("nueva.buscador"))
        .searchScopes($modelo.soloMiPais, activation: .onSearchPresentation) {
            Text(L("nueva.ambito.pais")).tag(true)
            Text(L("nueva.ambito.todas")).tag(false)
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .navigationTitle(L("nueva.empresa"))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(modelo.consulta)|\(modelo.soloMiPais)") {
            let lento = Task {
                try? await Task.sleep(for: .milliseconds(300))
                if !Task.isCancelled { modelo.cargando = true }
            }
            let encontrados = await app.nucleo.buscarEmpresas(
                modelo.consulta, pais: app.pais, soloMiPais: modelo.soloMiPais
            )
            lento.cancel()
            if !Task.isCancelled {
                modelo.resultados = encontrados
                modelo.cargando = false
            }
        }
    }

    private func fila(_ empresa: FichaEmpresa) -> some View {
        let elegida = !modelo.manual && modelo.empresa?.slug == empresa.slug
        var detalles: [String] = []
        if !empresa.marcas.isEmpty { detalles.append(empresa.marcas.joined(separator: ", ")) }
        if empresa.canalSugerido != .correo { detalles.append(empresa.canalSugerido.nombre) }
        return FilaMarcable(
            titulo: empresa.nombre, detalle: detalles.isEmpty ? nil : detalles.joined(separator: ". "),
            marcada: elegida, id: "nueva.empresa.\(empresa.slug)"
        ) {
            modelo.elegir(empresa)
            ruta.removeAll()
        }
    }
}

/// Una empresa que no está en el directorio.
struct PantallaManual: View {
    @Bindable var modelo: ModeloNueva
    @Binding var ruta: [RutaNueva]
    @State private var anterior: FichaEmpresa?

    var body: some View {
        Form {
            Section {
                Campo(nombre: L("nueva.manual.nombre.corto"), accesible: L("nueva.manual.nombre"),
                      sugerencia: L("nueva.manual.nombre"), texto: $modelo.manualNombre, id: "nueva.manual.nombre",
                      contenido: .organizationName, mayusculas: .words)
                Campo(nombre: L("datos.correo.corto"), accesible: L("nueva.manual.correo"),
                      sugerencia: L("nueva.manual.correo"), texto: $modelo.manualCorreo, id: "nueva.manual.correo",
                      teclado: .emailAddress, mayusculas: .never)
                Campo(nombre: L("datos.direccion.corto"), accesible: L("nueva.manual.direccion"),
                      sugerencia: L("nueva.manual.direccion"), texto: $modelo.manualDireccion,
                      id: "nueva.manual.direccion", varias: true)
            } footer: {
                if let error = modelo.errorCorreoManual {
                    Text(error).foregroundStyle(Color.destructivo)
                } else {
                    Pie(L("nueva.manual.ayuda"))
                }
            }
        }
        .navigationTitle(L("nueva.manual.titulo"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L("comun.hecho")) { ruta.removeAll() }
                    .disabled(!modelo.destinatarioValido)
                    .accessibilityIdentifier("nueva.manual.hecho")
            }
        }
        .onAppear {
            anterior = modelo.empresa
            modelo.abrirManual()
        }
        .onDisappear {
            // Volver sin rellenarlo deja la empresa que había.
            if let anterior, !modelo.destinatarioValido { modelo.elegir(anterior) }
        }
    }
}
