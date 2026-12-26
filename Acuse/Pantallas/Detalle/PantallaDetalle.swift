import SwiftUI
import UIKit

/// P6. El expediente de una solicitud: sello, taco de vencimiento, historial y carta.
struct PantallaDetalle: View {
    let id: UUID

    @Environment(ModeloApp.self) private var app
    @Environment(\.dismiss) private var volver
    @Environment(\.dynamicTypeSize) private var tamanoTipo
    @Environment(\.openURL) private var abrirURL
    @ScaledMetric(relativeTo: .title) private var ladoSello: CGFloat = 148

    @State private var hojaRespuesta = false
    @State private var hojaContestado = false
    @State private var reiteracion: CartaPreparada?
    @State private var guia: FichaGuia?
    @State private var cartaEntera = false
    @State private var confirmarEliminar = false
    @State private var continuarBorrador = false
    @State private var pdf: FicheroCompartido?
    @State private var copiada = false

    private var grande: Bool { tamanoTipo >= .accessibility1 }

    var body: some View {
        Group {
            if let s = app.solicitud(id) {
                contenido(s)
            } else {
                Lienzo(id: "pantalla.detalle.vacia") {
                    Text(L("detalle.noExiste")).texto(.cuerpo, .tinta2).padding(.top, 48)
                }
            }
        }
        .tituloDeBarra(L("detalle.titulo"))
        .task { await app.refrescarPermisoAvisos() }
    }

    // MARK: Contenido

    @ViewBuilder private func contenido(_ s: FichaSolicitud) -> some View {
        let aspecto = app.aspectoTaco(s)
        let vencida = app.vencida(s)
        Lienzo(id: "pantalla.detalle") {
            Cabecera(
                rotulo: L("detalle.rotulo", s.numeroRegistro),
                titulo: s.destinatarioNombre.isEmpty ? L("registro.sinDestinatario") : s.destinatarioNombre,
                subtitulo: L("detalle.subtitulo", s.derecho.nombre, s.derecho.articulo, s.regimen.nombreCorto)
            )
            bloquePrincipal(s, aspecto: aspecto, vencida: vencida)
            datos(s, aspecto: aspecto, vencida: vencida)
            if let error = app.error {
                Aviso(error, error: true).padding(.top, 16)
            }
            acciones(s, vencida: vencida).padding(.top, 24)
            if s.estado == .enviada {
                recordatorio(s)
            }
            Rotulo(L("detalle.historial"))
            LineaTemporal(puntos: puntos(s, aspecto: aspecto)).padding(.top, 12)
            carta(s)
            HStack {
                Spacer()
                BotonTexto(L("detalle.eliminar"), id: "detalle.eliminar", destructivo: true) {
                    confirmarEliminar = true
                }
                Spacer()
            }
            .padding(.top, 48)
        }
        .sheet(isPresented: $hojaRespuesta) {
            HojaRespuesta(hoy: app.hoy, desde: s.fechaEnvio, prorrogada: s.prorrogada,
                          finPrimerMes: finPrimerMes(s)) { tipo, fecha, nota in
                app.cambiar { try $0.anotarRespuesta(id: s.id, tipo: tipo, fecha: fecha, nota: nota) }
                hojaRespuesta = false
            }
            .presentationDetents([.large])
        }
        .sheet(isPresented: $hojaContestado) {
            HojaFecha(
                titulo: L("contestado.titulo"), texto: L("contestado.texto"), boton: L("contestado.anotar"),
                idBoton: "contestado.anotar", hoy: app.hoy,
                desde: s.eventos.last { $0.tipo == .pidenIdentificacion || $0.tipo == .pidenAclaracion }?.fecha ?? s.fechaEnvio
            ) { fecha in
                app.cambiar { try $0.anotarContestacionDelUsuario(id: s.id, fecha: fecha) }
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
                        ToolbarItem(placement: .topBarTrailing) {
                            BotonTexto(L("comun.cerrar"), id: "guia.cerrar") { self.guia = nil }
                        }
                    }
            }
            .tint(Color.tinta)
        }
        .sheet(item: $pdf, onDismiss: { PDFCarta.limpiar() }) { fichero in
            HojaCompartir(elementos: [fichero.url])
        }
        .fullScreenCover(isPresented: $continuarBorrador) {
            FlujoNueva(borrador: s)
        }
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

