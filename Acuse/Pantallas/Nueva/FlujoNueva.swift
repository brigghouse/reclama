import SwiftUI

/// Hoja a pantalla completa «Nueva solicitud»: P2 derecho → P3 destinatario → P4 datos → P5 carta.
struct FlujoNueva: View {
    @Environment(ModeloApp.self) private var app
    @Environment(\.dismiss) private var cerrar
    let borrador: FichaSolicitud?

    @State private var modelo: ModeloNueva?
    @State private var ruta: [PasoNueva] = []
    @State private var preguntarBorrador = false

    var body: some View {
        NavigationStack(path: $ruta) {
            Group {
                if let modelo {
                    PasoDerecho(modelo: modelo, ruta: $ruta)
                        .navigationDestination(for: PasoNueva.self) { paso in
                            Group {
                                switch paso {
                                case .derecho: PasoDerecho(modelo: modelo, ruta: $ruta)
                                case .destinatario: PasoDestinatario(modelo: modelo, ruta: $ruta)
                                case .datos: PasoDatos(modelo: modelo, ruta: $ruta)
                                case .carta: PasoCarta(modelo: modelo, alTerminar: { cerrar() })
                                }
                            }
                            .toolbar {
                                ToolbarItem(placement: .topBarTrailing) {
                                    BotonTexto(L("comun.cancelar"), id: "nueva.cancelar", enBarra: true) { cancelar() }
                                }
                            }
                        }
                } else {
                    Color.papel.ignoresSafeArea()
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    BotonTexto(L("comun.cancelar"), id: "nueva.cancelar", enBarra: true) { cancelar() }
                }
            }
        }
        .tint(Color.tinta)
        .onAppear {
            guard modelo == nil else { return }
            let nuevo = ModeloNueva(
                regimen: app.regimenPorDefecto, idioma: app.idiomaCartaPorDefecto,
                perfil: app.nucleo.perfil(), borrador: borrador
            )
            modelo = nuevo
            if let borrador, !borrador.cuerpo.isEmpty {
                ruta = [.destinatario, .datos, .carta]
            }
        }
        .confirmationDialog(L("nueva.cancelar.pregunta"), isPresented: $preguntarBorrador, titleVisibility: .visible) {
            Button(L("nueva.cancelar.guardar")) {
                modelo?.guardarBorrador(en: app)
                cerrar()
            }
            Button(L("nueva.cancelar.descartar"), role: .destructive) {
                if let borrador {
                    app.cambiar { try $0.guardar(borrador) } // como estaba antes de abrirlo
                } else if let id = modelo?.borrador?.id {
                    app.cambiar { try $0.eliminar(id: id) }
                }
                cerrar()
            }
            Button(L("nueva.cancelar.seguir"), role: .cancel) {}
        }
    }

    private func cancelar() {
        if let modelo, modelo.hayDatos, !modelo.terminada {
            preguntarBorrador = true
        } else {
            cerrar()
        }
    }
}

// MARK: - P2 Derecho

struct PasoDerecho: View {
    @Bindable var modelo: ModeloNueva
    @Binding var ruta: [PasoNueva]

    var body: some View {
        Lienzo(id: "nueva.paso.derecho") {
            Paginador(paso: 1, total: 4, nombre: PasoNueva.derecho.nombre).padding(.top, 8)
            Text(L("nueva.derecho.titular"))
                .texto(.titular, .tinta)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 12)
            Filete(fuerte: true)
            ForEach(Derecho.allCases) { derecho in
                FilaOpcion(
                    elegida: modelo.derecho == derecho, altoMinimo: 88,
                    id: "nueva.derecho.\(derecho.rawValue)", accion: { modelo.derecho = derecho }
                ) {
                    HStack(alignment: .top, spacing: 12) {
                        CuadroArticulo(texto: String(derecho.articulo))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(derecho.titulo).texto(.subtitulo, .tinta)
                            Text(derecho.frase).texto(.cuerpo, .tinta2)
                            Text(L("solicitud.derecho", derecho.nombre, derecho.articulo))
                                .texto(.etiqueta, .tinta2)
                        }
                        .multilineTextAlignment(.leading)
                    }
                }
            }
            Rotulo(L("nueva.norma"))
            Segmentos(
                opciones: [
                    (Regimen.rgpdUE, L("regimen.rgpd.corto"), "nueva.regimen.rgpdUE"),
                    (Regimen.ukGDPR, L("regimen.uk.corto"), "nueva.regimen.ukGDPR"),
                ],
                seleccion: $modelo.regimen
            )
            .padding(.top, 8)
            Text(modelo.regimen == .rgpdUE ? L("nueva.norma.rgpd") : L("nueva.norma.uk"))
                .texto(.nota).tintaDeAyuda()
                .padding(.top, 8)
        }
        .tituloDeBarra(L("nueva.titulo"))
        .safeAreaInset(edge: .bottom) {
            BarraInferior {
                BotonPrincipal(L("comun.continuar"), id: "nueva.continuar") { ruta.append(.destinatario) }
                    .disabled(modelo.derecho == nil)
            }
        }
    }
}

