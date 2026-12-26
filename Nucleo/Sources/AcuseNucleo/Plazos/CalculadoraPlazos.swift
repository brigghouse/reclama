import Foundation

/// Situación del plazo de respuesta de una solicitud. No se guarda: se calcula.
public enum EstadoDePlazo: String, Sendable, Equatable {
    case enPlazo
    case venceHoy
    case vencida
    case sinPlazo
}

/// Resultado del cálculo para una fecha base y un «hoy» dados.
public struct Plazo: Equatable, Sendable {
    /// 00:00 del día de vencimiento en la zona horaria del calendario.
    public let vencimiento: Date
    /// El mismo día del mes siguiente, antes de pasar un fin de semana al lunes.
    public let vencimientoNominal: Date
    public let movidoPorFinDeSemana: Bool
    /// 0 si vence hoy; negativo si ya venció (días de retraso).
    public let diasRestantes: Int
    public let estado: EstadoDePlazo
}

/// Cálculo del vencimiento (PLAN 6.1). Regla del Reglamento 1182/71, art. 3: mismo día del mes siguiente; si no
/// existe, el último día de ese mes; si cae en sábado o domingo, el lunes. No cuenta festivos:
/// la fecha es orientativa y la interfaz debe decirlo.
public struct CalculadoraPlazos: Sendable {
    public let calendario: Calendar

    /// Se usa siempre el calendario gregoriano; del que se pasa solo se conserva la zona horaria.
    public init(calendario: Calendar) {
        var gregoriano = Calendar(identifier: .gregorian)
        gregoriano.timeZone = calendario.timeZone
        gregoriano.locale = Locale(identifier: "en_US_POSIX")
        self.calendario = gregoriano
    }

    public static func gregoriana(zona: TimeZone) -> CalculadoraPlazos {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = zona
        return CalculadoraPlazos(calendario: calendario)
    }

    // MARK: Vencimiento

    /// Vencimiento sin el ajuste de fin de semana.
    public func vencimientoNominal(fechaBase: Date, prorrogada: Bool) -> Date {
        sumarMeses(prorrogada ? 3 : 1, a: fechaBase)
    }

    /// Vencimiento: un mes desde la fecha base (tres si hay prórroga), pasado al lunes si cae
    /// en fin de semana. Devuelve las 00:00 de ese día.
    public func vencimiento(fechaBase: Date, prorrogada: Bool) -> Date {
        pasarALunes(vencimientoNominal(fechaBase: fechaBase, prorrogada: prorrogada))
    }

    /// Último día para que el responsable comunique la prórroga: el fin del primer mes.
    public func limiteAvisoProrroga(fechaBase: Date) -> Date {
        vencimiento(fechaBase: fechaBase, prorrogada: false)
    }

    // MARK: Días restantes

    /// Días naturales entre el inicio del día de `hoy` y el día de vencimiento.
    public func diasRestantes(hasta vencimiento: Date, hoy: Date) -> Int {
        let desde = diaJuliano(hoy)
        let hasta = diaJuliano(vencimiento)
        return hasta - desde
    }

    public func plazo(fechaBase: Date, prorrogada: Bool, hoy: Date) -> Plazo {
        let nominal = vencimientoNominal(fechaBase: fechaBase, prorrogada: prorrogada)
        let final = pasarALunes(nominal)
        let dias = diasRestantes(hasta: final, hoy: hoy)
        let estado: EstadoDePlazo = dias > 0 ? .enPlazo : (dias == 0 ? .venceHoy : .vencida)
        return Plazo(
            vencimiento: final,
            vencimientoNominal: nominal,
            movidoPorFinDeSemana: final != nominal,
            diasRestantes: dias,
            estado: estado
        )
    }

    /// Plazo de una solicitud, o `nil` si ahora mismo no corre: borrador, a la espera de que el
    /// usuario conteste, respondida, cerrada o sin fecha base.
    public func plazo(de solicitud: Solicitud, hoy: Date) -> Plazo? {
        guard solicitud.estado == .enviada, let base = solicitud.fechaBase else { return nil }
        return plazo(fechaBase: base, prorrogada: solicitud.prorrogada, hoy: hoy)
    }

