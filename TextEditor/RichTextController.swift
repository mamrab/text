import Combine
import UIKit
import UniformTypeIdentifiers

enum MediaRequest {
    case photos
    case camera
}

enum ExportFormat: CaseIterable, Identifiable {
    case plainText
    case rtf
    case rtfd
    case pdf

    var id: Self { self }

    var title: String {
        switch self {
        case .plainText: "Текст (.txt)"
        case .rtf: "RTF"
        case .rtfd: "RTFD с изображениями"
        case .pdf: "PDF"
        }
    }

    var contentType: UTType {
        switch self {
        case .plainText: .plainText
        case .rtf: .rtf
        case .rtfd: .rtfd
        case .pdf: .pdf
        }
    }
}

@MainActor
final class RichTextController: ObservableObject {
    static let bullet = "• "

    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false
    @Published private(set) var wordCount = 0
    @Published var isEditing = false
    @Published var mediaRequest: MediaRequest?

    var onSave: ((NSAttributedString) -> Void)?
    var baseFont = UIFont.preferredFont(forTextStyle: .body)

    private weak var textView: UITextView?
    private var observers: Set<AnyCancellable> = []
    private var saveTask: Task<Void, Never>?
    private var hasUnsavedChanges = false
    private var printView: UITextView?

    func attach(_ textView: UITextView) {
        self.textView = textView
        wordCount = TextStats.countWords(textView.textStorage.string)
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

    // MARK: Saving

    func textDidChange() {
        hasUnsavedChanges = true
        updateUndoState()
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            self?.flush()
        }
    }

    func flush() {
        saveTask?.cancel()
        saveTask = nil
        guard hasUnsavedChanges, let textView else { return }
        hasUnsavedChanges = false
        RichTextCodec.normalizeAttachments(in: textView.textStorage)
        onSave?(textView.attributedText)
        wordCount = TextStats.countWords(textView.textStorage.string)
    }

    func updateUndoState() {
        let undoManager = textView?.undoManager
        let newCanUndo = undoManager?.canUndo ?? false
        let newCanRedo = undoManager?.canRedo ?? false
        if canUndo != newCanUndo { canUndo = newCanUndo }
        if canRedo != newCanRedo { canRedo = newCanRedo }
    }

    // MARK: Commands

    func undo() {
        guard let undoManager = textView?.undoManager, undoManager.canUndo else { return }
        undoManager.undo()
        textDidChange()
    }

    func redo() {
        guard let undoManager = textView?.undoManager, undoManager.canRedo else { return }
        undoManager.redo()
        textDidChange()
    }

    func showFind(replace: Bool) {
        textView?.findInteraction?.presentFindNavigator(showingReplace: replace)
    }

    func dismissKeyboard() {
        textView?.resignFirstResponder()
    }

    func insertDate() {
        guard let textView else { return }
        replaceText(textView.selectedRange, with: Date.now.formatted(date: .long, time: .shortened))
    }

    func toggleBold() { perform { $0.toggleBoldface(nil) } }
    func toggleItalic() { perform { $0.toggleItalics(nil) } }
    func toggleUnderline() { perform { $0.toggleUnderline(nil) } }

    func toggleStrikethrough() {
        toggle(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue)
    }

    func toggleHighlight() {
        toggle(.backgroundColor, value: UIColor.systemYellow.withAlphaComponent(0.35))
    }

    func setTextColor(_ color: TextColor) {
        setAttribute(.foregroundColor, value: color.uiColor)
    }

    func applyBlockStyle(_ style: BlockStyle) {
        guard let textView else { return }
        let font = style.font(base: baseFont)
        let selection = textView.selectedRange
        let range = (textView.textStorage.string as NSString).paragraphRange(for: selection)
        if range.length > 0 {
            let replacement = NSMutableAttributedString(attributedString: textView.textStorage.attributedSubstring(from: range))
            replacement.addAttribute(.font, value: font, range: NSRange(location: 0, length: replacement.length))
            replace(range, with: replacement, select: selection)
        }
        textView.typingAttributes[.font] = font
    }

