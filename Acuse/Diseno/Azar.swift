import Foundation

/// Generador determinista del sello (DISENO.md 7.3): semilla FNV-1a de 64 bits sobre el texto
/// y SplitMix64. La misma solicitud da siempre el mismo sello.
struct Azar: Sendable {
    private var s: UInt64

    init(texto: String) {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in texto.utf8 {
            h ^= UInt64(b)
            h = h &* 0x0000_0100_0000_01b3
        }
        s = h
    }

    /// `Double` en [0, 1).
    mutating func siguiente() -> Double {
        s = s &+ 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / Double(UInt64(1) << 53)
    }

    mutating func entre(_ a: Double, _ b: Double) -> Double {
        a + siguiente() * (b - a)
    }
}

/// Parámetros de un sello de registro, en el orden de extracción fijado por el diseño.
struct ParametrosSello: Sendable, Equatable {
    let giro: Double
    let dx: Double
    let dy: Double
    let anguloPresion: Double

    /// Giro en grados en [-7, 5], nunca más plano que 1,5°.
    static func giro(_ az: inout Azar) -> Double {
        var g = -7 + az.siguiente() * 12
        if abs(g) < 1.5 { g = g < 0 ? -1.5 : 1.5 }
        return g
    }

    init(numero: String) {
        var az = Azar(texto: numero)
        giro = Self.giro(&az)
        dx = az.entre(-3, 3)
        dy = az.entre(-3, 3)
        anguloPresion = az.siguiente() * 360
    }
}
