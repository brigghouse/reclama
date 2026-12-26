import CoreText
import UIKit

/// PDF A4 de una carta, para enviarla por correo postal o guardarla (PLAN.md 6.5).
@MainActor
enum PDFCarta {
    /// A4 en puntos.
    static let pagina = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
    static let margen: CGFloat = 64

    static func datos(asunto: String, cuerpo: String, pieFirma: String) -> Data {
        let parrafo = NSMutableParagraphStyle()
        parrafo.lineSpacing = 4
        parrafo.paragraphSpacing = 2
        let normal: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10.5),
            .paragraphStyle: parrafo,
            .foregroundColor: UIColor.black,
        ]
        let fuerte: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10.5, weight: .semibold),
            .paragraphStyle: parrafo,
            .foregroundColor: UIColor.black,
        ]
        let texto = NSMutableAttributedString()
        texto.append(NSAttributedString(string: asunto + "\n\n", attributes: fuerte))
        texto.append(NSAttributedString(string: cuerpo + "\n\n\n\n", attributes: normal))
        texto.append(NSAttributedString(string: "______________________________\n" + pieFirma, attributes: normal))

        let formato = UIGraphicsPDFRendererFormat()
        let render = UIGraphicsPDFRenderer(bounds: pagina, format: formato)
        let marco = CTFramesetterCreateWithAttributedString(texto as CFAttributedString)
        let caja = pagina.insetBy(dx: margen, dy: margen)
        return render.pdfData { contexto in
            var posicion = 0
            var paginas = 0
            repeat {
                contexto.beginPage()
                paginas += 1
                let cg = contexto.cgContext
                cg.saveGState()
                cg.textMatrix = .identity
                cg.translateBy(x: 0, y: pagina.height)
                cg.scaleBy(x: 1, y: -1)
                let trazado = CGPath(rect: caja, transform: nil)
                let cuadro = CTFramesetterCreateFrame(marco, CFRange(location: posicion, length: 0), trazado, nil)
                CTFrameDraw(cuadro, cg)
                cg.restoreGState()
                let visible = CTFrameGetVisibleStringRange(cuadro)
                if visible.length <= 0 { break }
                posicion += visible.length
            } while posicion < texto.length && paginas < 40
        }
    }

    /// Borra los PDF temporales: llevan los datos de quien firma. Se llama al cerrar la hoja de
    /// compartir, al arrancar y en «Borrar todo».
    static func limpiar() {
        let carpeta = FileManager.default.temporaryDirectory
        let ficheros = (try? FileManager.default.contentsOfDirectory(at: carpeta, includingPropertiesForKeys: nil)) ?? []
        for url in ficheros where url.lastPathComponent.hasPrefix("acuse-") && url.pathExtension == "pdf" {
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// Escribe el PDF en la carpeta temporal y devuelve su URL para compartirlo.
    static func fichero(numero: String, asunto: String, cuerpo: String, pieFirma: String) -> URL? {
        let nombre = "acuse-" + numero.replacingOccurrences(of: "/", with: "-") + ".pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(nombre)
        do {
            try datos(asunto: asunto, cuerpo: cuerpo, pieFirma: pieFirma)
                .write(to: url, options: [.atomic, .completeFileProtection])
            return url
        } catch {
            return nil
        }
    }
}
