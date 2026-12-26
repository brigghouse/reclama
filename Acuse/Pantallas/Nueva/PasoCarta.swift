import SwiftUI
import UIKit

/// P5. Revisar la carta y entregarla al correo del usuario (o copiarla, o en PDF).
/// Acuse no envía nada: al volver pregunta «¿La has enviado?» y solo entonces la anota.
struct PasoCarta: View {
    @Environment(ModeloApp.self) private var app
    @Environment(\.dynamicTypeSize) private var tamanoTipo
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.openURL) private var abrirURL
    @Bindable var modelo: ModeloNueva
    let alTerminar: () -> Void

    @State private var componiendo = false
    @State private var sinMail = false
    @State private var preguntar = false
    @State private var correoEnviado = false
    @State private var fechaEnvio = Date()
    @State private var pdf: FicheroCompartido?
    @State private var copiada = false
    @State private var registrada: FichaSolicitud?
    @State private var selloPuesto = false

    private var grande: Bool { tamanoTipo >= .accessibility1 }

    var body: some View {
        Lienzo(id: "nueva.paso.carta") {
            Paginador(paso: 4, total: 4, nombre: PasoNueva.carta.nombre).padding(.top, 8)
            Text(L("nueva.carta.titular"))
                .texto(.titular, .tinta)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 12)
            if let error = modelo.error {
                Aviso(error, error: true).padding(.bottom, 12)
            }
            if modelo.desactualizada {
                Aviso(texto: L("nueva.carta.desactualizada"), error: true) {
                    BotonTexto(L("nueva.carta.redactarOtra"), id: "nueva.redactarOtra") {
                        modelo.redactar(con: app, forzar: true)
                    }
                    BotonTexto(L("nueva.carta.conservar"), id: "nueva.conservar") { modelo.conservarTexto() }
                }
                .padding(.bottom, 12)
            }
            Campo(rotulo: L("nueva.carta.asunto"), texto: $modelo.asunto, id: "nueva.asunto", multilinea: true)
            HStack(alignment: .center, spacing: 12) {
                Segmentos(
                    opciones: [("es", "ES", "nueva.idioma.es"), ("en", "EN", "nueva.idioma.en")],
                    seleccion: $modelo.idioma, alto: 44
                )
                .frame(width: 132)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(L("nueva.carta.idioma"))
                Spacer(minLength: 0)
                if modelo.editada {
                    BotonTexto(L("nueva.carta.restablecer"), id: "nueva.restablecer") {
                        modelo.redactar(con: app, forzar: true)
                    }
                }
            }
            .padding(.top, 16)
            .padding(.bottom, 8)
            Hoja(esquinaDoblada: true) {
                // Campo multilínea que crece con el texto: la pantalla entera se desplaza.
                TextField("", text: $modelo.cuerpo, axis: .vertical)
                    .lineLimit(14...)
                    .texto(.carta, .tinta)
                    .frame(minHeight: 420, alignment: .topLeading)
                    .accessibilityLabel(L("nueva.carta.accesible"))
                    .accessibilityIdentifier("nueva.carta")
            }
            DestinoElegido(modelo: modelo)
                .padding(.top, 8)

            if sinMail {
                Aviso(texto: L("correo.sinMail"), error: true) {
                    if mailto != nil {
                        BotonTexto(L("correo.abrirApp"), id: "nueva.mailto") { abrirMailto() }
                    }
                }
                .padding(.top, 16)
                .accessibilityIdentifier("nueva.sinMail")
            }
            if copiada {
                Aviso(L("nueva.copiada")).padding(.top, 16)
            }
            if grande && registrada == nil {
                accionesSecundarias.padding(.top, 16)
            }
        }
        .tituloDeBarra(L("paso.carta"))
        .navigationBarBackButtonHidden(registrada != nil)
        .safeAreaInset(edge: .bottom) {
            BarraInferior {
                if let registrada {
                    confirmacion(registrada)
                } else {
                    Group {
                        if !modelo.destinatarioCorreo.isEmpty {
                            BotonPrincipal(L("nueva.enviarCorreo"), id: "nueva.enviarCorreo") { enviarPorCorreo() }
                        } else if let formulario = modelo.formulario {
                            BotonPrincipal(L("nueva.abrirFormulario.largo"), id: "nueva.abrirFormulario") {
                                abrir(formulario)
                            }
                        } else {
                            BotonPrincipal(L("nueva.pdf.largo"), id: "nueva.pdf.principal") { exportarPDF() }
                        }
                    }
                    .disabled(modelo.desactualizada)
                    if !grande { accionesSecundarias }
                }
            }
        }
        .onAppear {
            fechaEnvio = app.hoy
            if modelo.pendienteDeRedactar {
                modelo.redactar(con: app)
                modelo.pendienteDeRedactar = false
            }
            modelo.guardarBorrador(en: app)
        }
        .onChange(of: modelo.idioma) { _, _ in
            // Con el teclado abierto no se verían ni el aviso ni los botones.
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            modelo.redactar(con: app)
        }
        .sheet(isPresented: $componiendo, onDismiss: { preguntar = correoEnviado }) {
            CompositorCorreo(
                para: modelo.destinatarioCorreo, asunto: modelo.asunto, cuerpo: modelo.cuerpo,
                alTerminar: { enviado in
                    // Si se cancela el correo no tiene sentido preguntar si se ha enviado.
                    correoEnviado = enviado
                    componiendo = false
                }
            )
            .ignoresSafeArea()
        }
        .sheet(item: $pdf, onDismiss: {
            PDFCarta.limpiar()
            preguntar = true
        }) { fichero in
            HojaCompartir(elementos: [fichero.url])
        }
        .sheet(isPresented: $preguntar) {
            HojaEnviada(fecha: $fechaEnvio, hoy: app.hoy, anotar: { anotar() }, todaviaNo: { preguntar = false })
                .presentationDetents([.medium, .large])
        }
    }

    private var mailto: URL? {
        Correo.mailto(para: modelo.destinatarioCorreo, asunto: modelo.asunto, cuerpo: modelo.cuerpo)
    }

    @ViewBuilder private var accionesSecundarias: some View {
        let disposicion = grande ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        disposicion {
            BotonSecundario(L("nueva.copiar"), simbolo: "doc.on.doc", id: "nueva.copiar") { copiar() }
            BotonSecundario(L("nueva.pdf"), simbolo: "arrow.down.doc", id: "nueva.pdf") { exportarPDF() }
            if let formulario = modelo.formulario, !modelo.destinatarioCorreo.isEmpty {
                BotonSecundario(L("nueva.abrirFormulario"), simbolo: "safari", id: "nueva.abrirFormulario") {
                    abrir(formulario)
                }
            }
        }
        .disabled(modelo.desactualizada)
        .opacity(modelo.desactualizada ? 0.4 : 1)
    }

    private func confirmacion(_ s: FichaSolicitud) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L("nueva.anotada", s.numeroRegistro))
                    .texto(.cuerpoFuerte, .tinta)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("nueva.anotada")
                Text(L("nueva.anotada.nota"))
                    .texto(.nota, .tinta2)
                    .fixedSize(horizontal: false, vertical: true)
                if voiceOver {
                    BotonTexto(L("comun.hecho"), id: "nueva.hecho") { alTerminar() }
                }
            }
            Spacer(minLength: 0)
            if !grande {
                SelloRegistro(numero: s.numeroRegistro, fecha: s.fechaEnvio ?? app.hoy,
                              articulo: s.derecho.articulo, lado: 96)
                    .scaleEffect(selloPuesto ? 1 : (reducirMovimiento ? 1 : 1.35))
                    .opacity(selloPuesto ? 1 : 0)
            }
        }
    }

    // MARK: Acciones

    private func abrir(_ formulario: URL) {
        modelo.canalUsado = .formulario
        modelo.guardarBorrador(en: app)
        Portapapeles.copiar(modelo.cuerpo)
        abrirURL(formulario)
        preguntar = true
    }

    private func enviarPorCorreo() {
        modelo.canalUsado = nil
        guard modelo.guardarBorrador(en: app) != nil else { return }
        copiada = false
        if app.entorno.correoSimulado {
            preguntar = true
        } else if Correo.hayMail {
            componiendo = true
        } else {
            // Sin cuenta en Mail (también en el simulador): otra app de correo o copiar.
            sinMail = true
        }
    }

    private func abrirMailto() {
        guard let mailto else { return }
        abrirURL(mailto) { aceptada in
            if aceptada { preguntar = true }
        }
    }

    private func copiar() {
        modelo.guardarBorrador(en: app)
        Portapapeles.copiar(modelo.cuerpo)
        copiada = true
        preguntar = true
    }

    private func exportarPDF() {
        guard let s = modelo.guardarBorrador(en: app) else { return }
        if let url = PDFCarta.fichero(numero: s.numeroRegistro, asunto: modelo.asunto, cuerpo: modelo.cuerpo,
                                      pieFirma: modelo.remitente.nombre) {
            pdf = FicheroCompartido(url: url)
        } else {
            modelo.error = L("nueva.pdf.error")
        }
    }

    private func anotar() {
        guard let s = modelo.marcarEnviada(en: app, fecha: fechaEnvio) else {
            preguntar = false
            return
        }
        preguntar = false
        registrada = s
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        withAnimation(reducirMovimiento ? .linear(duration: 0.2) : .easeIn(duration: 0.18)) {
            selloPuesto = true
        }
        if !voiceOver {
            Task {
                try? await Task.sleep(for: .milliseconds(1200))
                alTerminar()
            }
        }
    }
}

/// Hoja inferior «¿La has enviado?».
struct HojaEnviada: View {
    @Binding var fecha: Date
    let hoy: Date
    let anotar: () -> Void
    let todaviaNo: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(L("enviada.titulo"))
                    .texto(.titulo, .tinta)
                    .accessibilityAddTraits(.isHeader)
                Text(L("enviada.texto"))
                    .texto(.cuerpo, .tinta2)
                    .fixedSize(horizontal: false, vertical: true)
                DatePicker(selection: $fecha, in: ...hoy, displayedComponents: .date) {
                    Text(L("enviada.fecha")).texto(.cuerpo, .tinta)
                }
                .datePickerStyle(.compact)
                .accessibilityIdentifier("enviada.fecha")
                BotonPrincipal(L("enviada.si"), id: "nueva.marcarEnviada", accion: anotar)
                HStack {
                    Spacer()
                    BotonTexto(L("enviada.no"), id: "nueva.todaviaNo", accion: todaviaNo)
                    Spacer()
                }
            }
            .padding(Medida.margen)
            .padding(.top, 8)
        }
        .background(Color.papel.ignoresSafeArea())
    }
}
