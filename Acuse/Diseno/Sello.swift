import SwiftUI

/// Dibuja `texto` sobre una circunferencia. El contexto ya está trasladado al centro.
/// `arriba == true`: centrado en las 12. `false`: centrado en las 6, legible de izquierda a derecha.
private func textoEnArco(
    _ texto: String, radio: CGFloat, fuente: Font, separacion: CGFloat,
    tinta: Color, arriba: Bool, en ctx: GraphicsContext
) {
    let glifos = texto.map { ctx.resolve(Text(String($0)).font(fuente).foregroundStyle(tinta)) }
    let anchos = glifos.map { $0.measure(in: CGSize(width: 400, height: 400)).width + separacion }
    var angulo = -anchos.reduce(0, +) / 2 / radio
    for (glifo, ancho) in zip(glifos, anchos) {
        let medio = angulo + ancho / 2 / radio
        var c = ctx
        c.rotate(by: .radians(Double(arriba ? medio : -medio)))
        c.draw(glifo, at: CGPoint(x: 0, y: arriba ? -radio : radio), anchor: .center)
        angulo += ancho / radio
    }
}

/// Desgaste del caucho: presión desigual, calvas y motas, borradas de la capa (DISENO.md 7.3).
private func desgastar(
    _ capa: inout GraphicsContext, azar az: inout Azar, u: Double,
    anguloPresion: Double, radioCalvas: Double, radioMotas: Double, alcance lado: Double
) {
    capa.blendMode = .destinationOut
    let rad = anguloPresion * .pi / 180
    let dir = CGPoint(x: cos(rad) * lado, y: sin(rad) * lado)
    capa.fill(
        Path(CGRect(x: -lado, y: -lado, width: lado * 2, height: lado * 2)),
        with: .linearGradient(
            Gradient(colors: [Color.black.opacity(0), Color.black.opacity(0.28)]),
            startPoint: CGPoint(x: -dir.x, y: -dir.y),
            endPoint: dir
        )
    )
    for _ in 0..<3 {
        let ancho = az.entre(10, 22) * u
        let alto = az.entre(2, 5) * u
        let r = az.siguiente().squareRoot() * radioCalvas * u
        let a = az.siguiente() * 2 * .pi
        let giro = az.siguiente() * 180
        var c = capa
        c.translateBy(x: cos(a) * r, y: sin(a) * r)
        c.rotate(by: .degrees(giro))
        c.fill(
            Path(ellipseIn: CGRect(x: -ancho / 2, y: -alto / 2, width: ancho, height: alto)),
            with: .color(Color.black.opacity(0.45))
        )
    }
    for _ in 0..<90 {
        let radio = az.entre(0.4, 1.6) * u
        let r = az.siguiente().squareRoot() * radioMotas * u
        let a = az.siguiente() * 2 * .pi
        let alfa = az.entre(0.5, 1.0)
        capa.fill(
            Path(ellipseIn: CGRect(x: cos(a) * r - radio, y: sin(a) * r - radio, width: radio * 2, height: radio * 2)),
            with: .color(Color.black.opacity(alfa))
        )
    }
}

/// Sello circular de registro, en bermellón (DISENO.md 7.2). Certifica la anotación del
/// usuario, no la recepción: la leyenda es «REGISTRADA» y la orla lleva el nombre de la app.
struct SelloRegistro: View {
    let numero: String
    let fecha: Date
    let articulo: Int
    var lado: CGFloat = 148

    @Environment(\.accessibilityReduceTransparency) private var reducirTransparencia
    @Environment(\.colorSchemeContrast) private var contraste

    var body: some View {
        let limpio = reducirTransparencia || contraste == .increased
        let leyenda = L("sello.registrada")
        let orla = L("sello.orla")
        let textoFecha = Fechas.sello(fecha)
        let pie = L("sello.articulo", articulo)
        let tinta = Color.bermellon
        Canvas { ctx, size in
            let d = min(size.width, size.height)
            let u = d / 132
            var az = Azar(texto: numero)
            let giro = ParametrosSello.giro(&az)
            let dx = CGFloat(az.entre(-3, 3)) * u
            let dy = CGFloat(az.entre(-3, 3)) * u
            let anguloPresion = az.siguiente() * 360
            ctx.translateBy(x: size.width / 2 + dx, y: size.height / 2 + dy)
            ctx.rotate(by: .degrees(giro))
            ctx.drawLayer { capa in
                capa.opacity = limpio ? 1 : 0.88
                func aro(_ r: CGFloat, _ trazo: CGFloat) {
                    capa.stroke(
                        Path(ellipseIn: CGRect(x: -r * u, y: -r * u, width: 2 * r * u, height: 2 * r * u)),
                        with: .color(tinta), lineWidth: trazo * u
                    )
                }
                aro(63, 3)
                aro(57, 1)
                aro(40, 1)
                textoEnArco(leyenda, radio: 48.5 * u, fuente: Tipo.plex(9 * u, medium: true),
                            separacion: 1.5 * u, tinta: tinta, arriba: true, en: capa)
                textoEnArco(orla, radio: 48.5 * u, fuente: Tipo.plex(7.5 * u, medium: true),
                            separacion: 1 * u, tinta: tinta, arriba: false, en: capa)
                let signos: [CGFloat] = [-1, 1]
                for signo in signos {
                    capa.fill(
                        Path(ellipseIn: CGRect(x: signo * 48.5 * u - 1.5 * u, y: -1.5 * u, width: 3 * u, height: 3 * u)),
                        with: .color(tinta)
                    )
                    // Cuerda de la franja de fecha, recortada al círculo central (radio 40u).
                    let media = CGFloat((40.0 * 40.0 - 11.0 * 11.0).squareRoot()) * u
                    var cuerda = Path()
                    cuerda.move(to: CGPoint(x: -media, y: signo * 11 * u))
                    cuerda.addLine(to: CGPoint(x: media, y: signo * 11 * u))
                    capa.stroke(cuerda, with: .color(tinta), lineWidth: 1.5 * u)
                }
                func rotular(_ s: String, _ tam: CGFloat, _ y: CGFloat) {
                    capa.draw(
                        capa.resolve(Text(s).font(Tipo.plex(tam * u, medium: true)).foregroundStyle(tinta)),
                        at: CGPoint(x: 0, y: y * u), anchor: .center
                    )
                }
                rotular(textoFecha, 10.5, 0)
                rotular(numero, 8.5, -23)
                rotular(pie, 8.5, 23)
                if !limpio {
                    desgastar(&capa, azar: &az, u: Double(u), anguloPresion: anguloPresion,
                              radioCalvas: 60, radioMotas: 64, alcance: Double(d))
                }
            }
        }
        .frame(width: lado, height: lado)
        .accessibilityElement()
        .accessibilityLabel(L("sello.accesible", numero, Fechas.media(fecha), articulo))
        .accessibilityAddTraits(.isImage)
    }
}

