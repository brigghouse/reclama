import MessageUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Envío por correo (PLAN.md 6.5). La app nunca envía sola: abre el compositor del sistema o
/// la app de correo del usuario, y él decide.
enum Correo {
    static let limiteMailto = 8000

    @MainActor
    static var hayMail: Bool { MFMailComposeViewController.canSendMail() }

    /// URL `mailto:` con asunto y cuerpo codificados; `nil` si supera el límite.
    static func mailto(para: String, asunto: String, cuerpo: String) -> URL? {
        var permitidos = CharacterSet.alphanumerics
        permitidos.insert(charactersIn: "-._~")
        func cod(_ s: String) -> String {
            s.replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "\n", with: "\r\n")
                .addingPercentEncoding(withAllowedCharacters: permitidos) ?? ""
        }
        var direccion = CharacterSet.alphanumerics
        direccion.insert(charactersIn: "-._~@+")
        let destino = para.addingPercentEncoding(withAllowedCharacters: direccion) ?? ""
        let texto = "mailto:\(destino)?subject=\(cod(asunto))&body=\(cod(cuerpo))"
        guard texto.count <= limiteMailto else { return nil }
        return URL(string: texto)
    }

    /// Comprobación ligera de forma: algo@algo.algo, sin espacios.
    static func pareceCorreo(_ texto: String) -> Bool {
        let t = texto.trimmingCharacters(in: .whitespaces)
        // Sin separadores ni parámetros: «a@b.com,c@d.com» añadiría un destinatario.
        guard t.rangeOfCharacter(from: CharacterSet(charactersIn: " ,;:<>()[]\\\"?&").union(.whitespacesAndNewlines)) == nil,
              let arroba = t.firstIndex(of: "@"), arroba != t.startIndex else { return false }
        let dominio = t[t.index(after: arroba)...]
        guard !dominio.contains("@"), let punto = dominio.lastIndex(of: "."), punto != dominio.startIndex else { return false }
        return dominio.index(after: punto) != dominio.endIndex
    }
}

/// Portapapeles local y con caducidad de 10 minutos (PLAN.md 6.5).
@MainActor
enum Portapapeles {
    static func copiar(_ texto: String) {
        UIPasteboard.general.setItems(
            [[UTType.utf8PlainText.identifier: texto]],
            options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(600)]
        )
    }
}

/// Compositor de correo del sistema con destinatario, asunto y cuerpo ya puestos.
struct CompositorCorreo: UIViewControllerRepresentable {
    let para: String?
    let asunto: String
    let cuerpo: String
    /// `true` si el usuario pulsó Enviar (el mensaje quedó en la bandeja de salida de Mail; no
    /// garantiza la entrega).
    let alTerminar: (Bool) -> Void

    func makeCoordinator() -> Coordinador { Coordinador(alTerminar: alTerminar) }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let vc = MFMailComposeViewController()
        vc.mailComposeDelegate = context.coordinator
        if let para, !para.isEmpty { vc.setToRecipients([para]) }
        vc.setSubject(asunto)
        vc.setMessageBody(cuerpo, isHTML: false)
        return vc
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    @MainActor
    final class Coordinador: NSObject, @preconcurrency MFMailComposeViewControllerDelegate {
        let alTerminar: (Bool) -> Void

        init(alTerminar: @escaping (Bool) -> Void) {
            self.alTerminar = alTerminar
        }

        func mailComposeController(
            _ controller: MFMailComposeViewController,
            didFinishWith result: MFMailComposeResult, error: (any Error)?
        ) {
            alTerminar(result == .sent)
        }
    }
}

/// Hoja de compartir del sistema (texto o fichero PDF).
struct HojaCompartir: UIViewControllerRepresentable {
    let elementos: [Any]
    var alTerminar: () -> Void = {}

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: elementos, applicationActivities: nil)
        let terminar = alTerminar
        vc.completionWithItemsHandler = { _, _, _, _ in
            terminar()
        }
        return vc
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// Fichero temporal que se pasa a la hoja de compartir.
struct FicheroCompartido: Identifiable {
    let url: URL
    var id: URL { url }
}
