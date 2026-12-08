import SwiftUI
import UIKit

final class EditorTextView: UITextView {
    private let localUndoManager = UndoManager()

    override var undoManager: UndoManager? { localUndoManager }
}

struct RichTextView: UIViewRepresentable {
    let note: Note
    let controller: RichTextController
    let style: EditorStyle
    let onSave: (NSAttributedString) -> Void
    let onClose: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller)
    }

    func makeUIView(context: Context) -> EditorTextView {
        let textView = EditorTextView()
        textView.delegate = context.coordinator
        textView.allowsEditingTextAttributes = true
        textView.backgroundColor = .systemBackground
        textView.alwaysBounceVertical = true
        textView.keyboardDismissMode = .interactive
        textView.isFindInteractionEnabled = true
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 32, right: 12)
        textView.attributedText = RichTextCodec.decode(
            note.content,
            images: NoteStore.images(of: note),
            baseFont: style.baseFont
        )
        textView.typingAttributes = [.font: style.baseFont, .foregroundColor: UIColor.label]
        style.applyInputTraits(to: textView)
        textView.inputAccessoryView = FormattingBar(controller: controller)

        controller.baseFont = style.baseFont
        controller.onSave = onSave
        controller.attach(textView)
        context.coordinator.onClose = onClose

        if note.isBlank {
            DispatchQueue.main.async { textView.becomeFirstResponder() }
        }
        return textView
    }

    func updateUIView(_ textView: EditorTextView, context: Context) {
        controller.baseFont = style.baseFont
        controller.onSave = onSave
        context.coordinator.onClose = onClose
        style.applyInputTraits(to: textView)
    }

    static func dismantleUIView(_ textView: EditorTextView, coordinator: Coordinator) {
        coordinator.controller.flush()
        coordinator.onClose?()
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        let controller: RichTextController
        var onClose: (() -> Void)?

        init(controller: RichTextController) {
            self.controller = controller
        }

        func textViewDidChange(_ textView: UITextView) {
            controller.textDidChange()
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            text == "\n" ? controller.handleReturn(at: range) : true
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            controller.isEditing = true
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            controller.isEditing = false
        }
    }
}
