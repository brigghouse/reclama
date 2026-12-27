import SwiftUI
import UniformTypeIdentifiers

/// El selector de Archivos de UIKit. El de SwiftUI (`fileImporter`) se quedaba abierto al tocar un
/// fichero cuando la misma pantalla también exporta.
struct SelectorCopia: UIViewControllerRepresentable {
    let alElegir: (URL?) -> Void

    func makeCoordinator() -> Coordinador { Coordinador(alElegir: alElegir) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        // Trabaja sobre una copia temporal: el original no se abre ni se toca.
        let selector = UIDocumentPickerViewController(forOpeningContentTypes: [.json], asCopy: true)
        selector.allowsMultipleSelection = false
        selector.delegate = context.coordinator
        return selector
    }

    func updateUIViewController(_: UIDocumentPickerViewController, context _: Context) {}

    final class Coordinador: NSObject, UIDocumentPickerDelegate {
        private let alElegir: (URL?) -> Void

        init(alElegir: @escaping (URL?) -> Void) { self.alElegir = alElegir }

        func documentPicker(_: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { alElegir(urls.first) }
        func documentPickerWasCancelled(_: UIDocumentPickerViewController) { alElegir(nil) }
    }
}
