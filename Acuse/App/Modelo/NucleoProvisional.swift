import Foundation

/// Implementación provisional de `NucleoAcuse`, dentro de la app, para que la interfaz funcione
/// entera mientras el paquete del núcleo no está integrado. Sigue las reglas de PLAN.md 6.
/// Guarda en un JSON protegido en Application Support (o solo en memoria en pruebas).
/// No trae directorio de empresas: eso es del núcleo (T05–T07).
@MainActor
final class NucleoProvisional: NucleoAcuse {
    private struct Guardado: Codable {
        var solicitudes: [FichaSolicitud] = []
        var perfil: FichaPerfil?
        /// Último correlativo usado por año. Nunca baja: borrar no libera números.
        var correlativos: [String: Int] = [:]
    }

    private var datos = Guardado()
    private let fichero: URL?
    private let empresasDePrueba: Bool

    /// `enMemoria`: no toca el disco (pruebas de interfaz y unitarias).
    init(enMemoria: Bool, empresasDePrueba: Bool = false) {
        self.empresasDePrueba = empresasDePrueba
        if enMemoria {
            fichero = nil
        } else {
            let fm = FileManager.default
            let base = (try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                    appropriateFor: nil, create: true))
                ?? fm.temporaryDirectory
            let carpeta = base.appendingPathComponent("Acuse", isDirectory: true)
            try? fm.createDirectory(
                at: carpeta, withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.complete]
            )
            let url = carpeta.appendingPathComponent("registro.json")
            fichero = url
            if let d = try? Data(contentsOf: url) {
                let dec = JSONDecoder()
                dec.dateDecodingStrategy = .iso8601
                if let g = try? dec.decode(Guardado.self, from: d) { datos = g }
            }
        }
    }

    private func persistir() throws {
        guard let fichero else { return }
        let cod = JSONEncoder()
        cod.dateEncodingStrategy = .iso8601
        do {
            try cod.encode(datos).write(to: fichero, options: [.atomic, .completeFileProtection])
        } catch {
            throw ErrorAcuse.almacen(error.localizedDescription)
        }
    }

    private func indice(_ id: UUID) throws -> Int {
        guard let i = datos.solicitudes.firstIndex(where: { $0.id == id }) else { throw ErrorAcuse.noExiste }
        return i
    }

    // MARK: Registro

    func solicitudes() -> [FichaSolicitud] { datos.solicitudes }

    func crearBorrador(derecho: Derecho, regimen: Regimen, hoy: Date) throws -> FichaSolicitud {
        let ano = Fechas.ano(hoy)
        let n = (datos.correlativos[String(ano)] ?? 0) + 1
        datos.correlativos[String(ano)] = n
        var s = FichaSolicitud(
            numeroRegistro: Self.numero(ano: ano, correlativo: n),
            derecho: derecho, regimen: regimen, fechaCreacion: hoy
        )
        s.eventos = [FichaEvento(fecha: hoy, tipo: .creada)]
        datos.solicitudes.append(s)
        try persistir()
        return s
    }

    static func numero(ano: Int, correlativo: Int) -> String {
        "\(ano)/" + String(repeating: "0", count: max(0, 4 - String(correlativo).count)) + String(correlativo)
    }

    func guardar(_ solicitud: FichaSolicitud) throws {
        let i = try indice(solicitud.id)
        datos.solicitudes[i] = solicitud
        try persistir()
    }

    func eliminar(id: UUID) throws {
        datos.solicitudes.removeAll { $0.id == id }
        try persistir()
    }

    func borrarTodo() throws {
        datos = Guardado()
        try persistir()
    }

    // MARK: Transiciones

    func marcarEnviada(id: UUID, fecha: Date) throws {
        let i = try indice(id)
        guard datos.solicitudes[i].estado == .borrador else { throw ErrorAcuse.transicionInvalida }
        datos.solicitudes[i].estado = .enviada
        datos.solicitudes[i].fechaEnvio = fecha
        datos.solicitudes[i].fechaBase = fecha
        datos.solicitudes[i].eventos.append(FichaEvento(fecha: fecha, tipo: .enviada))
        try persistir()
    }

    func anotarRespuesta(id: UUID, tipo: TipoRespuesta, fecha: Date, nota: String) throws {
        let i = try indice(id)
        guard datos.solicitudes[i].estado == .enviada || datos.solicitudes[i].estado == .esperandoUsuario
        else { throw ErrorAcuse.transicionInvalida }
        switch tipo {
        case .satisfactoria, .insatisfactoria:
            datos.solicitudes[i].estado = .respondida
            datos.solicitudes[i].resultado = tipo == .satisfactoria ? .satisfactoria : .insatisfactoria
            let texto = [L("respuesta.\(tipo.rawValue).titulo"), nota].filter { !$0.isEmpty }.joined(separator: ". ")
            datos.solicitudes[i].eventos.append(FichaEvento(fecha: fecha, tipo: .respuesta, nota: texto))
        case .pidenIdentificacion:
            datos.solicitudes[i].estado = .esperandoUsuario
            datos.solicitudes[i].eventos.append(FichaEvento(fecha: fecha, tipo: .pidenIdentificacion, nota: nota))
        case .pidenAclaracion:
            datos.solicitudes[i].estado = .esperandoUsuario
            datos.solicitudes[i].eventos.append(FichaEvento(fecha: fecha, tipo: .pidenAclaracion, nota: nota))
        case .prorroga:
            datos.solicitudes[i].prorrogada = true
            datos.solicitudes[i].eventos.append(FichaEvento(fecha: fecha, tipo: .prorrogaComunicada, nota: nota))
        }
        try persistir()
    }

    func anotarContestacionDelUsuario(id: UUID, fecha: Date) throws {
        let i = try indice(id)
        guard datos.solicitudes[i].estado == .esperandoUsuario else { throw ErrorAcuse.transicionInvalida }
        datos.solicitudes[i].estado = .enviada
        datos.solicitudes[i].fechaBase = fecha
        datos.solicitudes[i].eventos.append(FichaEvento(fecha: fecha, tipo: .usuarioContesta))
        try persistir()
    }

    func anotarEvento(id: UUID, tipo: TipoEvento, fecha: Date, nota: String) throws {
        let i = try indice(id)
        datos.solicitudes[i].eventos.append(FichaEvento(fecha: fecha, tipo: tipo, nota: nota))
        try persistir()
    }

    func cerrar(id: UUID, fecha: Date) throws {
        let i = try indice(id)
        guard datos.solicitudes[i].estado == .enviada || datos.solicitudes[i].estado == .respondida
        else { throw ErrorAcuse.transicionInvalida }
        if datos.solicitudes[i].estado == .enviada, datos.solicitudes[i].resultado == nil {
            datos.solicitudes[i].resultado = .sinRespuesta
        }
        datos.solicitudes[i].estado = .cerrada
        datos.solicitudes[i].recordatorioActivo = false
        datos.solicitudes[i].eventos.append(FichaEvento(fecha: fecha, tipo: .cerrada))
        try persistir()
    }

    func reabrir(id: UUID, fecha: Date) throws {
        let i = try indice(id)
        guard datos.solicitudes[i].estado == .cerrada else { throw ErrorAcuse.transicionInvalida }
        let teniaRespuesta = datos.solicitudes[i].resultado == .satisfactoria
            || datos.solicitudes[i].resultado == .insatisfactoria
        datos.solicitudes[i].estado = teniaRespuesta ? .respondida : .enviada
        if !teniaRespuesta { datos.solicitudes[i].resultado = nil }
        datos.solicitudes[i].eventos.append(FichaEvento(fecha: fecha, tipo: .nota, nota: L("evento.reabierta")))
        try persistir()
    }

    // MARK: Plazos (PLAN.md 6.1)

    /// Mismo día del mes uno o tres meses después (o el último día de ese mes); si cae en
    /// sábado o domingo, pasa al lunes. No cuenta festivos.
    static func vencimiento(fechaBase: Date, prorrogada: Bool, calendario: Calendar) -> Date {
        let inicio = calendario.startOfDay(for: fechaBase)
        var v = calendario.date(byAdding: .month, value: prorrogada ? 3 : 1, to: inicio) ?? inicio
        let diaSemana = calendario.component(.weekday, from: v)
        if diaSemana == 7 {
            v = calendario.date(byAdding: .day, value: 2, to: v) ?? v
        } else if diaSemana == 1 {
            v = calendario.date(byAdding: .day, value: 1, to: v) ?? v
        }
        return v
    }

    func plazo(de solicitud: FichaSolicitud, hoy: Date) -> InfoPlazo {
        guard solicitud.estado == .enviada, let base = solicitud.fechaBase else {
            return InfoPlazo(estado: .sinPlazo, vencimiento: nil)
        }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let v = Self.vencimiento(fechaBase: base, prorrogada: solicitud.prorrogada, calendario: cal)
        let dias = cal.dateComponents([.day], from: cal.startOfDay(for: hoy), to: v).day ?? 0
        if dias > 0 { return InfoPlazo(estado: .enPlazo, vencimiento: v, dias: dias) }
        if dias == 0 { return InfoPlazo(estado: .venceHoy, vencimiento: v, dias: 0) }
        return InfoPlazo(estado: .vencida, vencimiento: v, dias: -dias)
    }

    // MARK: Perfil

    func perfil() -> FichaPerfil? { datos.perfil }

    func guardarPerfil(_ perfil: FichaPerfil?) throws {
        datos.perfil = perfil
        try persistir()
    }

    // MARK: Directorio

    func buscarEmpresas(_ consulta: String, pais: String?) async -> [FichaEmpresa] {
        guard empresasDePrueba else { return [] }
        let todas = [
            FichaEmpresa(slug: "ejemplo-telecom", nombre: "Ejemplo Telecom, S.A.", marcas: ["Ejemplo Móvil"],
                         correo: "privacidad@example.com", direccion: "Calle Falsa 123, 28080 Madrid"),
            FichaEmpresa(slug: "muestra-banco", nombre: "Banco de Muestra", marcas: [],
                         correo: "dpo@example.org", direccion: nil, necesitaID: true),
        ]
        let q = Self.normalizar(consulta)
        guard !q.isEmpty else { return todas }
        return todas.filter { e in
            Self.normalizar(e.nombre).contains(q) || e.marcas.contains { Self.normalizar($0).contains(q) }
        }
    }

    static func normalizar(_ texto: String) -> String {
        texto.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func metaDirectorio() -> MetaDirectorio? { nil }

    // MARK: Cartas

    func redactar(_ contexto: ContextoCarta) throws -> Carta {
        guard !contexto.remitente.nombre.trimmingCharacters(in: .whitespaces).isEmpty else {
            throw ErrorAcuse.plantilla("nombre")
        }
        guard !contexto.destinatarioNombre.trimmingCharacters(in: .whitespaces).isEmpty else {
            throw ErrorAcuse.plantilla("destinatario")
        }
        return CartasProvisionales.carta(contexto)
    }

    func redactarReiteracion(de solicitud: FichaSolicitud, remitente: FichaPerfil, hoy: Date) throws -> Carta {
        CartasProvisionales.reiteracion(solicitud, remitente: remitente, hoy: hoy)
    }
}
