import SwiftUI
import UIKit

final class EditorTextView: UITextView {
    private let localUndoManager = UndoManager()

    override var undoManager: UndoManager? { localUndoManager }
}

struct TextView: UIViewRepresentable {
    @Binding var text: String
    let controller: EditorController
    let style: EditorStyle

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, controller: controller)
    }

    func makeUIView(context: Context) -> EditorTextView {
        let textView = EditorTextView()
        textView.delegate = context.coordinator
        textView.text = text
        textView.backgroundColor = .systemBackground
        textView.alwaysBounceVertical = true
        textView.keyboardDismissMode = .interactive
        textView.isFindInteractionEnabled = true
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 32, right: 12)
        style.apply(to: textView)

        controller.attach(textView)
        controller.onTextChange = { [weak coordinator = context.coordinator] newText in
            coordinator?.text.wrappedValue = newText
        }
        return textView
    }

    func updateUIView(_ textView: EditorTextView, context: Context) {
        context.coordinator.text = $text

        if textView.text != text {
            context.coordinator.isSyncing = true
            textView.text = text
            textView.undoManager?.removeAllActions()
            context.coordinator.isSyncing = false
            DispatchQueue.main.async {
                controller.updateUndoState()
                controller.updateCursor()
            }
        }

        style.apply(to: textView)
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var text: Binding<String>
        let controller: EditorController
        var isSyncing = false

        init(text: Binding<String>, controller: EditorController) {
            self.text = text
            self.controller = controller
        }

        func textViewDidChange(_ textView: UITextView) {
            text.wrappedValue = textView.text
            controller.updateCursor()
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !isSyncing else { return }
            controller.updateCursor()
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            controller.isEditing = true
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            controller.isEditing = false
        }
    }
}
