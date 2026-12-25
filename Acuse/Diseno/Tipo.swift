import CoreText
import SwiftUI
import UIKit

/// Escala tipográfica de DISENO.md 4.2.
enum EstiloTipo: CaseIterable, Sendable {
    case titular, titulo, subtitulo, cuerpo, cuerpoFuerte, carta, nota
    case dato, datoFuerte, etiqueta, boton, cifra, cifraMini

    var tamano: CGFloat {
        switch self {
        case .titular: 34
        case .titulo: 24
        case .subtitulo: 20
        case .cuerpo, .cuerpoFuerte: 17
        case .carta: 16
        case .nota: 15
        case .dato, .datoFuerte, .boton: 15
        case .etiqueta: 12
        case .cifra: 56
        case .cifraMini: 22
        }
    }

    /// Peso en el eje `wght` de Newsreader. No se usa en la mono.
    var peso: CGFloat {
        switch self {
        case .titular: 500
        case .titulo, .subtitulo: 600
        case .cuerpoFuerte: 650
        default: 400
        }
    }

    var cursiva: Bool { self == .nota }

    var mono: Bool {
        switch self {
        case .dato, .datoFuerte, .etiqueta, .boton, .cifra, .cifraMini: true
        default: false
        }
    }

    var monoMedium: Bool {
        switch self {
        case .datoFuerte, .etiqueta, .boton, .cifra, .cifraMini: true
        default: false
        }
    }

    /// Tracking en em.
    var tracking: CGFloat {
        switch self {
        case .titular: -0.01
        case .etiqueta: 0.08
        case .boton: 0.06
        case .cifra: -0.02
        default: 0
        }
    }

    /// Interlínea extra en puntos al tamaño base.
    var interlinea: CGFloat {
        switch self {
        case .titulo, .subtitulo, .etiqueta: 2
        case .cuerpo, .cuerpoFuerte: 5
        case .carta: 7
        case .nota, .dato, .datoFuerte: 3
        default: 0
        }
    }

    var mayusculas: Bool { self == .etiqueta || self == .boton }

    var relativoA: Font.TextStyle {
        switch self {
        case .titular, .cifra: .largeTitle
        case .titulo: .title2
        case .subtitulo, .cifraMini: .title3
        case .cuerpo, .cuerpoFuerte, .carta: .body
        case .nota: .footnote
        case .dato, .datoFuerte: .subheadline
        case .etiqueta: .caption
        case .boton: .callout
        }
    }
}

/// Fuentes de la app. Los cuatro nombres PostScript se comprueban en `FuentesTests`.
enum Tipo {
    static let serif = "Newsreader16pt-Regular"
    static let serifCursiva = "Newsreader16pt-Italic"
    static let mono = "IBMPlexMono-Regular"
    static let monoMedium = "IBMPlexMono-Medium"

    static let ejePeso = 0x7767_6874    // 'wght'
    static let ejeOptico = 0x6F70_737A  // 'opsz'

    /// Newsreader es variable: peso y tamaño óptico se piden por eje.
    static func uiNewsreader(_ tam: CGFloat, peso: CGFloat, cursiva: Bool = false) -> UIFont {
        let base = UIFontDescriptor(name: cursiva ? serifCursiva : serif, size: tam)
        let ejes: [NSNumber: NSNumber] = [
            NSNumber(value: ejePeso): NSNumber(value: Double(peso)),
            NSNumber(value: ejeOptico): NSNumber(value: Double(min(max(tam, 6), 72))),
        ]
        let desc = base.addingAttributes([
            UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): ejes
        ])
        return UIFont(descriptor: desc, size: tam)
    }

    static func newsreader(_ tam: CGFloat, peso: CGFloat, cursiva: Bool = false) -> Font {
        let f = uiNewsreader(tam, peso: peso, cursiva: cursiva)
        // Si la fuente no está registrada, UIFont devuelve otra familia: serif del sistema.
        guard f.familyName.hasPrefix("Newsreader") else {
            let reserva = Font.system(size: tam, weight: peso >= 600 ? .semibold : .regular, design: .serif)
            return cursiva ? reserva.italic() : reserva
        }
        return Font(f as CTFont)
    }

    static func uiPlex(_ tam: CGFloat, medium: Bool) -> UIFont {
        UIFont(name: medium ? monoMedium : mono, size: tam)
            ?? UIFont.monospacedSystemFont(ofSize: tam, weight: medium ? .medium : .regular)
    }

    static func plex(_ tam: CGFloat, medium: Bool) -> Font {
        guard UIFont(name: medium ? monoMedium : mono, size: tam) != nil else {
            return .system(size: tam, weight: medium ? .medium : .regular, design: .monospaced)
        }
        return .custom(medium ? monoMedium : mono, fixedSize: tam)
    }

    static func fuente(_ estilo: EstiloTipo, tam: CGFloat) -> Font {
        estilo.mono
            ? plex(tam, medium: estilo.monoMedium)
            : newsreader(tam, peso: estilo.peso, cursiva: estilo.cursiva)
    }
}

/// Aplica un estilo de la escala. El tamaño lo escala `@ScaledMetric` (Tipo dinámico).
struct TextoAcuse: ViewModifier {
    let estilo: EstiloTipo
    @ScaledMetric private var tam: CGFloat

    init(_ estilo: EstiloTipo) {
        self.estilo = estilo
        _tam = ScaledMetric(wrappedValue: estilo.tamano, relativeTo: estilo.relativoA)
    }

    func body(content: Content) -> some View {
        content
            .font(Tipo.fuente(estilo, tam: tam))
            .tracking(estilo.tracking * tam)
            .lineSpacing(estilo.interlinea * tam / estilo.tamano)
            .textCase(estilo.mayusculas ? .uppercase : nil)
    }
}

extension View {
    func texto(_ estilo: EstiloTipo) -> some View { modifier(TextoAcuse(estilo)) }

    /// Estilo de la escala con color, para el caso habitual.
    func texto(_ estilo: EstiloTipo, _ color: Color) -> some View {
        modifier(TextoAcuse(estilo)).foregroundStyle(color)
    }
}