    public func estadoDePlazo(de solicitud: Solicitud, hoy: Date) -> EstadoDePlazo {
        plazo(de: solicitud, hoy: hoy)?.estado ?? .sinPlazo
    }

    // MARK: Aritmética de fechas (sin depender de cómo redondea Foundation en cada plataforma)

    /// Año, mes y día de una fecha en la zona del calendario.
    func componentes(_ fecha: Date) -> (anio: Int, mes: Int, dia: Int) {
        let c = calendario.dateComponents([.year, .month, .day], from: fecha)
        return (c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    /// 00:00 del día indicado en la zona del calendario.
    func fecha(anio: Int, mes: Int, dia: Int) -> Date {
        var c = DateComponents()
        c.year = anio
        c.month = mes
        c.day = dia
        c.hour = 0
        c.minute = 0
        c.second = 0
        // Una medianoche inexistente por cambio de hora la resuelve el calendario hacia delante.
        return calendario.date(from: c) ?? Date(timeIntervalSince1970: 0)
    }

    static func esBisiesto(_ anio: Int) -> Bool {
        (anio % 4 == 0 && anio % 100 != 0) || anio % 400 == 0
    }

    static func diasDelMes(_ mes: Int, anio: Int) -> Int {
        switch mes {
        case 2: return esBisiesto(anio) ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    func sumarMeses(_ meses: Int, a fechaBase: Date) -> Date {
        let (anio, mes, dia) = componentes(fechaBase)
        let indice = (mes - 1) + meses
        let anioDestino = anio + Int((Double(indice) / 12.0).rounded(.down))
        let mesDestino = ((indice % 12) + 12) % 12 + 1
        let diaDestino = min(dia, Self.diasDelMes(mesDestino, anio: anioDestino))
        return fecha(anio: anioDestino, mes: mesDestino, dia: diaDestino)
    }

    func sumarDias(_ dias: Int, a fechaDia: Date) -> Date {
        let (anio, mes, dia) = componentes(fechaDia)
        let (a, m, d) = Self.desdeDiaJuliano(Self.diaJuliano(anio: anio, mes: mes, dia: dia) + dias)
        return fecha(anio: a, mes: m, dia: d)
    }

    /// 0 = lunes … 5 = sábado, 6 = domingo.
    func diaDeLaSemana(_ fechaDia: Date) -> Int {
        let n = diaJuliano(fechaDia)
        return ((n % 7) + 7) % 7
    }

    func pasarALunes(_ fechaDia: Date) -> Date {
        switch diaDeLaSemana(fechaDia) {
        case 5: return sumarDias(2, a: fechaDia)
        case 6: return sumarDias(1, a: fechaDia)
        default: return fechaDia
        }
    }

    func diaJuliano(_ fecha: Date) -> Int {
        let (anio, mes, dia) = componentes(fecha)
        return Self.diaJuliano(anio: anio, mes: mes, dia: dia)
    }

    /// Número de día juliano (calendario gregoriano proléptico). El día 0 módulo 7 es lunes.
    static func diaJuliano(anio: Int, mes: Int, dia: Int) -> Int {
        let a = (14 - mes) / 12
        let y = anio + 4800 - a
        let m = mes + 12 * a - 3
        return dia + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
    }

    static func desdeDiaJuliano(_ n: Int) -> (anio: Int, mes: Int, dia: Int) {
        let a = n + 32044
        let b = (4 * a + 3) / 146097
        let c = a - 146097 * b / 4
        let d = (4 * c + 3) / 1461
        let e = c - 1461 * d / 4
        let m = (5 * e + 2) / 153
        let dia = e - (153 * m + 2) / 5 + 1
        let mes = m + 3 - 12 * (m / 10)
        let anio = 100 * b + d - 4800 + m / 10
        return (anio, mes, dia)
    }
}
