import SwiftUI
import UIKit

/// Una solicitud: cuánto queda, qué hacer ahora, su carta y su historial.
struct PantallaDetalle: View {
    let id: UUID

    @Environment(ModeloApp.self) private var app
    @Environment(\.dismiss) private var volver
    @Environment(\.openURL) private var abrirURL

    @State private var hojaRespuesta = false
    @State private var hojaContestado = false
    @State private var reiteracion: CartaPreparada?
    @State private var guia: FichaGuia?
    @State private var confirmarEliminar = false
    @State private var continuarBorrador = false

    var body: some View {
        Group {
            if let s = app.solicitud(id) {
                contenido(s)
            } else {
                ContentUnavailableView(L("detalle.noExiste"), systemImage: "envelope")
            }
        }
        .navigationTitle(L("detalle.titulo"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await app.refrescarPermisoAvisos() }
    }

    // MARK: Contenido

    private func contenido(_ s: FichaSolicitud) -> some View {
        let aspecto = app.aspecto(s)
        let vencida = app.vencida(s)
        return List {
            Section {
                cabecera(s, aspecto: aspecto, vencida: vencida)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 0, trailing: 4))
                    .listRowSeparator(.hidden)
            }
            if let error = app.error {
                Section { AvisoError(error) }
            }
            acciones(s, vencida: vencida)
            if s.estado == .enviada { recordatorio(s) }
            datos(s)
            historial(s)
            Section {
                Button(L("detalle.eliminar"), role: .destructive) { confirmarEliminar = true }
                    .foregroundStyle(Color.destructivo)
                    .accessibilityIdentifier("detalle.eliminar")
                    .confirmationDialog(L("eliminar.pregunta"), isPresented: $confirmarEliminar, titleVisibility: .visible) {
                        Button(L("comun.eliminar"), role: .destructive) {
                            volver()
                            app.cambiar { try $0.eliminar(id: s.id) }
                        }
                        Button(L("comun.cancelar"), role: .cancel) {}
                    } message: {
                        Text(L("eliminar.mensaje"))
                    }
            }
        }
        .accessibilityIdentifier("pantalla.detalle")
        .sheet(isPresented: $hojaRespuesta) {
            HojaRespuesta(hoy: app.hoy, desde: s.fechaEnvio, prorrogada: s.prorrogada,
                          finPrimerMes: finPrimerMes(s)) { tipo, fecha, nota in
                if app.cambiar({ try $0.anotarRespuesta(id: s.id, tipo: tipo, fecha: fecha, nota: nota) }) { Haptica.hecho() }
                hojaRespuesta = false
            }
        }
        .sheet(isPresented: $hojaContestado) {
            HojaContestado(
                hoy: app.hoy,
                desde: s.eventos.last { $0.tipo == .pidenIdentificacion || $0.tipo == .pidenAclaracion }?.fecha ?? s.fechaEnvio
            ) { fecha in
                if app.cambiar({ try $0.anotarContestacionDelUsuario(id: s.id, fecha: fecha) }) { Haptica.hecho() }
                hojaContestado = false
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $reiteracion) { preparada in
            HojaReiteracion(solicitud: s, carta: preparada.carta) {
                app.cambiar { try $0.anotarEvento(id: s.id, tipo: .reiteracionEnviada, fecha: app.hoy, nota: "") }
                reiteracion = nil
            }
        }
        .sheet(item: $guia) { guia in
            NavigationStack {
                LectorGuia(guia: guia)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(L("comun.cerrar")) { self.guia = nil }
                                .accessibilityIdentifier("guia.cerrar")
                        }
                    }
            }
        }
        .sheet(isPresented: $continuarBorrador) { FlujoNueva(borrador: s) }
    }

    // MARK: Cabecera: anillo, empresa, vencimiento y la acción que toca

    private func cabecera(_ s: FichaSolicitud, aspecto: Aspecto, vencida: Bool) -> some View {
        VStack(spacing: 20) {
            AnilloPlazo(aspecto: aspecto, restante: app.restante(s), grande: true)
            VStack(spacing: 4) {
                Text(s.nombreVisible)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(L("detalle.subtitulo", s.derecho.nombre, s.regimen.nombre))
                    .foregroundStyle(Color.secundario)
                Text(aspecto.fraseFecha ?? aspecto.frase)
                    .foregroundStyle(vencida ? Color.alerta : Color.primary)
                    .padding(.top, 6)
                    .accessibilityLabel([aspecto.frase, aspecto.fraseFecha].compactMap { $0 }.joined(separator: " "))
                    .accessibilityIdentifier("detalle.plazo")
                if let texto = aclaracion(aspecto, vencida: vencida) {
                    Text(texto)
                        .font(.footnote)
                        .foregroundStyle(Color.secundario)
                        .padding(.top, 2)
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            principal(s, vencida: vencida)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private func aclaracion(_ aspecto: Aspecto, vencida: Bool) -> String? {
        switch aspecto {
        case .enPlazo, .venceHoy: L("plazo.orientativa")
        case .vencida: L("plazo.orientativa") + " " + L("detalle.vencida.ayuda")
        case .enPausa: L("detalle.pausa")
        default: nil
        }
    }

    @ViewBuilder private func principal(_ s: FichaSolicitud, vencida: Bool) -> some View {
        switch s.estado {
        case .borrador:
            boton(L("detalle.continuar"), "detalle.continuar") { continuarBorrador = true }
        case .enviada where vencida:
            boton(L("detalle.reiterar"), "detalle.reiterar") { prepararReiteracion(s) }
        case .enviada:
            boton(L("detalle.respondido"), "detalle.respondido") { hojaRespuesta = true }
        case .esperandoUsuario:
            boton(L("detalle.heContestado"), "detalle.heContestado") { hojaContestado = true }
        case .respondida:
            boton(L("detalle.cerrar"), "detalle.cerrar") { cerrar(s) }
        case .cerrada:
            EmptyView()
        }
    }

    private func boton(_ titulo: String, _ id: String, _ accion: @escaping () -> Void) -> some View {
        Button(action: accion) { RotuloAncho(titulo) }
            .accionPrincipal()
            .accessibilityIdentifier(id)
    }

    // MARK: Otras acciones según el estado

    @ViewBuilder private func acciones(_ s: FichaSolicitud, vencida: Bool) -> some View {
        switch s.estado {
        case .borrador:
            EmptyView()
        case .enviada:
            Section {
                if vencida {
                    fila(L("detalle.respondido"), "envelope.open", "detalle.respondido") { hojaRespuesta = true }
                    reclamar(s)
                }
                fila(L("detalle.cerrar"), "archivebox", "detalle.cerrar") { cerrar(s) }
            }
        case .esperandoUsuario:
            Section {
                fila(L("detalle.respondido"), "envelope.open", "detalle.respondido") { hojaRespuesta = true }
            }
        case .respondida:
            if s.resultado == .insatisfactoria {
                Section { reclamar(s) }
            }
        case .cerrada:
            Section {
                fila(L("detalle.reabrir"), "arrow.uturn.backward", "detalle.reabrir") {
                    app.cambiar { try $0.reabrir(id: s.id, fecha: app.hoy) }
                }
            }
        }
    }

    @ViewBuilder private func reclamar(_ s: FichaSolicitud) -> some View {
        fila(L("detalle.comoReclamar"), "building.columns", "detalle.comoReclamar") {
            guia = Guias.reclamar(regimen: s.regimen)
        }
        fila(L("detalle.anotarReclamacion"), "square.and.pencil", "detalle.anotarReclamacion") {
            app.cambiar { try $0.anotarEvento(id: s.id, tipo: .reclamacionAnotada, fecha: app.hoy, nota: "") }
        }
    }

    private func fila(_ titulo: String, _ simbolo: String, _ id: String, _ accion: @escaping () -> Void) -> some View {
        Button(action: accion) { Label(titulo, systemImage: simbolo) }
            .accessibilityIdentifier(id)
    }

    /// Último día para comunicar una prórroga: el vencimiento del primer mes.
    private func finPrimerMes(_ s: FichaSolicitud) -> Date? {
        var sinProrroga = s
        sinProrroga.estado = .enviada
        sinProrroga.prorrogada = false
        return app.plazo(sinProrroga).vencimiento
    }

    private func cerrar(_ s: FichaSolicitud) {
        if app.cambiar({ try $0.cerrar(id: s.id, fecha: app.hoy) }) { Haptica.hecho() }
    }

    private func prepararReiteracion(_ s: FichaSolicitud) {
        let remitente = app.nucleo.perfil() ?? FichaPerfil()
        if let carta = try? app.nucleo.redactarReiteracion(de: s, remitente: remitente, hoy: app.hoy) {
            reiteracion = CartaPreparada(carta: carta)
        } else {
            app.error = L("nueva.carta.error")
        }
    }

    // MARK: Recordatorio

    private func recordatorio(_ s: FichaSolicitud) -> some View {
        Section {
            Toggle(isOn: Binding(
                // Sin permiso no sonará: tampoco se enseña como activo (copia importada, iPhone nuevo).
                get: { s.recordatorioActivo && app.permisoAvisos == .concedido },
                set: { valor in Task { await app.fijarRecordatorio(s.id, activo: valor) } }
            )) {
                Label(L("detalle.recordatorio"), systemImage: "bell")
            }
            .accessibilityIdentifier("detalle.recordatorio")
            if app.permisoAvisos == .denegado {
                Button(L("avisos.abrirAjustes")) {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { abrirURL(url) }
                }
                .accessibilityIdentifier("detalle.abrirAjustes")
            }
        } footer: {
            Pie(app.permisoAvisos == .denegado ? L("avisos.denegado") : L("detalle.recordatorio.nota"))
        }
    }

    // MARK: Datos, carta e historial

    private func datos(_ s: FichaSolicitud) -> some View {
        Section {
            if !s.cuerpo.isEmpty {
                NavigationLink {
                    PantallaCarta(solicitud: s)
                } label: {
                    Label(s.estado == .borrador ? L("detalle.carta.borrador") : L("detalle.carta"), systemImage: "doc.text")
                }
                .accessibilityIdentifier("detalle.carta")
            }
            Dato(L("detalle.estado"), estado(s)).accessibilityIdentifier("detalle.estado")
            if let enviada = s.fechaEnvio {
                Dato(L("evento.enviada"), Fechas.conAno(enviada))
                Dato(L("detalle.canal"), s.canal.nombre)
            }
            if let correo = s.destinatarioCorreo { Dato(L("carta.para"), correo) }
            Dato(L("detalle.numero"), s.numeroRegistro)
        }
    }

    private func estado(_ s: FichaSolicitud) -> String {
        switch s.estado {
        case .borrador: L("estado.borrador")
        case .enviada:
            app.vencida(s) ? L("estado.fueraDePlazo") : (s.prorrogada ? L("estado.prorroga") : L("estado.enPlazo"))
        case .esperandoUsuario: L("estado.enPausa")
        case .respondida: L("estado.contestada")
        case .cerrada: L("estado.cerrada")
        }
    }

    @ViewBuilder private func historial(_ s: FichaSolicitud) -> some View {
        let eventos = s.eventos.sorted { $0.fecha < $1.fecha }
        if !eventos.isEmpty {
            Section {
                ForEach(eventos) { evento in
                    VStack(alignment: .leading, spacing: 3) {
                        Dato(evento.tipo.titulo, Fechas.conAno(evento.fecha))
                        if !evento.nota.isEmpty {
                            Text(evento.nota).font(.subheadline).foregroundStyle(Color.secundario)
                        }
                    }
                }
            } header: {
                Encabezado(L("detalle.historial"))
            }
        }
    }
}

struct CartaPreparada: Identifiable {
    let id = UUID()
    let carta: Carta
}

enum Haptica {
    /// Al completar algo: anotar un envío o una respuesta, o cerrar.
    @MainActor static func hecho() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}

/// La carta que se envió, para leerla, copiarla o sacarla en PDF.
struct PantallaCarta: View {
    @Environment(ModeloApp.self) private var app
    let solicitud: FichaSolicitud

    @State private var copiada = false
    @State private var pdf: FicheroCompartido?

    var body: some View {
        ScrollView {
            HojaPapel {
                VStack(alignment: .leading, spacing: 18) {
                    Text(solicitud.asunto).fontWeight(.semibold).accessibilityAddTraits(.isHeader)
                    Text(solicitud.cuerpo)
                }
                .textSelection(.enabled)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
        .accessibilityIdentifier("pantalla.carta")
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("detalle.carta.borrador"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    Portapapeles.copiar(solicitud.cuerpo)
                    copiada = true
                } label: {
                    Label(L("nueva.copiar"), systemImage: "doc.on.doc")
                }
                .accessibilityIdentifier("detalle.copiar")
                Button {
                    let firma = solicitud.remitente?.nombre ?? app.nucleo.perfil()?.nombre ?? ""
                    pdf = PDFCarta.fichero(numero: solicitud.numeroRegistro, asunto: solicitud.asunto,
                                           cuerpo: solicitud.cuerpo, pieFirma: firma)
                        .map { FicheroCompartido(url: $0) }
                } label: {
                    Label(L("detalle.compartirPDF"), systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("detalle.pdf")
            }
        }
        .alert(L("nueva.copiada.titulo"), isPresented: $copiada) {
            Button(L("comun.aceptar")) {}
        } message: {
            Text(L("nueva.copiada"))
        }
        .sheet(item: $pdf, onDismiss: { PDFCarta.limpiar() }) { HojaCompartir(elementos: [$0.url]) }
    }
}
