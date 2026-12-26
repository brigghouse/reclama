import SwiftUI

/// La lista de solicitudes: lo vencido primero y, después, por vencimiento. Las cerradas van aparte.
struct PantallaSolicitudes: View {
    @Environment(ModeloApp.self) private var modelo
    @State private var nuevaAbierta = false

    var body: some View {
        let grupos = modelo.grupos
        let cerradas = modelo.solicitudes(de: .cerradas)
        List {
            if let error = modelo.error {
                Section { AvisoError(error) }
            }
            ForEach(grupos) { grupo in
                Section {
                    FilasSolicitudes(solicitudes: modelo.solicitudes(de: grupo))
                } header: {
                    Encabezado(grupo.titulo)
                }
            }
            if !cerradas.isEmpty {
                Section {
                    NavigationLink(value: GrupoSolicitudes.cerradas) {
                        LabeledContent {
                            Text(verbatim: "\(cerradas.count)").foregroundStyle(Color.secundario)
                        } label: {
                            Label(L("grupo.cerradas"), systemImage: "archivebox")
                        }
                    }
                    .accessibilityIdentifier("registro.cerradas")
                }
            }
        }
        .accessibilityIdentifier("pantalla.registro")
        .overlay {
            if modelo.solicitudes.isEmpty && modelo.error == nil { vacio }
        }
        .navigationTitle(L("pestana.registro"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    nuevaAbierta = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel(L("registro.nueva"))
                .accessibilityIdentifier("registro.nueva")
            }
        }
        .navigationDestination(for: UUID.self) { PantallaDetalle(id: $0) }
        .navigationDestination(for: GrupoSolicitudes.self) { PantallaGrupo(grupo: $0) }
        .sheet(isPresented: $nuevaAbierta) { FlujoNueva(borrador: nil) }
    }

    private var vacio: some View {
        ContentUnavailableView {
            Label(L("registro.vacio.titulo"), systemImage: "envelope")
        } description: {
            Text(L("registro.vacio.texto")).foregroundStyle(Color.secundario)
        } actions: {
            Button(L("registro.nueva")) { nuevaAbierta = true }
                .accionPrincipal()
                .accessibilityIdentifier("registro.vacio.nueva")
        }
    }
}

/// Un grupo a pantalla completa: las cerradas.
struct PantallaGrupo: View {
    @Environment(ModeloApp.self) private var modelo
    let grupo: GrupoSolicitudes

    var body: some View {
        List { FilasSolicitudes(solicitudes: modelo.solicitudes(de: grupo)) }
            .navigationTitle(grupo.titulo)
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Filas con su acceso al detalle y su borrado.
struct FilasSolicitudes: View {
    @Environment(ModeloApp.self) private var modelo
    let solicitudes: [FichaSolicitud]
    @State private var aEliminar: FichaSolicitud?

    var body: some View {
        ForEach(solicitudes) { solicitud in
            NavigationLink(value: solicitud.id) {
                FilaSolicitud(solicitud: solicitud, aspecto: modelo.aspecto(solicitud), restante: modelo.restante(solicitud))
            }
            .accessibilityIdentifier("registro.fila.\(solicitud.numeroRegistro)")
            .swipeActions(edge: .trailing) {
                // Sin `role: .destructive`: la fila no desaparece hasta que se confirma.
                Button {
                    aEliminar = solicitud
                } label: {
                    Label(L("comun.eliminar"), systemImage: "trash")
                }
                .tint(Color.destructivo)
            }
            .confirmationDialog(
                L("eliminar.pregunta"),
                isPresented: Binding(
                    get: { aEliminar?.id == solicitud.id },
                    set: { if !$0 { aEliminar = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button(L("comun.eliminar"), role: .destructive) {
                    modelo.cambiar { try $0.eliminar(id: solicitud.id) }
                }
                Button(L("comun.cancelar"), role: .cancel) {}
            } message: {
                Text(L("eliminar.mensaje"))
            }
        }
    }
}

/// Anillo con los días, empresa, y qué se pidió y cuándo vence.
struct FilaSolicitud: View {
    let solicitud: FichaSolicitud
    let aspecto: Aspecto
    let restante: Double

    @Environment(\.dynamicTypeSize) private var tamano

    var body: some View {
        let disposicion = tamano.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 14))
        disposicion {
            AnilloPlazo(aspecto: aspecto, restante: restante)
            VStack(alignment: .leading, spacing: 3) {
                Text(solicitud.nombreVisible)
                    .font(.headline)
                    .lineLimit(2)
                Text(Self.resumen(solicitud, aspecto: aspecto))
                    .font(.subheadline)
                    .foregroundStyle(aspecto.pasado ? Color.alerta : Color.secundario)
            }
            // Todos los separadores empiezan donde el texto, sea cual sea el contenido del anillo.
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.frase(solicitud, aspecto: aspecto))
    }

    /// «Supresión, vence el 26 ene».
    static func resumen(_ s: FichaSolicitud, aspecto: Aspecto) -> String {
        let estado: String
        switch aspecto {
        case let .enPlazo(_, v): estado = L("fila.vence", Fechas.corta(v))
        case .venceHoy: estado = L("fila.hoy")
        case let .vencida(_, v): estado = L("fila.vencio", Fechas.corta(v))
        case .enPausa: estado = L("fila.pausa")
        case .sinPlazo: estado = L("fila.borrador")
        case let .cerrada(f):
            let clave = s.estado == .cerrada ? "fila.cerrada" : "fila.contestada"
            estado = f.map { L(clave, Fechas.corta($0)) } ?? L("grupo.cerradas")
        }
        return L("fila.resumen", s.derecho.nombre, estado)
    }

    /// Frase completa para VoiceOver: «Spotify. Acceso. Quedan 12 días. Vence el…»
    static func frase(_ s: FichaSolicitud, aspecto: Aspecto) -> String {
        [s.nombreVisible + ".", s.derecho.nombre + ".", aspecto.frase, aspecto.fraseFecha]
            .compactMap { $0 }
            .joined(separator: " ")
    }
}
