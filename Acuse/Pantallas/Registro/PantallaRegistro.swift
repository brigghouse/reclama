import SwiftUI

/// P1. El libro de registro: solicitudes ordenadas por vencimiento.
struct PantallaRegistro: View {
    @Environment(ModeloApp.self) private var modelo
    @State private var filtro: FiltroRegistro = .todas
    @State private var nuevaAbierta = false
    @State private var aEliminar: FichaSolicitud?

    var body: some View {
        let filas = modelo.registro(filtro: filtro)
        Lienzo(id: "pantalla.registro", tapaBarraDeEstado: true) {
            Cabecera(
                rotulo: L("registro.rotulo", String(Fechas.ano(modelo.hoy))),
                titulo: L("registro.titulo"),
                lateral: {
                    Button {
                        nuevaAbierta = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 20, weight: .regular))
                            .foregroundStyle(Color.tinta)
                            .frame(width: 44, height: 44)
                            .overlay(Rectangle().strokeBorder(Color.tinta, lineWidth: 1.5))
                    }
                    .accessibilityLabel(L("registro.nueva.accesible"))
                    .accessibilityIdentifier("registro.nueva")
                }
            )
            if modelo.solicitudes.isEmpty {
                vacio
            } else {
                filtros
                if filas.isEmpty {
                    Text(filtro.vacio)
                        .texto(.cuerpo, .tinta2)
                        .padding(.top, 24)
                    BotonTexto(L("registro.verTodas")) { filtro = .todas }
                } else {
                    ForEach(filas) { solicitud in
                        NavigationLink(value: solicitud.id) {
                            FilaRegistro(solicitud: solicitud, aspecto: modelo.aspectoTaco(solicitud))
                        }
                        .buttonStyle(EstiloFilaPulsable())
                        .accessibilityLabel(FilaRegistro.frase(solicitud, aspecto: modelo.aspectoTaco(solicitud)))
                        .accessibilityIdentifier("registro.fila.\(solicitud.numeroRegistro)")
                        .contextMenu {
                            Button(role: .destructive) {
                                aEliminar = solicitud
                            } label: {
                                Label(L("comun.eliminar"), systemImage: "trash")
                            }
                        }
                        .accessibilityAction(named: Text(L("comun.eliminar"))) {
                            aEliminar = solicitud
                        }
                    }
                }
            }
            if let error = modelo.error {
                Aviso(error, error: true).padding(.top, 16)
            }
        }
        .animation(.default, value: filas.map(\.id))
        .toolbar(.hidden, for: .navigationBar)
        .navigationTitle(L("registro.titulo"))
        .navigationDestination(for: UUID.self) { id in
            PantallaDetalle(id: id)
        }
        .fullScreenCover(isPresented: $nuevaAbierta) {
            FlujoNueva(borrador: nil)
        }
        .confirmationDialog(
            L("eliminar.pregunta"),
            isPresented: Binding(get: { aEliminar != nil }, set: { if !$0 { aEliminar = nil } }),
            titleVisibility: .visible
        ) {
            Button(L("comun.eliminar"), role: .destructive) {
                if let s = aEliminar { modelo.cambiar { try $0.eliminar(id: s.id) } }
                aEliminar = nil
            }
            Button(L("comun.cancelar"), role: .cancel) { aEliminar = nil }
        } message: {
            Text(L("eliminar.mensaje"))
        }
    }

    private var filtros: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(FiltroRegistro.allCases) { f in
                        Button {
                            filtro = f
                        } label: {
                            Text(f.titulo)
                                .texto(.etiqueta, f == filtro ? Color.tinta : Color.tinta2)
                                .frame(minHeight: Medida.tactil)
                                .overlay(alignment: .bottom) {
                                    Rectangle()
                                        .fill(f == filtro ? Color.tinta : Color.clear)
                                        .frame(height: 2)
                                }
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(f == filtro ? .isSelected : [])
                        .accessibilityIdentifier("registro.filtro.\(f.rawValue)")
                    }
                }
            }
            Filete()
        }
    }

    private var vacio: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                TacoGrande(aspecto: .sinPlazo).accessibilityHidden(true)
                Spacer()
            }
            .padding(.top, 32)
            .padding(.bottom, 24)
            Text(L("registro.vacio.titulo"))
                .texto(.titulo, .tinta)
                .accessibilityAddTraits(.isHeader)
            Text(L("registro.vacio.texto"))
                .texto(.cuerpo, .tinta2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
                .padding(.bottom, 24)
            BotonPrincipal(L("registro.nueva"), id: "registro.nueva") { nuevaAbierta = true }
        }
    }
}