    // MARK: Sello y taco

    @ViewBuilder private func sello(_ s: FichaSolicitud) -> some View {
        if let enviada = s.fechaEnvio {
            SelloRegistro(numero: s.numeroRegistro, fecha: enviada, articulo: s.derecho.articulo,
                          lado: min(ladoSello, 200))
        } else {
            SelloVacio(lado: 148)
        }
    }

    @ViewBuilder private func taco(_ s: FichaSolicitud, aspecto: AspectoTaco, vencida: Bool) -> some View {
        TacoGrande(aspecto: aspecto, prorrogada: s.prorrogada)
            .overlay(alignment: .bottomTrailing) {
                if vencida {
                    SelloRectangular(clase: .fueraDePlazo, numero: s.numeroRegistro, ancho: 128)
                        .offset(x: 12, y: 12)
                        .accessibilityHidden(true)
                } else if s.estado == .respondida || s.estado == .cerrada {
                    SelloRectangular(
                        clase: s.estado == .cerrada ? .archivada : .contestada,
                        numero: s.numeroRegistro, fecha: aspecto.fecha, ancho: 128
                    )
                    .offset(x: 12, y: 12)
                    .accessibilityHidden(true)
                }
            }
    }

    @ViewBuilder private func bloquePrincipal(_ s: FichaSolicitud, aspecto: AspectoTaco, vencida: Bool) -> some View {
        if grande {
            // A tipo grande el taco pasa a texto, a ancho completo (DISENO.md 8.1).
            VStack(alignment: .leading, spacing: 8) {
                Text(aspecto.frase).texto(.titulo, .tinta)
                if let fecha = aspecto.fraseFecha {
                    Text(fecha).texto(.cuerpo, .tinta)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("detalle.plazo")
            .padding(.bottom, 16)
            HStack {
                Spacer()
                sello(s)
                Spacer()
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    sello(s)
                    Spacer(minLength: 0)
                    taco(s, aspecto: aspecto, vencida: vencida)
                }
                VStack(spacing: 24) {
                    taco(s, aspecto: aspecto, vencida: vencida)
                    sello(s)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.bottom, 12)
        }
    }

    private func estadoVisible(_ s: FichaSolicitud, vencida: Bool) -> MarcaEstado {
        if vencida {
            return MarcaEstado(texto: L("estado.fueraDePlazo"), color: Color.tinta, discontinua: false)
        }
        return FilaRegistro.marca(s)
            ?? MarcaEstado(texto: L("estado.registrada"), color: Color.bermellon, discontinua: false)
    }

    @ViewBuilder private func datos(_ s: FichaSolicitud, aspecto: AspectoTaco, vencida: Bool) -> some View {
        let marca = estadoVisible(s, vencida: vencida)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                EtiquetaEstado(texto: marca.texto, color: marca.color, discontinua: marca.discontinua)
                    .accessibilityIdentifier("detalle.estado")
                if s.prorrogada && s.estado != .cerrada {
                    EtiquetaEstado(texto: L("estado.prorroga"), color: .tinta)
                }
            }
            .padding(.top, 12)
            Text(verbatim: s.numeroRegistro).texto(.datoFuerte, .tinta)
            if let enviada = s.fechaEnvio {
                Text(L("detalle.enviadaEl", Fechas.media(enviada), s.canal.nombre)).texto(.dato, .tinta)
            } else {
                Text(L("detalle.sinEnviar")).texto(.dato, .tinta)
            }
            if !grande {
                // El contenido del taco, también en texto real (nunca solo en el dibujo).
                Text(aspecto.frase + (aspecto.fraseFecha.map { " " + $0 } ?? ""))
                    .texto(.cuerpo, .tinta)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("detalle.plazo")
            }
            switch aspecto {
            case .enPlazo, .venceHoy, .vencida:
                Text(L("taco.orientativa")).texto(.nota, .tinta2)
            case .enPausa:
                Text(L("detalle.pausa")).texto(.nota, .tinta2)
            default:
                EmptyView()
            }
            if vencida {
                Text(L("detalle.vencida.ayuda")).texto(.cuerpo, .tinta).padding(.top, 4)
            }
        }
    }