    func toggleList() {
        guard let textView else { return }
        let storage = textView.textStorage
        let string = storage.string as NSString
        let selection = textView.selectedRange
        let range = string.paragraphRange(for: selection)
        let starts = paragraphStarts(in: range, of: string)
        let bullet = Self.bullet
        let removing = starts.allSatisfy { hasBullet($0) }

        let replacement = NSMutableAttributedString(attributedString: storage.attributedSubstring(from: range))
        var delta = 0
        for start in starts.reversed() {
            let offset = start - range.location
            if removing {
                replacement.deleteCharacters(in: NSRange(location: offset, length: 2))
                delta -= 2
            } else if !hasBullet(start) {
                var removed = 0
                if checkbox(at: start) != nil {
                    removed = min(2, replacement.length - offset)
                    replacement.deleteCharacters(in: NSRange(location: offset, length: removed))
                }
                let attributes = offset < replacement.length
                    ? replacement.attributes(at: offset, effectiveRange: nil)
                    : textView.typingAttributes
                replacement.insert(NSAttributedString(string: bullet, attributes: plainAttributes(attributes)), at: offset)
                delta += 2 - removed
            }
        }
        replace(range, with: replacement, select: selectionAfterListChange(selection, range: range, paragraphs: starts.count, delta: delta, replacement: replacement))
    }

    func toggleChecklist() {
        guard let textView else { return }
        let storage = textView.textStorage
        let string = storage.string as NSString
        let selection = textView.selectedRange
        let range = string.paragraphRange(for: selection)
        let starts = paragraphStarts(in: range, of: string)
        let removing = starts.allSatisfy { checkbox(at: $0) != nil }

        let replacement = NSMutableAttributedString(attributedString: storage.attributedSubstring(from: range))
        var delta = 0
        for start in starts.reversed() {
            let offset = start - range.location
            if removing {
                let paragraph = string.paragraphRange(for: NSRange(location: start, length: 0))
                let markerLength = min(2, paragraph.length)
                if checkbox(at: start)?.isChecked == true {
                    let content = NSRange(location: offset + markerLength, length: paragraph.length - markerLength)
                    replacement.removeAttribute(.strikethroughStyle, range: content)
                    replacement.addAttribute(.foregroundColor, value: UIColor.label, range: content)
                }
                replacement.deleteCharacters(in: NSRange(location: offset, length: markerLength))
                delta -= markerLength
            } else if checkbox(at: start) == nil {
                var removed = 0
                if hasBullet(start) {
                    removed = 2
                    replacement.deleteCharacters(in: NSRange(location: offset, length: 2))
                }
                let attributes = offset < replacement.length
                    ? replacement.attributes(at: offset, effectiveRange: nil)
                    : textView.typingAttributes
                let marker = checkboxMarker(checked: false, attributes: attributes)
                replacement.insert(marker, at: offset)
                delta += marker.length - removed
            }
        }
        replace(range, with: replacement, select: selectionAfterListChange(selection, range: range, paragraphs: starts.count, delta: delta, replacement: replacement))
    }

