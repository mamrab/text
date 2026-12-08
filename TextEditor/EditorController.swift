import Combine
import UIKit

@MainActor
final class EditorController: ObservableObject {
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false
    @Published private(set) var line = 1
    @Published private(set) var column = 1
    @Published var isEditing = false

    var onTextChange: ((String) -> Void)?

    private weak var textView: UITextView?
    private var observers: Set<AnyCancellable> = []

    func attach(_ textView: UITextView) {
        self.textView = textView
        observers.removeAll()
        guard let undoManager = textView.undoManager else { return }

        let names: [Notification.Name] = [
            .NSUndoManagerDidCloseUndoGroup,
            .NSUndoManagerDidUndoChange,
            .NSUndoManagerDidRedoChange,
        ]
        for name in names {
            NotificationCenter.default.publisher(for: name, object: undoManager)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in
                    MainActor.assumeIsolated { self?.updateUndoState() }
                }
                .store(in: &observers)
        }
    }

    func undo() {
        guard let textView, let undoManager = textView.undoManager, undoManager.canUndo else { return }
        undoManager.undo()
        syncText(from: textView)
    }

    func redo() {
        guard let textView, let undoManager = textView.undoManager, undoManager.canRedo else { return }
        undoManager.redo()
        syncText(from: textView)
    }

    func showFind(replace: Bool) {
        textView?.findInteraction?.presentFindNavigator(showingReplace: replace)
    }

    func dismissKeyboard() {
        textView?.resignFirstResponder()
    }

    var lineCount: Int {
        guard let textView else { return 1 }
        let string = textView.textStorage.string as NSString
        return newlines(in: string, before: string.length).count + 1
    }

    func goToLine(_ number: Int) {
        guard let textView else { return }
        let string = textView.textStorage.string as NSString
        var start = 0
        var current = 1
        while current < number {
            let found = string.range(of: "\n", options: .literal, range: NSRange(location: start, length: string.length - start))
            if found.location == NSNotFound { break }
            start = found.location + 1
            current += 1
        }
        DispatchQueue.main.async {
            textView.becomeFirstResponder()
            textView.selectedRange = NSRange(location: start, length: 0)
            textView.scrollRangeToVisible(textView.selectedRange)
        }
    }

    func updateUndoState() {
        let undoManager = textView?.undoManager
        let newCanUndo = undoManager?.canUndo ?? false
        let newCanRedo = undoManager?.canRedo ?? false
        if canUndo != newCanUndo { canUndo = newCanUndo }
        if canRedo != newCanRedo { canRedo = newCanRedo }
    }

    func updateCursor() {
        guard let textView else { return }
        let string = textView.textStorage.string as NSString
        let location = min(textView.selectedRange.location, string.length)
        let (count, lineStart) = newlines(in: string, before: location)
        let newLine = count + 1
        let newColumn = location - lineStart + 1
        if line != newLine { line = newLine }
        if column != newColumn { column = newColumn }
    }

    private func syncText(from textView: UITextView) {
        onTextChange?(textView.text)
        updateUndoState()
        updateCursor()
    }

    private func newlines(in string: NSString, before location: Int) -> (count: Int, lineStart: Int) {
        var count = 0
        var lineStart = 0
        while lineStart < location {
            let found = string.range(of: "\n", options: .literal, range: NSRange(location: lineStart, length: location - lineStart))
            if found.location == NSNotFound { break }
            count += 1
            lineStart = found.location + 1
        }
        return (count, lineStart)
    }
}
