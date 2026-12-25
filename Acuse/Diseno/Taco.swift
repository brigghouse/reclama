import SwiftUI

/// Lo que enseña el taco de calendario (DISENO.md 8).
enum AspectoTaco: Equatable, Sendable {
    case enPlazo(dias: Int, vence: Date)
    case venceHoy(vence: Date)
    case vencida(dias: Int, vence: Date)
    case enPausa
    case sinPlazo
    case cerrada(fecha: Date?)

    /// Frase completa para VoiceOver y para el modo de tipo grande.
    var frase: String {
        switch self {
        case let .enPlazo(dias, _): LP("taco.frase.quedan", dias)
        case .venceHoy: L("taco.frase.hoy")
        case let .vencida(dias, _): LP("taco.frase.vencida", dias)
        case .enPausa: L("taco.frase.pausa")
        case .sinPlazo: L("taco.frase.sinPlazo")
        case .cerrada: L("taco.frase.cerrada")
        }
    }

    var fecha: Date? {
        switch self {
        case let .enPlazo(_, v), let .venceHoy(v), let .vencida(_, v): v
        case let .cerrada(f): f
        default: nil
        }
    }

    /// Segunda frase: «Vence el viernes, 15 de enero de 2027.»
    var fraseFecha: String? {
        switch self {
        case let .enPlazo(_, v), let .venceHoy(v): L("taco.frase.vence", Fechas.larga(v))
        case let .vencida(_, v): L("taco.frase.vencio", Fechas.larga(v))
        case let .cerrada(f): f.map { L("taco.frase.cerradaEl", Fechas.larga($0)) }
        default: nil
        }
    }

    var accesible: String {
        var partes = [frase]
        if let fraseFecha { partes.append(fraseFecha) }
        switch self {
        case .enPlazo, .venceHoy, .vencida: partes.append(L("taco.orientativa"))
        default: break
        }
        return partes.joined(separator: " ")
    }

    var invertido: Bool { if case .vencida = self { true } else { false } }
}

