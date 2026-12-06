import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum PickerKind: Identifiable {
    case file       // open in place (no copy)
    case fileCopy   // fallback: iOS copies the file into the app first
    case folder
    var id: Int { switch self { case .file: return 0; case .fileCopy: return 1; case .folder: return 2 } }
}

/// Plain UIKit document picker. Works where SwiftUI's `.fileImporter` does not
/// (two `.fileImporter` modifiers on one view, LiveContainer, some sideload setups).
struct DocumentPicker: UIViewControllerRepresentable {
    let kind: PickerKind
    let onPick: ([URL]) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let vc: UIDocumentPickerViewController
        switch kind {
        case .file:
            vc = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: false)
        case .fileCopy:
            vc = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        case .folder:
            vc = UIDocumentPickerViewController(forOpeningContentTypes: [.folder], asCopy: false)
        }
        vc.allowsMultipleSelection = false
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: DocumentPicker
        init(_ p: DocumentPicker) { parent = p }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            parent.onPick(urls)
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            parent.onCancel()
        }
    }
}