/// Fila del libro: número y fecha, destinatario y derecho, taco.
struct FilaRegistro: View {
    let solicitud: FichaSolicitud
    let aspecto: AspectoTaco

    @Environment(\.dynamicTypeSize) private var tamanoTipo

    private var grande: Bool { tamanoTipo >= .accessibility1 }

    private var conTaco: Bool {
        solicitud.estado == .enviada || solicitud.estado == .esperandoUsuario
    }

    private var partesNumero: (String, String) {
        let trozos = solicitud.numeroRegistro.split(separator: "/", maxSplits: 1).map(String.init)
        return (trozos.first ?? solicitud.numeroRegistro, trozos.count > 1 ? trozos[1] : "")
    }

    private var fechaCorta: String {
        Fechas.corta(solicitud.fechaEnvio ?? solicitud.fechaCreacion)
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if grande {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: "\(solicitud.numeroRegistro) · \(fechaCorta)").texto(.datoFuerte, .tinta)
                        centro
                        if conTaco { Text(aspecto.frase).texto(.dato, .tinta) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
                } else {
                    HStack(alignment: .top, spacing: 0) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(partesNumero.0).texto(.datoFuerte, .tinta)
                            Text(partesNumero.1).texto(.datoFuerte, .tinta)
                            Text(fechaCorta).texto(.etiqueta, .tinta2).padding(.top, 2)
                        }
                        .frame(width: 76, alignment: .leading)
                        .padding(.vertical, 12)
                        FileteVertical()
                        centro
                            .padding(.leading, 12)
                            .padding(.vertical, 12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if conTaco {
                            TacoFila(aspecto: aspecto)
                                .padding(.leading, 8)
                                .padding(.top, 12)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(minHeight: 84, alignment: .top)
            Filete()
        }
        .contentShape(Rectangle())
    }

    private var centro: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(solicitud.destinatarioNombre.isEmpty ? L("registro.sinDestinatario") : solicitud.destinatarioNombre)
                .texto(.subtitulo, .tinta)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(solicitud.resumenDerecho)
                .texto(.cuerpo, .tinta2)
                .multilineTextAlignment(.leading)
            if let estado = Self.marca(solicitud) {
                EtiquetaEstado(texto: estado.texto, color: estado.color, discontinua: estado.discontinua)
                    .padding(.top, 2)
            }
        }
    }

    /// Etiqueta de estado de la fila; `nil` si está enviada y en curso (lo dice el taco).
    static func marca(_ s: FichaSolicitud) -> MarcaEstado? {
        switch s.estado {
        case .borrador:
            return MarcaEstado(texto: L("estado.borrador"), color: Color.tinta2, discontinua: true)
        case .esperandoUsuario:
            return MarcaEstado(texto: L("estado.enPausa"), color: Color.tinta, discontinua: false)
        case .respondida:
            return MarcaEstado(texto: L("estado.contestada"), color: Color.azulCalco, discontinua: false)
        case .cerrada:
            return MarcaEstado(texto: L("estado.archivada"), color: Color.azulCalco, discontinua: false)
        case .enviada:
            guard s.prorrogada else { return nil }
            return MarcaEstado(texto: L("estado.prorroga"), color: Color.tinta, discontinua: false)
        }
    }

    /// Frase completa para VoiceOver: «Solicitud 2026/0001. Spotify. Acceso. Quedan 12 días.»
    static func frase(_ solicitud: FichaSolicitud, aspecto: AspectoTaco) -> String {
        var partes = [
            L("registro.fila.accesible", solicitud.numeroRegistro),
            solicitud.destinatarioNombre.isEmpty ? L("registro.sinDestinatario") : solicitud.destinatarioNombre,
            solicitud.derecho.nombre,
        ]
        if solicitud.estado == .enviada || solicitud.estado == .esperandoUsuario {
            partes.append(aspecto.frase)
        } else if let marca = marca(solicitud) {
            partes.append(marca.texto)
        }
        return partes.joined(separator: ". ") + "."
    }
}

struct MarcaEstado {
    let texto: String
    let color: Color
    let discontinua: Bool
}
