import SwiftUI

/// «Me han respondido»: qué ha pasado y cuándo (PLAN.md 6.1).
struct HojaRespuesta: View {
    let hoy: Date
    let desde: Date?
    /// Solo cabe una prórroga: si ya se anotó, no se vuelve a ofrecer.
    var prorrogada = false
    var finPrimerMes: Date?
    let anotar: (TipoRespuesta, Date, String) -> Void

    @State private var tipo: TipoRespuesta?
    @State private var fecha = Date()
    @State private var nota = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(L("respuesta.titulo"))
                    .texto(.titulo, .tinta)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 12)
                Filete(fuerte: true)
                ForEach(TipoRespuesta.allCases.filter { $0 != .prorroga || !prorrogada }) { opcion in
                    FilaOpcion(elegida: tipo == opcion, id: "respuesta.\(opcion.rawValue)", accion: { tipo = opcion }) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(opcion.titulo).texto(.cuerpoFuerte, .tinta)
                            Text(opcion.frase).texto(.cuerpo, .tinta2)
                        }
                        .multilineTextAlignment(.leading)
                    }
                }
                DatePicker(selection: $fecha, in: (desde ?? .distantPast)...max(hoy, desde ?? hoy), displayedComponents: .date) {
                    Text(L("respuesta.fecha")).texto(.cuerpo, .tinta)
                }
                .datePickerStyle(.compact)
                .padding(.vertical, 12)
                if tipo == .prorroga, let finPrimerMes, Fechas.calendario.startOfDay(for: fecha) > finPrimerMes {
                    Aviso(L("respuesta.prorroga.tarde"), error: true).padding(.bottom, 12)
                }
                Campo(rotulo: L("respuesta.nota"), texto: $nota, id: "respuesta.nota", multilinea: true)
                    .padding(.bottom, 16)
                BotonPrincipal(L("respuesta.anotar"), id: "respuesta.anotar") {
                    if let tipo { anotar(tipo, fecha, nota.trimmingCharacters(in: .whitespacesAndNewlines)) }
                }
                .disabled(tipo == nil)
                Text(L("respuesta.pie")).texto(.nota, .tinta2).padding(.top, 12)
            }
            .padding(Medida.margen)
            .padding(.top, 8)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.papel.ignoresSafeArea())
        .onAppear { fecha = hoy }
    }
}

/// Hoja con un texto, una fecha y un botón («He contestado a lo que pedían»).
struct HojaFecha: View {
    let titulo: String
    let texto: String
    let boton: String
    let idBoton: String
    let hoy: Date
    var desde: Date?
    let anotar: (Date) -> Void

    @State private var fecha = Date()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(titulo).texto(.titulo, .tinta).accessibilityAddTraits(.isHeader)
                Text(texto).texto(.cuerpo, .tinta2).fixedSize(horizontal: false, vertical: true)
                DatePicker(selection: $fecha, in: (desde ?? .distantPast)...max(hoy, desde ?? hoy), displayedComponents: .date) {
                    Text(L("respuesta.fecha")).texto(.cuerpo, .tinta)
                }
                .datePickerStyle(.compact)
                BotonPrincipal(boton, id: idBoton) { anotar(fecha) }
            }
            .padding(Medida.margen)
            .padding(.top, 8)
        }
        .background(Color.papel.ignoresSafeArea())
        .onAppear { fecha = hoy }
    }
}

/// Carta de reiteración: se revisa, se entrega al correo o se copia, y se anota.
struct HojaReiteracion: View {
    @Environment(ModeloApp.self) private var app
    @Environment(\.openURL) private var abrirURL
    let solicitud: FichaSolicitud
    let alAnotar: () -> Void

    @State private var asunto: String
    @State private var cuerpo: String
    @State private var componiendo = false
    @State private var sinMail = false
    @State private var copiada = false

    init(solicitud: FichaSolicitud, carta: Carta, alAnotar: @escaping () -> Void) {
        self.solicitud = solicitud
        self.alAnotar = alAnotar
        _asunto = State(initialValue: carta.asunto)
        _cuerpo = State(initialValue: carta.cuerpo)
    }

    private var mailto: URL? {
        Correo.mailto(para: solicitud.destinatarioCorreo ?? "", asunto: asunto, cuerpo: cuerpo)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(L("reiteracion.titulo"))
                    .texto(.titulo, .tinta)
                    .accessibilityAddTraits(.isHeader)
                Text(L("reiteracion.texto"))
                    .texto(.cuerpo, .tinta2)
                    .fixedSize(horizontal: false, vertical: true)
                Campo(rotulo: L("nueva.carta.asunto"), texto: $asunto, id: "reiteracion.asunto", multilinea: true)
                Hoja(esquinaDoblada: true) {
                    TextField("", text: $cuerpo, axis: .vertical)
                        .lineLimit(10...)
                        .texto(.carta, .tinta)
                        .accessibilityLabel(L("nueva.carta.accesible"))
                        .accessibilityIdentifier("reiteracion.carta")
                }
                if sinMail {
                    Aviso(texto: L("correo.sinMail"), error: true) {
                        if let mailto {
                            BotonTexto(L("correo.abrirApp"), id: "reiteracion.mailto") { abrirURL(mailto) }
                        }
                    }
                }
                if copiada { Aviso(L("nueva.copiada")) }
                BotonSecundario(L("nueva.enviarCorreo"), id: "reiteracion.enviar") {
                    if app.entorno.correoSimulado {
                        copiada = false
                    } else if Correo.hayMail {
                        componiendo = true
                    } else {
                        sinMail = true
                    }
                }
                BotonSecundario(L("nueva.copiar"), id: "reiteracion.copiar") {
                    Portapapeles.copiar(cuerpo)
                    copiada = true
                }
                BotonPrincipal(L("reiteracion.anotar"), id: "reiteracion.anotar", accion: alAnotar)
                Text(L("reiteracion.pie")).texto(.nota, .tinta2)
            }
            .padding(Medida.margen)
            .padding(.top, 8)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.papel.ignoresSafeArea())
        .sheet(isPresented: $componiendo) {
            CompositorCorreo(para: solicitud.destinatarioCorreo, asunto: asunto, cuerpo: cuerpo,
                             alTerminar: { _ in componiendo = false })
                .ignoresSafeArea()
        }
    }
}