/// Sellos rectangulares 3:1 (DISENO.md 7.1 y 7.3): «FUERA DE PLAZO» en tinta negra con doble
/// borde; «CONTESTADA» y «ARCHIVADA» en azul calco con borde simple.
struct SelloRectangular: View {
    enum Clase { case fueraDePlazo, contestada, archivada }

    let clase: Clase
    let numero: String
    var fecha: Date?
    var ancho: CGFloat = 132

    @Environment(\.accessibilityReduceTransparency) private var reducirTransparencia
    @Environment(\.colorSchemeContrast) private var contraste

    private var leyenda: String {
        switch clase {
        case .fueraDePlazo: L("sello.fueraDePlazo")
        case .contestada: L("sello.contestada")
        case .archivada: L("sello.archivada")
        }
    }

    var body: some View {
        let limpio = reducirTransparencia || contraste == .increased
        let leyenda = self.leyenda
        let tinta: Color = clase == .fueraDePlazo ? .tinta : .azulCalco
        let doble = clase == .fueraDePlazo
        let textoFecha = fecha.map(Fechas.sello)
        // Giro de signo contrario al del sello de registro de esa solicitud, 2°–6°.
        let giroRegistro = ParametrosSello(numero: numero).giro
        Canvas { ctx, size in
            let u = size.width / 148
            var az = Azar(texto: numero + "/" + leyenda)
            let magnitud = az.entre(2, 6)
            let anguloPresion = az.siguiente() * 360
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.rotate(by: .degrees(giroRegistro < 0 ? magnitud : -magnitud))
            ctx.drawLayer { capa in
                capa.opacity = limpio ? 1 : 0.88
                let marco = CGRect(x: -66 * u, y: -22 * u, width: 132 * u, height: 44 * u)
                if doble {
                    capa.stroke(Path(marco.insetBy(dx: 1.5 * u, dy: 1.5 * u)), with: .color(tinta), lineWidth: 3 * u)
                    capa.stroke(Path(marco.insetBy(dx: 7.5 * u, dy: 7.5 * u)), with: .color(tinta), lineWidth: 1 * u)
                } else {
                    capa.stroke(Path(marco.insetBy(dx: u, dy: u)), with: .color(tinta), lineWidth: 2 * u)
                }
                let largo = leyenda.count > 10
                let cuerpo: CGFloat = (largo ? 11 : 15) * u
                let resuelto = capa.resolve(
                    Text(leyenda)
                        .font(Tipo.plex(cuerpo, medium: true))
                        .tracking(2 * u)
                        .foregroundStyle(tinta)
                )
                capa.draw(resuelto, at: CGPoint(x: 0, y: textoFecha == nil ? 0 : -5 * u), anchor: .center)
                if let textoFecha {
                    capa.draw(
                        capa.resolve(Text(textoFecha).font(Tipo.plex(8.5 * u, medium: true)).foregroundStyle(tinta)),
                        at: CGPoint(x: 0, y: 11 * u), anchor: .center
                    )
                }
                if !limpio {
                    desgastar(&capa, azar: &az, u: Double(u), anguloPresion: anguloPresion,
                              radioCalvas: 40, radioMotas: 66, alcance: Double(size.width))
                }
            }
        }
        .frame(width: ancho, height: ancho * 64 / 148)
        .accessibilityElement()
        .accessibilityLabel(leyenda)
        .accessibilityAddTraits(.isImage)
    }
}

/// Hueco del sello en un borrador: círculo discontinuo con «SIN SELLO».
struct SelloVacio: View {
    var lado: CGFloat = 148

    var body: some View {
        Circle()
            .strokeBorder(Color.reglaFuerte, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            .overlay(Text(L("sello.sinSello")).texto(.etiqueta, .tinta2))
            .frame(width: lado, height: lado)
            .accessibilityElement(children: .combine)
    }
}
