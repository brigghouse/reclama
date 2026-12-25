import SwiftUI

/// Tokens de color de DISENO.md 5.1. Cada uno es un colorset con variante clara y oscura.
/// Ninguna vista de `Pantallas/` define colores por su cuenta.
extension Color {
    static let papel = Color("Papel")
    static let hoja = Color("Hoja")
    static let hundido = Color("Hundido")
    static let seleccion = Color("Seleccion")
    static let tinta = Color("Tinta")
    static let tinta2 = Color("Tinta2")
    static let tinta3 = Color("Tinta3")
    static let regla = Color("Regla")
    static let reglaFuerte = Color("ReglaFuerte")
    static let bermellon = Color("Bermellon")
    static let azulCalco = Color("AzulCalco")
}

/// Texto de ayuda: `Tinta3`, que con «Aumentar contraste» pasa a `Tinta2` (DISENO.md 5.2).
/// No usar sobre `Seleccion`.
private struct TintaDeAyuda: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contraste
    func body(content: Content) -> some View {
        content.foregroundStyle(contraste == .increased ? Color.tinta2 : Color.tinta3)
    }
}

extension View {
    func tintaDeAyuda() -> some View { modifier(TintaDeAyuda()) }
}
