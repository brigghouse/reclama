import SwiftUI

/// En qué punto está el plazo de una solicitud.
enum Aspecto: Equatable, Sendable {
    case enPlazo(dias: Int, vence: Date)
    case venceHoy(vence: Date)
    case vencida(dias: Int, vence: Date)
    case enPausa
    case sinPlazo
    case cerrada(fecha: Date?)

    /// Frase completa: VoiceOver y detalle.
    var frase: String {
        switch self {
        case let .enPlazo(dias, _): LP("plazo.quedan", dias)
        case .venceHoy: L("plazo.hoy")
        case let .vencida(dias, _): LP("plazo.vencida", dias)
        case .enPausa: L("plazo.pausa")
        case .sinPlazo: L("plazo.sinPlazo")
        case .cerrada: L("plazo.cerrada")
        }
    }

    /// Segunda frase: «Vence el viernes, 15 de enero de 2027.»
    var fraseFecha: String? {
        switch self {
        case let .enPlazo(_, v): L("plazo.vence", Fechas.larga(v))
        case let .vencida(_, v): L("plazo.vencio", Fechas.larga(v))
        case let .cerrada(f): f.map { L("plazo.cerradaEl", Fechas.larga($0)) }
        default: nil
        }
    }

    var pasado: Bool {
        switch self {
        case .venceHoy, .vencida: true
        default: false
        }
    }
}

/// La idea visual de Acuse: lo que queda del plazo, como un anillo que se vacía, con los días
/// dentro. Pequeño en la lista y grande en la solicitud. Sin plazo en curso enseña un símbolo.
struct AnilloPlazo: View {
    let aspecto: Aspecto
    /// Parte del plazo que queda, de 0 a 1.
    var restante: Double = 0
    var grande = false

    @ScaledMetric(relativeTo: .body) private var base: CGFloat = 46
    @Environment(\.colorScheme) private var esquema

    private var lado: CGFloat { grande ? min(base * 3.1, 200) : min(base, 84) }
    private var grosor: CGFloat { grande ? 11 : 4 }

    var body: some View {
        ZStack {
            switch aspecto {
            case let .enPlazo(dias, _):
                arco(max(restante, 0.02), Color.accentColor)
                cifra(dias, rotulo: LP("plazo.dias", dias))
            case .venceHoy:
                arco(0.02, Color.alerta)
                Text(L("plazo.hoyCorto"))
                    .font(.system(size: lado * (grande ? 0.24 : 0.3), weight: .semibold))
                    .foregroundStyle(Color.alerta)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .padding(.horizontal, grosor + 2)
            case let .vencida(dias, _):
                if grande {
                    arco(1, Color.alerta)
                    cifra(dias, rotulo: LP("plazo.tarde", dias)).foregroundStyle(Color.alerta)
                } else {
                    Circle().fill(Color.alerta)
                    simbolo("exclamationmark", esquema == .dark ? Color.black : Color.white)
                }
            case .enPausa:
                fondo
                simbolo("pause.fill", Color.secundario)
            case .sinPlazo:
                fondo
                simbolo("pencil", Color.secundario)
            case .cerrada:
                fondo
                simbolo("checkmark", Color.accentColor)
            }
        }
        .frame(width: lado, height: lado)
        .accessibilityHidden(true)
    }

    private var fondo: some View { Circle().fill(Color(.tertiarySystemFill)) }

    private func arco(_ parte: Double, _ color: Color) -> some View {
        ZStack {
            Circle().stroke(Color(.tertiarySystemFill), lineWidth: grosor)
            Circle()
                .trim(from: 0, to: min(parte, 1))
                .stroke(color, style: StrokeStyle(lineWidth: grosor, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(grosor / 2)
    }

    private func cifra(_ n: Int, rotulo: String) -> some View {
        VStack(spacing: 0) {
            Text(verbatim: "\(n)")
                .font(.system(size: lado * 0.38, weight: .semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            if grande {
                Text(rotulo).font(.system(size: lado * 0.115)).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .padding(.horizontal, grosor + 3)
    }

    private func simbolo(_ nombre: String, _ color: Color) -> some View {
        Image(systemName: nombre)
            .font(.system(size: lado * 0.38, weight: .semibold))
            .foregroundStyle(color)
    }
}