    func toggleCheckbox(at index: Int) {
        guard let textView, let box = checkbox(at: index) else { return }
        let storage = textView.textStorage
        let paragraph = (storage.string as NSString).paragraphRange(for: NSRange(location: index, length: 0))
        let replacement = NSMutableAttributedString(attributedString: storage.attributedSubstring(from: paragraph))
        let offset = index - paragraph.location
        let isChecked = !box.isChecked

        replacement.addAttribute(.attachment, value: CheckboxAttachment(isChecked: isChecked), range: NSRange(location: offset, length: 1))

        var contentLength = replacement.length - offset - 1
        if replacement.string.hasSuffix("\n") { contentLength -= 1 }
        let content = NSRange(location: offset + 1, length: max(0, contentLength))
        if isChecked {
            replacement.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: content)
            replacement.addAttribute(.foregroundColor, value: UIColor.secondaryLabel, range: content)
        } else {
            replacement.removeAttribute(.strikethroughStyle, range: content)
            replacement.addAttribute(.foregroundColor, value: UIColor.label, range: content)
        }
        replace(paragraph, with: replacement, select: textView.selectedRange, scroll: false)
    }

    /// Index of the checkbox under a point in text view coordinates.
    func checkboxIndex(at point: CGPoint) -> Int? {
        guard let textView, let position = textView.closestPosition(to: point) else { return nil }
        let offset = textView.offset(from: textView.beginningOfDocument, to: position)
        for index in [offset, offset - 1] where index >= 0 && index < textView.textStorage.length {
            guard checkbox(at: index) != nil,
                  let start = textView.position(from: textView.beginningOfDocument, offset: index),
                  let end = textView.position(from: start, offset: 1),
                  let range = textView.textRange(from: start, to: end)
            else { continue }
            if textView.firstRect(for: range).insetBy(dx: -12, dy: -8).contains(point) {
                return index
            }
        }
        return nil
    }

    /// Continues a list or checklist on Return, or ends it on an empty item.
    func handleReturn(at range: NSRange) -> Bool {
        guard let textView, range.length == 0 else { return true }
        let string = textView.textStorage.string as NSString
        let paragraph = string.paragraphRange(for: NSRange(location: range.location, length: 0))

        if checkbox(at: paragraph.location) != nil, range.location > paragraph.location {
            let content = string.substring(with: paragraph).trimmingCharacters(in: .newlines)
            if content == "\u{FFFC} " || content == "\u{FFFC}" {
                let marker = NSRange(location: paragraph.location, length: (content as NSString).length)
                replace(marker, with: NSAttributedString(), select: NSRange(location: paragraph.location, length: 0))
            } else {
                let attributes = plainAttributes(textView.typingAttributes)
                let insertion = NSMutableAttributedString(string: "\n", attributes: attributes)
                insertion.append(checkboxMarker(checked: false, attributes: attributes))
                replace(range, with: insertion, select: NSRange(location: range.location + insertion.length, length: 0))
                textView.typingAttributes = attributes
            }
            return false
        }

        guard paragraph.length >= 2,
              string.substring(with: NSRange(location: paragraph.location, length: 2)) == Self.bullet,
              range.location >= paragraph.location + 2
        else { return true }

        let content = string.substring(with: paragraph).trimmingCharacters(in: .newlines)
        if content == Self.bullet || content == "•" {
            replaceText(NSRange(location: paragraph.location, length: 2), with: "")
        } else {
            replaceText(range, with: "\n" + Self.bullet)
        }
        return false
    }

    func replaceAll(with text: NSAttributedString) {
        guard let textView else { return }
        replace(NSRange(location: 0, length: textView.textStorage.length), with: text, select: NSRange(location: 0, length: 0))
    }

    func insertImage(_ image: UIImage) {
        guard let textView, let data = ImageProcessing.preparedData(from: image) else { return }
        let selection = textView.selectedRange
        let string = textView.textStorage.string as NSString

        var attributes = textView.typingAttributes
        attributes.removeValue(forKey: .attachment)

        let insertion = NSMutableAttributedString()
        if selection.location > 0, string.character(at: selection.location - 1) != 10 {
            insertion.append(NSAttributedString(string: "\n", attributes: attributes))
        }
        let attachment = NSMutableAttributedString(
            attributedString: NSAttributedString(attachment: ImageAttachment(imageID: UUID(), data: data))
        )
        attachment.addAttributes(attributes, range: NSRange(location: 0, length: attachment.length))
        insertion.append(attachment)
        insertion.append(NSAttributedString(string: "\n", attributes: attributes))

        replace(selection, with: insertion, select: NSRange(location: selection.location + insertion.length, length: 0))
    }

    // MARK: Export

    func makeExport(_ format: ExportFormat) throws -> ExportDocument {
        guard let textView else { throw CocoaError(.fileWriteUnknown) }
        let source: NSAttributedString = textView.attributedText ?? NSAttributedString()

        switch format {
        case .plainText:
            let plain = RichTextCodec.textualCheckboxes(source).string.replacingOccurrences(of: "\u{FFFC}", with: "")
            return ExportDocument(wrapper: FileWrapper(regularFileWithContents: Data(plain.utf8)))
        case .rtf:
            let text = Self.printable(source, attachments: .remove)
            let data = try text.data(
                from: NSRange(location: 0, length: text.length),
                documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
            )
            return ExportDocument(wrapper: FileWrapper(regularFileWithContents: data))
        case .rtfd:
            let text = Self.printable(source, attachments: .files)
            let wrapper = try text.fileWrapper(
                from: NSRange(location: 0, length: text.length),
                documentAttributes: [.documentType: NSAttributedString.DocumentType.rtfd]
            )
            return ExportDocument(wrapper: wrapper)
        case .pdf:
            let data = Self.pdfData(from: Self.printable(source, attachments: .keep))
            return ExportDocument(wrapper: FileWrapper(regularFileWithContents: data))
        }
    }

    func printText(jobName: String) {
        guard let textView else { return }
        let view = Self.offscreenView(for: Self.printable(textView.attributedText, attachments: .keep), width: 500)
        printView = view

        let info = UIPrintInfo.printInfo()
        info.jobName = jobName
        info.outputType = .general

        let printController = UIPrintInteractionController.shared
        printController.printInfo = info
        printController.printFormatter = view.viewPrintFormatter()
        _ = printController.present(animated: true)
    }

    // MARK: Private

    private func checkbox(at index: Int) -> CheckboxAttachment? {
        guard let storage = textView?.textStorage, index >= 0, index < storage.length else { return nil }
        return storage.attribute(.attachment, at: index, effectiveRange: nil) as? CheckboxAttachment
    }

    private func hasBullet(_ start: Int) -> Bool {
        guard let string = textView?.textStorage.string as NSString? else { return false }
        return start + 2 <= string.length && string.substring(with: NSRange(location: start, length: 2)) == Self.bullet
    }

    private func paragraphStarts(in range: NSRange, of string: NSString) -> [Int] {
        var starts: [Int] = []
        var location = range.location
        repeat {
            starts.append(location)
            location = NSMaxRange(string.paragraphRange(for: NSRange(location: location, length: 0)))
        } while location < NSMaxRange(range)
        return starts
    }

    private func selectionAfterListChange(
        _ selection: NSRange,
        range: NSRange,
        paragraphs: Int,
        delta: Int,
        replacement: NSAttributedString
    ) -> NSRange {
        if selection.length == 0 && paragraphs == 1 {
            return NSRange(location: max(range.location, selection.location + delta), length: 0)
        }
        let length = replacement.string.hasSuffix("\n") ? replacement.length - 1 : replacement.length
        return NSRange(location: range.location, length: max(0, length))
    }

    /// Typing attributes without per-item decoration such as strikethrough or attachments.
    private func plainAttributes(_ attributes: [NSAttributedString.Key: Any]) -> [NSAttributedString.Key: Any] {
        var result = attributes
        for key in [NSAttributedString.Key.attachment, .strikethroughStyle, .backgroundColor] {
            result.removeValue(forKey: key)
        }
        result[.foregroundColor] = UIColor.label
        return result
    }

    private func checkboxMarker(checked: Bool, attributes: [NSAttributedString.Key: Any]) -> NSAttributedString {
        let attributes = plainAttributes(attributes)
        let marker = NSMutableAttributedString(
            attributedString: NSAttributedString(attachment: CheckboxAttachment(isChecked: checked))
        )
        marker.addAttributes(attributes, range: NSRange(location: 0, length: marker.length))
        marker.append(NSAttributedString(string: " ", attributes: attributes))
        return marker
    }

    private func perform(_ action: (UITextView) -> Void) {
        guard let textView else { return }
        action(textView)
        textDidChange()
    }

    private func toggle(_ key: NSAttributedString.Key, value: Any) {
        guard let textView else { return }
        let range = textView.selectedRange
        if range.length == 0 {
            if textView.typingAttributes[key] != nil {
                textView.typingAttributes.removeValue(forKey: key)
            } else {
                textView.typingAttributes[key] = value
            }
            return
        }

        var isSetEverywhere = true
        textView.textStorage.enumerateAttribute(key, in: range) { current, _, stop in
            if current == nil {
                isSetEverywhere = false
                stop.pointee = true
            }
        }

        let replacement = NSMutableAttributedString(attributedString: textView.textStorage.attributedSubstring(from: range))
        let full = NSRange(location: 0, length: replacement.length)
        if isSetEverywhere {
            replacement.removeAttribute(key, range: full)
        } else {
            replacement.addAttribute(key, value: value, range: full)
        }
        replace(range, with: replacement, select: range)
    }

    private func setAttribute(_ key: NSAttributedString.Key, value: Any) {
        guard let textView else { return }
        let range = textView.selectedRange
        if range.length == 0 {
            textView.typingAttributes[key] = value
            return
        }
        let replacement = NSMutableAttributedString(attributedString: textView.textStorage.attributedSubstring(from: range))
        replacement.addAttribute(key, value: value, range: NSRange(location: 0, length: replacement.length))
        replace(range, with: replacement, select: range)
    }

    /// Replaces attributed text directly in storage and registers the reverse change for undo.
    private func replace(_ range: NSRange, with replacement: NSAttributedString, select selection: NSRange, scroll: Bool = true) {
        guard let textView else { return }
        let storage = textView.textStorage
        let previous = storage.attributedSubstring(from: range)
        let previousSelection = textView.selectedRange

        storage.replaceCharacters(in: range, with: replacement)

        let newRange = NSRange(location: range.location, length: replacement.length)
        textView.undoManager?.registerUndo(withTarget: self) { controller in
            controller.replace(newRange, with: previous, select: previousSelection)
        }
        textView.selectedRange = selection
        if scroll {
            textView.scrollRangeToVisible(selection)
        }
        textDidChange()
    }

    private func replaceText(_ range: NSRange, with text: String) {
        guard let textView,
              let start = textView.position(from: textView.beginningOfDocument, offset: range.location),
              let end = textView.position(from: start, offset: range.length),
              let textRange = textView.textRange(from: start, to: end)
        else { return }
        textView.replace(textRange, withText: text)
        textDidChange()
    }

    private enum AttachmentMode {
        case keep
        case files
        case remove
    }

    /// A copy for export: dark-mode colors become black, images are kept, written as files or dropped.
    private static func printable(_ source: NSAttributedString, attachments mode: AttachmentMode) -> NSAttributedString {
        let copy = RichTextCodec.textualCheckboxes(source)
        let full = NSRange(location: 0, length: copy.length)

        copy.enumerateAttribute(.foregroundColor, in: full) { value, range, _ in
            if value == nil || (value as? UIColor) == .label {
                copy.addAttribute(.foregroundColor, value: UIColor.black, range: range)
            }
        }

        var attachmentRanges: [(NSRange, ImageAttachment)] = []
        copy.enumerateAttribute(.attachment, in: full) { value, range, _ in
            if let attachment = value as? ImageAttachment {
                attachmentRanges.append((range, attachment))
            }
        }

        switch mode {
        case .keep:
            break
        case .remove:
            for (range, _) in attachmentRanges.reversed() {
                copy.deleteCharacters(in: range)
            }
        case .files:
            for (index, item) in attachmentRanges.enumerated() {
                let (range, attachment) = item
                let wrapper = FileWrapper(regularFileWithContents: attachment.imageData)
                wrapper.preferredFilename = "image-\(index + 1).\(attachment.fileExtension)"
                let fileAttachment = NSTextAttachment(data: nil, ofType: nil)
                fileAttachment.fileWrapper = wrapper
                fileAttachment.bounds = CGRect(origin: .zero, size: attachment.fittedSize(maxWidth: 480))
                copy.addAttribute(.attachment, value: fileAttachment, range: range)
            }
        }
        return copy
    }

    private static func offscreenView(for text: NSAttributedString, width: CGFloat) -> UITextView {
        let view = UITextView(frame: CGRect(x: 0, y: 0, width: width, height: 1000))
        view.overrideUserInterfaceStyle = .light
        view.backgroundColor = .white
        view.textContainerInset = .zero
        view.attributedText = text
        return view
    }

    private static func pdfData(from text: NSAttributedString) -> Data {
        let page = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
        let printable = page.insetBy(dx: 48, dy: 48)
        let view = offscreenView(for: text, width: printable.width)

        let renderer = UIPrintPageRenderer()
        renderer.addPrintFormatter(view.viewPrintFormatter(), startingAtPageAt: 0)
        renderer.setValue(NSValue(cgRect: page), forKey: "paperRect")
        renderer.setValue(NSValue(cgRect: printable), forKey: "printableRect")

        return UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            let pages = renderer.numberOfPages
            renderer.prepare(forDrawingPages: NSRange(location: 0, length: pages))
            for index in 0..<pages {
                context.beginPage()
                renderer.drawPage(at: index, in: context.pdfContextBounds)
            }
        }
    }
}