// MARK: - P3 Destinatario

struct PasoDestinatario: View {
    @Environment(ModeloApp.self) private var app
    @Environment(\.dynamicTypeSize) private var tamanoTipo
    @Bindable var modelo: ModeloNueva
    @Binding var ruta: [PasoNueva]

    var body: some View {
        Lienzo(id: "nueva.paso.destinatario") {
            Paginador(paso: 2, total: 4, nombre: PasoNueva.destinatario.nombre).padding(.top, 8)
            Text(L("nueva.destinatario.titular"))
                .texto(.titular, .tinta)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 12)
            Campo(
                rotulo: L("nueva.buscador"), texto: $modelo.consulta, id: "nueva.buscador",
                mayusculas: .never, simbolo: "magnifyingglass"
            )
            FilaConmutador(titulo: L("nueva.soloMiPais"), activo: $modelo.soloMiPais, id: "nueva.soloMiPais")
            Filete(fuerte: true)
            resultados
            BotonSecundario(L("nueva.destinatarioManual"), id: "nueva.destinatarioManual") {
                modelo.abrirManual()
            }
            .padding(.top, 16)
            if modelo.manual {
                VStack(alignment: .leading, spacing: 16) {
                    Campo(rotulo: L("nueva.manual.nombre"), texto: $modelo.manualNombre,
                          id: "nueva.manual.nombre", contenido: .organizationName, mayusculas: .words)
                    Campo(rotulo: L("nueva.manual.correo"), texto: $modelo.manualCorreo,
                          id: "nueva.manual.correo", error: modelo.errorCorreoManual,
                          teclado: .emailAddress, mayusculas: .never)
                    Campo(rotulo: L("nueva.manual.direccion"), texto: $modelo.manualDireccion,
                          id: "nueva.manual.direccion", multilinea: true,
                          ayuda: L("nueva.manual.ayuda"))
                }
                .padding(.top, 16)
            }
            if let empresa = modelo.empresa, !modelo.manual {
                if empresa.necesitaID {
                    Aviso(L("nueva.empresa.pideID")).padding(.top, 16)
                }
                if !empresa.camposRequeridos.isEmpty {
                    Aviso(L("nueva.empresa.pideCampos", empresa.camposRequeridos.joined(separator: ", ")))
                        .padding(.top, 8)
                }
            }
            if modelo.destinatarioValido {
                Text(L("nueva.destinatario.comprueba"))
                    .texto(.nota).tintaDeAyuda()
                    .padding(.top, 12)
            }
        }
        .tituloDeBarra(L("paso.destinatario"))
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
        .safeAreaInset(edge: .bottom) {
            BarraInferior {
                // La elegida puede no estar ya en la lista si se ha cambiado la búsqueda.
                if modelo.destinatarioValido {
                    DestinoElegido(modelo: modelo).accessibilityIdentifier("nueva.elegida")
                }
                BotonPrincipal(L("comun.continuar"), id: "nueva.continuar") { ruta.append(.datos) }
                    .disabled(!modelo.destinatarioValido)
            }
        }
    }

    private var disposicionDeFila: AnyLayout {
        tamanoTipo.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
    }

    @ViewBuilder private var resultados: some View {
        if modelo.cargando {
            Text(L("nueva.cargando")).texto(.etiqueta, .tinta2).padding(.top, 16)
            ForEach(0..<3, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 8) {
                    Rectangle().fill(Color.hundido).frame(width: 180, height: 20)
                    Rectangle().fill(Color.hundido).frame(width: 120, height: 14)
                }
                .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                .accessibilityHidden(true)
                Filete()
            }
        } else if modelo.resultados.isEmpty {
            Text(L("nueva.sinResultados"))
                .texto(.cuerpo, .tinta)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
                .accessibilityIdentifier("nueva.sinResultados")
        } else {
            ForEach(modelo.resultados) { empresa in
                FilaOpcion(
                    elegida: !modelo.manual && modelo.empresa?.slug == empresa.slug, altoMinimo: 64,
                    id: "nueva.empresa.\(empresa.slug)", accion: {
                        modelo.elegir(empresa)
                        // Sin esto el teclado se queda abierto y tapa «Continuar».
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                ) {
                    disposicionDeFila {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(empresa.nombre).texto(.subtitulo, .tinta)
                            if !empresa.marcas.isEmpty {
                                Text(empresa.marcas.joined(separator: ", "))
                                    .texto(.cuerpo, .tinta2)
                                    .lineLimit(1)
                            }
                        }
                        .multilineTextAlignment(.leading)
                        if !tamanoTipo.isAccessibilitySize { Spacer(minLength: 0) }
                        Text(empresa.canalSugerido.nombre).texto(.etiqueta, .tinta2)
                    }
                }
            }
        }
    }
}