/// Rayado diagonal a 45° del taco en pausa: líneas de 1 pt cada 8 pt.
private struct Rayado: View {
    var body: some View {
        Canvas { ctx, size in
            var x = -size.height
            var trazo = Path()
            while x < size.width {
                trazo.move(to: CGPoint(x: x, y: size.height))
                trazo.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += 8
            }
            ctx.stroke(trazo, with: .color(.regla), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

/// Dos barras verticales: pausa.
private struct BarrasPausa: View {
    var alto: CGFloat = 32
    var body: some View {
        HStack(spacing: alto * 10 / 32) {
            Rectangle().fill(Color.tinta2).frame(width: alto / 4, height: alto)
            Rectangle().fill(Color.tinta2).frame(width: alto / 4, height: alto)
        }
        .accessibilityHidden(true)
    }
}

/// Taco grande de 124 × 148 pt (P6 y estado vacío de P1).
struct TacoGrande: View {
    let aspecto: AspectoTaco
    var prorrogada = false

    @ScaledMetric(relativeTo: .title) private var factor: CGFloat = 1

    private var e: CGFloat { min(factor, 1.3) }
    private var tintaCuerpo: Color { aspecto.invertido ? .papel : .tinta }
    private var apagado: Bool {
        switch aspecto {
        case .sinPlazo, .cerrada: true
        default: false
        }
    }
    private var colorMarco: Color { apagado ? .reglaFuerte : .tinta }

    private var rotulo: String {
        switch aspecto {
        case let .enPlazo(dias, _): LP("taco.quedan", dias)
        case .venceHoy: L("taco.vence")
        case .vencida: L("taco.hace")
        case .enPausa: L("taco.plazo")
        case .sinPlazo: L("taco.plazo")
        case .cerrada: L("taco.cerrada")
        }
    }

    private var hojas: Int {
        if case let .enPlazo(dias, _) = aspecto {
            return dias > 14 ? 3 : (dias >= 8 ? 2 : 1)
        }
        return 0
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                // Lomo con dos taladros.
                ZStack {
                    Rectangle().fill(colorMarco)
                    HStack {
                        Circle().fill(Color.papel).frame(width: 6 * e, height: 6 * e)
                        Spacer()
                        Circle().fill(Color.papel).frame(width: 6 * e, height: 6 * e)
                    }
                    .padding(.horizontal, 25 * e)
                }
                .frame(height: 14 * e)
                cuerpo
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background {
                        if aspecto.invertido {
                            Color.tinta
                        } else if aspecto == .enPausa {
                            ZStack { Color.hoja; Rayado() }
                        } else {
                            Color.hoja
                        }
                    }
            }
            .frame(width: 124 * e, height: 148 * e)
            .overlay(
                Rectangle().strokeBorder(
                    colorMarco,
                    style: StrokeStyle(lineWidth: 1.5, dash: aspecto == .sinPlazo ? [5, 4] : [])
                )
            )
            // Hojas que quedan en el taco.
            ForEach(0..<hojas, id: \.self) { i in
                Rectangle()
                    .fill(Color.tinta)
                    .frame(width: 124 * e - CGFloat(i + 1) * 6, height: 1.5)
                    .padding(.top, 1.5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(aspecto.accesible)
        .accessibilityIdentifier("taco.grande")
    }

    @ViewBuilder private var cuerpo: some View {
        VStack(spacing: 2 * e) {
            Text(rotulo)
                .font(Tipo.plex(12 * e, medium: true))
                .tracking(0.96 * e)
                .foregroundStyle(aspecto.invertido ? Color.papel : Color.tinta2)
                .padding(.top, 8 * e)
            Spacer(minLength: 0)
            switch aspecto {
            case let .enPlazo(dias, _), let .vencida(dias, _):
                Text(verbatim: "\(dias)")
                    .font(Tipo.plex(56 * e, medium: true))
                    .tracking(-1.1 * e)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .foregroundStyle(tintaCuerpo)
                Text(LP("taco.dias", dias))
                    .font(Tipo.plex(12 * e, medium: true))
                    .tracking(0.96 * e)
                    .foregroundStyle(tintaCuerpo)
            case .venceHoy:
                Text(L("taco.hoy"))
                    .font(Tipo.plex(40 * e, medium: true))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .foregroundStyle(tintaCuerpo)
            case .enPausa:
                BarrasPausa(alto: 32 * e)
                Text(L("taco.enPausa"))
                    .font(Tipo.plex(12 * e, medium: true))
                    .tracking(0.96 * e)
                    .foregroundStyle(Color.tinta)
                    .padding(.top, 4 * e)
            case .sinPlazo, .cerrada:
                Text(verbatim: "—")
                    .font(Tipo.plex(56 * e, medium: true))
                    .foregroundStyle(Color.tinta2)
            }
            Spacer(minLength: 0)
            if let fecha = aspecto.fecha {
                Rectangle()
                    .fill(aspecto.invertido ? Color.papel.opacity(0.4) : Color.regla)
                    .frame(height: 1)
                    .padding(.horizontal, 12 * e)
                Text(Fechas.taco(fecha))
                    .font(Tipo.plex(15 * e, medium: false))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(apagado ? Color.tinta2 : tintaCuerpo)
                    .padding(.bottom, 8 * e)
                    .padding(.top, 2 * e)
            } else {
                Color.clear.frame(height: 8 * e)
            }
        }
        .padding(.horizontal, 6 * e)
    }
}

/// Taco de fila de 56 × 60 pt (P1).
struct TacoFila: View {
    let aspecto: AspectoTaco

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.tinta).frame(height: 6)
            VStack(spacing: 0) {
                switch aspecto {
                case let .enPlazo(dias, _), let .vencida(dias, _):
                    Text(verbatim: "\(dias)")
                        .font(Tipo.plex(22, medium: true))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text(LP("taco.dias", dias))
                        .font(Tipo.plex(11, medium: true))
                        .tracking(0.9)
                case .venceHoy:
                    Text(L("taco.hoy"))
                        .font(Tipo.plex(15, medium: true))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                case .enPausa:
                    BarrasPausa(alto: 20)
                default:
                    Text(verbatim: "—").font(Tipo.plex(22, medium: true))
                }
            }
            .foregroundStyle(aspecto.invertido ? Color.papel : Color.tinta)
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if aspecto.invertido {
                    Color.tinta
                } else if aspecto == .enPausa {
                    ZStack { Color.hoja; Rayado() }
                } else {
                    Color.hoja
                }
            }
        }
        .frame(width: 56, height: 60)
        .overlay(Rectangle().strokeBorder(Color.tinta, lineWidth: 1))
        .accessibilityHidden(true)
    }
}