    // MARK: Acciones según estado (DISENO.md P6, punto 4)

    @ViewBuilder private func acciones(_ s: FichaSolicitud, vencida: Bool) -> some View {
        VStack(spacing: 8) {
            switch s.estado {
            case .borrador:
                BotonPrincipal(L("detalle.continuar"), id: "detalle.continuar") { continuarBorrador = true }
            case .enviada:
                if vencida {
                    BotonPrincipal(L("detalle.reiterar"), id: "detalle.reiterar") { prepararReiteracion(s) }
                    BotonSecundario(L("detalle.comoReclamar"), id: "detalle.comoReclamar") { abrirGuia(s) }
                    BotonSecundario(L("detalle.respondido"), id: "detalle.respondido") { hojaRespuesta = true }
                    BotonSecundario(L("detalle.cerrar"), id: "detalle.cerrar") { cerrar(s) }
                    BotonTexto(L("detalle.anotarReclamacion"), id: "detalle.anotarReclamacion") {
                        anotarReclamacion(s)
                    }
                } else {
                    BotonPrincipal(L("detalle.respondido"), id: "detalle.respondido") { hojaRespuesta = true }
                    BotonSecundario(L("detalle.cerrar"), id: "detalle.cerrar") { cerrar(s) }
                }
            case .esperandoUsuario:
                BotonPrincipal(L("detalle.heContestado"), id: "detalle.heContestado") { hojaContestado = true }
                BotonSecundario(L("detalle.respondido"), id: "detalle.respondido") { hojaRespuesta = true }
            case .respondida:
                BotonPrincipal(L("detalle.cerrar"), id: "detalle.cerrar") { cerrar(s) }
                if s.resultado == .insatisfactoria {
                    BotonSecundario(L("detalle.comoReclamar"), id: "detalle.comoReclamar") { abrirGuia(s) }
                    BotonTexto(L("detalle.anotarReclamacion"), id: "detalle.anotarReclamacion") {
                        anotarReclamacion(s)
                    }
                }
            case .cerrada:
                BotonSecundario(L("detalle.reabrir"), id: "detalle.reabrir") {
                    app.cambiar { try $0.reabrir(id: s.id, fecha: app.hoy) }
                }
            }
        }
    }

    /// Último día para comunicar una prórroga: el vencimiento del primer mes.
    private func finPrimerMes(_ s: FichaSolicitud) -> Date? {
        var sinProrroga = s
        sinProrroga.estado = .enviada
        sinProrroga.prorrogada = false
        return app.plazo(sinProrroga).vencimiento
    }

    private func cerrar(_ s: FichaSolicitud) {
        app.cambiar { try $0.cerrar(id: s.id, fecha: app.hoy) }
    }

    private func anotarReclamacion(_ s: FichaSolicitud) {
        app.cambiar { try $0.anotarEvento(id: s.id, tipo: .reclamacionAnotada, fecha: app.hoy, nota: "") }
    }

    private func prepararReiteracion(_ s: FichaSolicitud) {
        let remitente = app.nucleo.perfil() ?? FichaPerfil()
        if let carta = try? app.nucleo.redactarReiteracion(de: s, remitente: remitente, hoy: app.hoy) {
            reiteracion = CartaPreparada(carta: carta)
        } else {
            app.error = L("nueva.carta.error")
        }
    }