// MARK: - P4 Tus datos

struct PasoDatos: View {
    @Bindable var modelo: ModeloNueva
    @Binding var ruta: [PasoNueva]

    var body: some View {
        Lienzo(id: "nueva.paso.datos") {
            Paginador(paso: 3, total: 4, nombre: PasoNueva.datos.nombre).padding(.top, 8)
            Text(L("nueva.datos.titular"))
                .texto(.titular, .tinta)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 12)
            VStack(alignment: .leading, spacing: 16) {
                Campo(rotulo: L("datos.nombre"), texto: $modelo.remitente.nombre, id: "nueva.datos.nombre",
                      contenido: .name, mayusculas: .words)
                Campo(rotulo: L("datos.correo"), texto: $modelo.remitente.correo, id: "nueva.datos.correo",
                      teclado: .emailAddress, contenido: .emailAddress, mayusculas: .never)
                Campo(rotulo: L("datos.direccion"), texto: $modelo.remitente.direccion,
                      id: "nueva.datos.direccion", multilinea: true, contenido: .fullStreetAddress)
                Campo(rotulo: L("datos.otros"), texto: $modelo.remitente.otrosDatos, id: "nueva.datos.otros",
                      multilinea: true, ayuda: L("datos.otros.ayuda"))
            }
            delDerecho
            Casilla(titulo: L("nueva.datos.recordar"), marcada: $modelo.recordar, id: "nueva.datos.recordar")
                .padding(.top, 16)
            Aviso(L("nueva.datos.dni")).padding(.top, 16)
        }
        .tituloDeBarra(L("paso.datos"))
        .safeAreaInset(edge: .bottom) {
            BarraInferior {
                BotonPrincipal(L("comun.continuar"), id: "nueva.continuar") {
                    modelo.pendienteDeRedactar = true
                    ruta.append(.carta)
                }
                .disabled(!modelo.datosValidos)
            }
        }
    }

    @ViewBuilder private var delDerecho: some View {
        switch modelo.derecho {
        case .rectificacion:
            Rotulo(L("nueva.datos.corregir"))
            VStack(alignment: .leading, spacing: 16) {
                Campo(rotulo: L("nueva.datos.incorrecto"), texto: $modelo.datoIncorrecto,
                      id: "nueva.datos.incorrecto", multilinea: true)
                Campo(rotulo: L("nueva.datos.correcto"), texto: $modelo.datoCorrecto,
                      id: "nueva.datos.correcto", multilinea: true)
            }
            .padding(.top, 8)
        case .supresion:
            Rotulo(L("nueva.datos.borrar"))
            FilaOpcion(elegida: modelo.suprimirTodo, altoMinimo: 56, id: "nueva.datos.suprimirTodo",
                       accion: { modelo.suprimirTodo = true }) {
                Text(L("nueva.datos.borrar.todo")).texto(.cuerpo, .tinta)
            }
            FilaOpcion(elegida: !modelo.suprimirTodo, altoMinimo: 56, id: "nueva.datos.suprimirParte",
                       accion: { modelo.suprimirTodo = false }) {
                Text(L("nueva.datos.borrar.parte")).texto(.cuerpo, .tinta)
            }
            if !modelo.suprimirTodo {
                Campo(rotulo: L("nueva.datos.borrar.lista"), texto: $modelo.datosASuprimir,
                      id: "nueva.datos.aSuprimir", multilinea: true)
                    .padding(.top, 12)
            }
        case .oposicion:
            Rotulo(L("nueva.datos.oponer"))
            FilaOpcion(elegida: modelo.publicidadDirecta, altoMinimo: 56, id: "nueva.datos.publicidad",
                       accion: { modelo.publicidadDirecta = true }) {
                Text(L("nueva.datos.oponer.publicidad")).texto(.cuerpo, .tinta)
            }
            FilaOpcion(elegida: !modelo.publicidadDirecta, altoMinimo: 56, id: "nueva.datos.otroTratamiento",
                       accion: { modelo.publicidadDirecta = false }) {
                Text(L("nueva.datos.oponer.otro")).texto(.cuerpo, .tinta)
            }
            if !modelo.publicidadDirecta {
                Campo(rotulo: L("nueva.datos.motivo"), texto: $modelo.motivo,
                      id: "nueva.datos.motivo", multilinea: true)
                    .padding(.top, 12)
            }
        default:
            EmptyView()
        }
    }
}

/// A quién y adónde va la carta. El nombre se recorta antes que la dirección, que es lo que hay
/// que comprobar.
struct DestinoElegido: View {
    let modelo: ModeloNueva

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(L("nueva.carta.para", modelo.destinatarioNombre))
                .texto(.nota, .tinta)
                .lineLimit(1)
            Text(verbatim: modelo.destinoVisible)
                .texto(.dato, .tinta)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
