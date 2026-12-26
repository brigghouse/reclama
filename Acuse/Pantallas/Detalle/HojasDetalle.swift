import SwiftUI

/// «Me han respondido»: qué ha pasado y cuándo (PLAN.md 6.1).
struct HojaRespuesta: View {
    @Environment(\.dismiss) private var cerrar
    let hoy: Date
    let desde: Date?
    /// Solo cabe una prórroga: si ya se anotó, no se vuelve a ofrecer.
    var prorrogada = false
    var finPrimerMes: Date?
    let anotar: (TipoRespuesta, Date, String) -> Void

    @State private var tipo: TipoRespuesta?
    @State private var fecha = Date()
    @State private var nota = ""

    private var tarde: Bool {
        guard tipo == .prorroga, let finPrimerMes else { return false }
        return Fechas.calendario.startOfDay(for: fecha) > finPrimerMes
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(TipoRespuesta.allCases.filter { $0 != .prorroga || !prorrogada }) { opcion in
                        FilaMarcable(titulo: opcion.titulo, marcada: tipo == opcion, id: "respuesta.\(opcion.rawValue)") {
                            tipo = opcion
                        }
                    }
                } footer: {
                    if let tipo { Pie(tipo.frase) }
                }
                Section {
                    DatePicker(L("respuesta.fecha"), selection: $fecha,
                               in: (desde ?? .distantPast)...max(hoy, desde ?? hoy), displayedComponents: .date)
                    TextField(L("respuesta.nota"), text: $nota,
                              prompt: Text(L("respuesta.nota")).foregroundStyle(Color.secundario), axis: .vertical)
                        .accessibilityIdentifier("respuesta.nota")
                } footer: {
                    if tarde { Pie(L("respuesta.prorroga.tarde")) }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(L("respuesta.titulo"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("comun.cancelar")) { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("respuesta.anotar")) {
                        if let tipo { anotar(tipo, fecha, nota.trimmingCharacters(in: .whitespacesAndNewlines)) }
                    }
                    .disabled(tipo == nil)
                    .accessibilityIdentifier("respuesta.anotar")
                }
            }
        }
        .onAppear { fecha = hoy }
    }
}

/// «He contestado a lo que pedían»: solo falta el día.
struct HojaContestado: View {
    @Environment(\.dismiss) private var cerrar
    let hoy: Date
    var desde: Date?
    let anotar: (Date) -> Void

    @State private var fecha = Date()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker(L("respuesta.fecha"), selection: $fecha,
                               in: (desde ?? .distantPast)...max(hoy, desde ?? hoy), displayedComponents: .date)
                } footer: {
                    Pie(L("contestado.texto"))
                }
            }
            .navigationTitle(L("contestado.titulo"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("comun.cancelar")) { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("respuesta.anotar")) { anotar(fecha) }
                        .accessibilityIdentifier("contestado.anotar")
                }
            }
        }
        .onAppear { fecha = hoy }
    }
}

/// Carta de reiteración: se revisa, se entrega al correo o se copia, y se anota.
struct HojaReiteracion: View {
    @Environment(ModeloApp.self) private var app
    @Environment(\.dismiss) private var cerrar
    @Environment(\.openURL) private var abrirURL
    let solicitud: FichaSolicitud
    let alAnotar: () -> Void

    @State private var asunto: String
    @State private var cuerpo: String
    @State private var componiendo = false
    @State private var correoEnviado = false
    @State private var sinMail = false
    @State private var copiada = false
    @State private var preguntar = false
    @FocusState private var foco: CampoCarta?

    init(solicitud: FichaSolicitud, carta: Carta, alAnotar: @escaping () -> Void) {
        self.solicitud = solicitud
        self.alAnotar = alAnotar
        _asunto = State(initialValue: carta.asunto)
        _cuerpo = State(initialValue: carta.cuerpo)
    }

    private var mailto: URL? {
        Correo.mailto(para: solicitud.destinatarioCorreo ?? "", asunto: asunto, cuerpo: cuerpo)
    }

    private var tieneCorreo: Bool { !(solicitud.destinatarioCorreo ?? "").isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("reiteracion.texto"))
                        .font(.footnote)
                        .foregroundStyle(Color.secundario)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                    EditorCarta(para: solicitud.destinatarioNombre, direccion: solicitud.destinatarioCorreo ?? "",
                                asunto: $asunto, cuerpo: $cuerpo, id: "reiteracion", foco: $foco)
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L("reiteracion.titulo"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("comun.cancelar")) { cerrar() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if foco != nil {
                        Button(L("comun.hecho")) { foco = nil }
                    } else {
                        Menu {
                            Button(L("nueva.copiar"), systemImage: "doc.on.doc") {
                                Portapapeles.copiar(cuerpo)
                                copiada = true
                            }
                            Button(L("reiteracion.anotar"), systemImage: "checkmark", action: anotar)
                        } label: {
                            Label(L("comun.mas"), systemImage: "ellipsis")
                        }
                        .accessibilityIdentifier("reiteracion.mas")
                    }
                }
            }
            .barraInferior(visible: foco == nil) {
                Button {
                    if tieneCorreo { enviar() } else {
                        Portapapeles.copiar(cuerpo)
                        copiada = true
                    }
                } label: {
                    RotuloAncho(tieneCorreo ? L("nueva.enviarCorreo") : L("nueva.copiar"))
                }
                .accessibilityIdentifier("reiteracion.enviar")
            }
        }
        .sheet(isPresented: $componiendo, onDismiss: { preguntar = correoEnviado }) {
            CompositorCorreo(para: solicitud.destinatarioCorreo, asunto: asunto, cuerpo: cuerpo) { enviado in
                correoEnviado = enviado
                componiendo = false
            }
            .ignoresSafeArea()
        }
        .alert(L("correo.sinMail.titulo"), isPresented: $sinMail) {
            if let mailto {
                Button(L("correo.abrirApp")) { abrirURL(mailto) { if $0 { preguntar = true } } }
            }
            Button(L("nueva.copiar")) {
                Portapapeles.copiar(cuerpo)
                alCerrarse { copiada = true }
            }
            Button(L("comun.cancelar"), role: .cancel) {}
        }
        .alert(L("nueva.copiada.titulo"), isPresented: $copiada) {
            Button(L("comun.aceptar")) { alCerrarse { preguntar = true } }
        } message: {
            Text(L("nueva.copiada"))
        }
        .alert(L("enviada.titulo"), isPresented: $preguntar) {
            Button(L("reiteracion.anotar")) { anotar() }
            Button(L("enviada.no"), role: .cancel) {}
        }
    }

    private func enviar() {
        if app.entorno.correoSimulado {
            preguntar = true
        } else if Correo.hayMail {
            componiendo = true
        } else {
            sinMail = true
        }
    }

    private func anotar() {
        Haptica.hecho()
        alAnotar()
    }
}

/// Enseña un aviso cuando el anterior ya se ha ido: el sistema no presenta dos a la vez.
@MainActor
func alCerrarse(_ accion: @escaping @MainActor () -> Void) {
    Task {
        try? await Task.sleep(for: .milliseconds(450))
        accion()
    }
}
