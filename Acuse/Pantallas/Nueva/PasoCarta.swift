import SwiftUI
import UIKit

/// Revisar la carta y entregarla al correo del usuario (o copiarla, o en PDF).
/// Acuse no envía nada: al volver pregunta «¿La has enviado?» y solo entonces la anota.
struct PasoCarta: View {
    @Environment(ModeloApp.self) private var app
    @Environment(\.openURL) private var abrirURL
    @Bindable var modelo: ModeloNueva
    let alTerminar: () -> Void

    @State private var componiendo = false
    @State private var sinMail = false
    @State private var preguntar = false
    @State private var correoEnviado = false
    @State private var fechaEnvio = Date()
    @State private var recordar = false
    @State private var pdf: FicheroCompartido?
    @State private var copiada = false
    @FocusState private var foco: CampoCarta?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let error = modelo.error { AvisoError(error) }
                if modelo.desactualizada { desactualizada }
                EditorCarta(para: modelo.destinatarioNombre, direccion: modelo.destinoVisible,
                            asunto: $modelo.asunto, cuerpo: $modelo.cuerpo, id: "nueva", foco: $foco)
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .accessibilityIdentifier("nueva.paso.carta")
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("detalle.carta.borrador"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if foco != nil {
                    Button(L("comun.hecho")) { foco = nil }.accessibilityIdentifier("nueva.listo")
                } else {
                    menu
                }
            }
        }
        .barraInferior(visible: foco == nil) { principal.disabled(modelo.desactualizada) }
        .onAppear {
            fechaEnvio = app.hoy
            if modelo.pendienteDeRedactar {
                modelo.redactar(con: app)
                modelo.pendienteDeRedactar = false
            }
            modelo.guardarBorrador(en: app)
        }
        .sheet(isPresented: $componiendo, onDismiss: { preguntar = correoEnviado }) {
            CompositorCorreo(para: modelo.destinatarioCorreo, asunto: modelo.asunto, cuerpo: modelo.cuerpo) { enviado in
                // Si se cancela el correo no tiene sentido preguntar si se ha enviado.
                correoEnviado = enviado
                componiendo = false
            }
            .ignoresSafeArea()
        }
        .sheet(item: $pdf, onDismiss: {
            PDFCarta.limpiar()
            preguntar = true
        }) { fichero in
            HojaCompartir(elementos: [fichero.url])
        }
        .sheet(isPresented: $preguntar, onDismiss: { if modelo.terminada { alTerminar() } }) {
            HojaEnviada(fecha: $fechaEnvio, recordar: $recordar, hoy: app.hoy, anotar: anotar)
                .presentationDetents([.medium, .large])
                .presentationBackground(Color(.systemGroupedBackground))
        }
        .alert(L("correo.sinMail.titulo"), isPresented: $sinMail) {
            if let mailto {
                Button(L("correo.abrirApp")) { abrirURL(mailto) { if $0 { preguntar = true } } }
            }
            Button(L("nueva.copiar")) { alCerrarse { copiar() } }
            Button(L("comun.cancelar"), role: .cancel) {}
        }
        .alert(L("nueva.copiada.titulo"), isPresented: $copiada) {
            Button(L("comun.aceptar")) { alCerrarse { preguntar = true } }
        } message: {
            Text(L("nueva.copiada"))
        }
    }

    private var desactualizada: some View {
        VStack(alignment: .leading, spacing: 12) {
            AvisoError(L("nueva.carta.desactualizada"))
            Button(L("nueva.carta.redactarOtra")) { modelo.redactar(con: app, forzar: true) }
                .accessibilityIdentifier("nueva.redactarOtra")
            Button(L("nueva.carta.conservar")) { modelo.conservarTexto() }
                .accessibilityIdentifier("nueva.conservar")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    @ViewBuilder private var principal: some View {
        if !modelo.destinatarioCorreo.isEmpty {
            Button(action: enviarPorCorreo) { RotuloAncho(L("nueva.enviarCorreo")) }
                .accessibilityIdentifier("nueva.enviarCorreo")
        } else if let formulario = modelo.formulario {
            Button { abrir(formulario) } label: { RotuloAncho(L("nueva.abrirFormulario.largo")) }
                .accessibilityIdentifier("nueva.abrirFormulario")
        } else {
            Button(action: exportarPDF) { RotuloAncho(L("nueva.pdf.largo")) }
                .accessibilityIdentifier("nueva.pdf.principal")
        }
    }

    private var menu: some View {
        Menu {
            Group {
                Button(L("nueva.copiar"), systemImage: "doc.on.doc", action: copiar)
                Button(L("nueva.pdf"), systemImage: "square.and.arrow.up", action: exportarPDF)
                if let formulario = modelo.formulario, !modelo.destinatarioCorreo.isEmpty {
                    Button(L("nueva.abrirFormulario"), systemImage: "safari") { abrir(formulario) }
                }
            }
            .disabled(modelo.desactualizada)
            if modelo.editada {
                Button(L("nueva.carta.restablecer"), systemImage: "arrow.counterclockwise") {
                    modelo.redactar(con: app, forzar: true)
                }
            }
            Divider()
            Button(L("nueva.cancelar.guardar"), systemImage: "tray.and.arrow.down") {
                modelo.guardarBorrador(en: app)
                alTerminar()
            }
        } label: {
            Label(L("comun.mas"), systemImage: "ellipsis")
        }
        .accessibilityIdentifier("nueva.mas")
    }

    private var mailto: URL? {
        Correo.mailto(para: modelo.destinatarioCorreo, asunto: modelo.asunto, cuerpo: modelo.cuerpo)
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
        if app.entorno.correoSimulado {
            preguntar = true
        } else if Correo.hayMail {
            componiendo = true
        } else {
            // Sin cuenta en Mail (también en el simulador): otra app de correo o copiar.
            sinMail = true
        }
    }

    private func copiar() {
        modelo.guardarBorrador(en: app)
        Portapapeles.copiar(modelo.cuerpo)
        copiada = true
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
        Haptica.hecho()
        if recordar {
            Task {
                // El permiso se pide aquí, porque es ahora cuando se ha pedido un aviso.
                await app.fijarRecordatorio(s.id, activo: true)
                preguntar = false
            }
        } else {
            preguntar = false
        }
    }
}

/// «¿La has enviado?»: el día desde el que cuenta el plazo y si se quiere un aviso.
struct HojaEnviada: View {
    @Environment(\.dismiss) private var cerrar
    @Binding var fecha: Date
    @Binding var recordar: Bool
    let hoy: Date
    let anotar: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker(L("enviada.fecha"), selection: $fecha, in: ...hoy, displayedComponents: .date)
                        .accessibilityIdentifier("enviada.fecha")
                    Toggle(L("detalle.recordatorio"), isOn: $recordar)
                        .accessibilityIdentifier("enviada.recordar")
                } footer: {
                    Pie(L("enviada.texto"))
                }
            }
            .navigationTitle(L("enviada.corto"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("enviada.no")) { cerrar() }.accessibilityIdentifier("nueva.todaviaNo")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("enviada.si"), action: anotar).accessibilityIdentifier("nueva.marcarEnviada")
                }
            }
        }
    }
}