    private func abrirGuia(_ s: FichaSolicitud) {
        guia = Guias.reclamar(regimen: s.regimen)
    }

    // MARK: Recordatorio

    @ViewBuilder private func recordatorio(_ s: FichaSolicitud) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Filete().padding(.top, 24)
            FilaConmutador(
                titulo: L("detalle.recordatorio"), simbolo: "bell",
                activo: Binding(
                    // Sin permiso no sonará: tampoco se enseña como activo (copia importada, iPhone nuevo).
                    get: { s.recordatorioActivo && app.permisoAvisos == .concedido },
                    set: { valor in Task { await app.fijarRecordatorio(s.id, activo: valor) } }
                ),
                id: "detalle.recordatorio"
            )
            Filete()
            if app.permisoAvisos == .denegado {
                Aviso(texto: L("avisos.denegado"), error: true) {
                    BotonTexto(L("avisos.abrirAjustes"), id: "detalle.abrirAjustes") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                            abrirURL(url)
                        }
                    }
                }
                .padding(.top, 12)
            } else if s.recordatorioActivo {
                Text(L("detalle.recordatorio.nota")).texto(.nota, .tinta2).padding(.top, 8)
            }
        }
    }

    // MARK: Historial

    private func puntos(_ s: FichaSolicitud, aspecto: AspectoTaco) -> [PuntoTemporal] {
        var lista = s.eventos.sorted { $0.fecha < $1.fecha }.map { evento in
            PuntoTemporal(
                id: evento.id.uuidString, fecha: evento.fecha, titulo: evento.tipo.titulo, nota: evento.nota,
                nodo: evento.tipo == .enviada ? .envio : (evento.tipo.deLaEmpresa ? .empresa : .usuario)
            )
        }
        switch aspecto {
        case let .enPlazo(_, vence), let .venceHoy(vence):
            lista.append(PuntoTemporal(id: "vence", fecha: vence, titulo: L("historial.vence"), nodo: .futuro))
        default:
            break
        }
        return lista
    }

    // MARK: Carta

    @ViewBuilder private func carta(_ s: FichaSolicitud) -> some View {
        Rotulo(s.estado == .borrador ? L("detalle.carta.borrador") : L("detalle.carta"))
        if s.cuerpo.isEmpty {
            Text(L("detalle.carta.vacia")).texto(.cuerpo, .tinta2).padding(.top, 12)
        } else {
            Hoja(esquinaDoblada: true) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(s.asunto).texto(.cuerpoFuerte, .tinta)
                    Text(s.cuerpo)
                        .texto(.carta, .tinta)
                        .lineLimit(cartaEntera ? nil : 8)
                        .textSelection(.enabled)
                    BotonTexto(cartaEntera ? L("detalle.carta.menos") : L("detalle.carta.entera"),
                               id: "detalle.carta.entera") {
                        cartaEntera.toggle()
                    }
                }
            }
            .padding(.top, 12)
            if copiada {
                Aviso(L("nueva.copiada")).padding(.top, 8)
            }
            HStack(spacing: 8) {
                BotonSecundario(L("nueva.copiar"), simbolo: "doc.on.doc", id: "detalle.copiar") {
                    Portapapeles.copiar(s.cuerpo)
                    copiada = true
                }
                BotonSecundario(L("nueva.pdf"), simbolo: "arrow.down.doc", id: "detalle.pdf") {
                    let firma = s.remitente?.nombre ?? app.nucleo.perfil()?.nombre ?? ""
                    if let url = PDFCarta.fichero(numero: s.numeroRegistro, asunto: s.asunto, cuerpo: s.cuerpo,
                                                  pieFirma: firma) {
                        pdf = FicheroCompartido(url: url)
                    }
                }
            }
            .padding(.top, 8)
        }
    }
}

struct CartaPreparada: Identifiable {
    let id = UUID()
    let carta: Carta
}
