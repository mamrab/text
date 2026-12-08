import UIKit
import UniformTypeIdentifiers

extension NSAttributedString.Key {
    static let imageID = NSAttributedString.Key("TextEditor.imageID")
    static let checkbox = NSAttributedString.Key("TextEditor.checkbox")
}

final class CheckboxAttachment: NSTextAttachment {
    let isChecked: Bool

    override class var supportsSecureCoding: Bool { true }

    init(isChecked: Bool) {
        self.isChecked = isChecked
        super.init(data: nil, ofType: nil)
        image = Self.symbol(checked: isChecked)
    }

    required init?(coder: NSCoder) {
        isChecked = coder.decodeBool(forKey: "isChecked")
        super.init(coder: coder)
        image = Self.symbol(checked: isChecked)
    }

    override func encode(with coder: NSCoder) {
        super.encode(with: coder)
        coder.encode(isChecked, forKey: "isChecked")
    }

    private static func symbol(checked: Bool) -> UIImage? {
        let configuration = UIImage.SymbolConfiguration(pointSize: 64, weight: .regular)
        let name = checked ? "checkmark.circle.fill" : "circle"
        let color = checked ? (UIColor(named: "AccentColor") ?? .systemOrange) : UIColor.tertiaryLabel
        return UIImage(systemName: name, withConfiguration: configuration)?
            .withTintColor(color, renderingMode: .alwaysOriginal)
    }

    private func bounds(for font: UIFont?) -> CGRect {
        let font = font ?? .preferredFont(forTextStyle: .body)
        let side = (font.pointSize * 1.2).rounded()
        return CGRect(x: 0, y: ((font.capHeight - side) / 2).rounded(), width: side, height: side)
    }

    override func attachmentBounds(
        for attributes: [NSAttributedString.Key: Any],
        location: any NSTextLocation,
        textContainer: NSTextContainer?,
        proposedLineFragment: CGRect,
        position: CGPoint
    ) -> CGRect {
        bounds(for: attributes[.font] as? UIFont)
    }

    override func attachmentBounds(
        for textContainer: NSTextContainer?,
        proposedLineFragment lineFrag: CGRect,
        glyphPosition position: CGPoint,
        characterIndex charIndex: Int
    ) -> CGRect {
        bounds(for: nil)
    }
}

final class ImageAttachment: NSTextAttachment {
    let imageID: UUID
    let imageData: Data

    override class var supportsSecureCoding: Bool { true }

    init(imageID: UUID, data: Data) {
        self.imageID = imageID
        self.imageData = data
        super.init(data: nil, ofType: nil)
        image = UIImage(data: data)
    }

    required init?(coder: NSCoder) {
        imageID = UUID()
        imageData = Data()
        super.init(coder: coder)
    }

    var fileExtension: String {
        imageData.first == 0x89 ? "png" : "jpg"
    }

    func fittedSize(maxWidth: CGFloat) -> CGSize {
        guard let size = image?.size, size.width > 0, size.height > 0 else { return .zero }
        let width = min(size.width, max(maxWidth, 1))
        return CGSize(width: width, height: (size.height * width / size.width).rounded())
    }

    override func attachmentBounds(
        for attributes: [NSAttributedString.Key: Any],
        location: any NSTextLocation,
        textContainer: NSTextContainer?,
        proposedLineFragment: CGRect,
        position: CGPoint
    ) -> CGRect {
        CGRect(origin: .zero, size: fittedSize(maxWidth: proposedLineFragment.width - 10))
    }

    override func attachmentBounds(
        for textContainer: NSTextContainer?,
        proposedLineFragment lineFrag: CGRect,
        glyphPosition position: CGPoint,
        characterIndex charIndex: Int
    ) -> CGRect {
        CGRect(origin: .zero, size: fittedSize(maxWidth: lineFrag.width - 10))
    }
}

enum RichTextCodec {
    struct Encoded {
        let data: Data?
        let plainText: String
        let images: [UUID: Data]
    }

    static func encode(_ text: NSAttributedString) -> Encoded {
        let copy = NSMutableAttributedString(attributedString: text)
        let full = NSRange(location: 0, length: copy.length)
        var images: [UUID: Data] = [:]
        var checkboxes: [(NSRange, Bool)] = []

        copy.enumerateAttribute(.attachment, in: full) { value, range, _ in
            guard value != nil else { return }
            copy.removeAttribute(.attachment, range: range)
            if let attachment = value as? ImageAttachment {
                images[attachment.imageID] = attachment.imageData
                copy.addAttribute(.imageID, value: attachment.imageID.uuidString, range: range)
            } else if let checkbox = value as? CheckboxAttachment {
                checkboxes.append((range, checkbox.isChecked))
            }
        }
        // Checkboxes are stored as ☐/☑ characters, which also keeps them readable in search and previews.
        for (range, isChecked) in checkboxes {
            for offset in 0..<range.length {
                let single = NSRange(location: range.location + offset, length: 1)
                copy.replaceCharacters(in: single, with: isChecked ? "☑" : "☐")
                copy.addAttribute(.checkbox, value: isChecked ? "1" : "0", range: single)
            }
        }
        copy.enumerateAttribute(.foregroundColor, in: full) { value, range, _ in
            if let color = value as? UIColor, color == .label {
                copy.removeAttribute(.foregroundColor, range: range)
            }
        }

        let data = try? NSKeyedArchiver.archivedData(withRootObject: copy, requiringSecureCoding: false)
        let plainText = copy.string.replacingOccurrences(of: "\u{FFFC}", with: "")
        return Encoded(data: data, plainText: plainText, images: images)
    }

    static func decode(_ data: Data?, images: [UUID: Data], baseFont: UIFont) -> NSAttributedString {
        let result = NSMutableAttributedString()
        if let data, let unarchiver = try? NSKeyedUnarchiver(forReadingFrom: data) {
            unarchiver.requiresSecureCoding = false
            if let decoded = unarchiver.decodeObject(forKey: NSKeyedArchiveRootObjectKey) as? NSAttributedString {
                result.append(decoded)
            }
            unarchiver.finishDecoding()
        }

        let full = NSRange(location: 0, length: result.length)
        var checkboxes: [(NSRange, Bool)] = []
        result.enumerateAttribute(.checkbox, in: full) { value, range, _ in
            if let value = value as? String {
                checkboxes.append((range, value == "1"))
            }
        }
        for (range, isChecked) in checkboxes {
            result.removeAttribute(.checkbox, range: range)
            for offset in 0..<range.length {
                let single = NSRange(location: range.location + offset, length: 1)
                result.replaceCharacters(in: single, with: "\u{FFFC}")
                result.addAttribute(.attachment, value: CheckboxAttachment(isChecked: isChecked), range: single)
            }
        }
        var missingImages: [NSRange] = []
        result.enumerateAttribute(.imageID, in: full) { value, range, _ in
            guard let string = value as? String else { return }
            result.removeAttribute(.imageID, range: range)
            guard let id = UUID(uuidString: string), let data = images[id] else {
                missingImages.append(range)
                return
            }
            result.addAttribute(.attachment, value: ImageAttachment(imageID: id, data: data), range: range)
        }
        result.enumerateAttribute(.foregroundColor, in: full) { value, range, _ in
            if value == nil {
                result.addAttribute(.foregroundColor, value: UIColor.label, range: range)
            }
        }
        result.enumerateAttribute(.font, in: full) { value, range, _ in
            if value == nil {
                result.addAttribute(.font, value: baseFont, range: range)
            }
        }
        for range in missingImages.reversed() {
            result.deleteCharacters(in: range)
        }
        return result
    }

    /// A copy with checkboxes written as ☐/☑ characters, for export.
    static func textualCheckboxes(_ text: NSAttributedString) -> NSMutableAttributedString {
        let copy = NSMutableAttributedString(attributedString: text)
        var checkboxes: [(NSRange, Bool)] = []
        copy.enumerateAttribute(.attachment, in: NSRange(location: 0, length: copy.length)) { value, range, _ in
            if let checkbox = value as? CheckboxAttachment {
                checkboxes.append((range, checkbox.isChecked))
            }
        }
        for (range, isChecked) in checkboxes {
            copy.removeAttribute(.attachment, range: range)
            for offset in 0..<range.length {
                copy.replaceCharacters(in: NSRange(location: range.location + offset, length: 1), with: isChecked ? "☑" : "☐")
            }
        }
        return copy
    }

    /// Replaces attachments that came from paste or import with `ImageAttachment`, so they can be stored.
    @discardableResult
    static func normalizeAttachments(in text: NSMutableAttributedString) -> Bool {
        var replacements: [(NSRange, ImageAttachment)] = []
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            guard let attachment = value as? NSTextAttachment,
                  !(attachment is ImageAttachment),
                  !(attachment is CheckboxAttachment)
            else { return }
            let raw = attachment.contents
                ?? attachment.fileWrapper?.regularFileContents
                ?? attachment.image?.pngData()
            guard let raw, let data = ImageProcessing.preparedData(from: raw) else { return }
            for offset in 0..<range.length {
                let single = NSRange(location: range.location + offset, length: 1)
                replacements.append((single, ImageAttachment(imageID: UUID(), data: data)))
            }
        }
        guard !replacements.isEmpty else { return false }
        text.beginEditing()
        for (range, attachment) in replacements {
            text.addAttribute(.attachment, value: attachment, range: range)
        }
        text.endEditing()
        return true
    }
}

enum ImageProcessing {
    static func preparedData(from data: Data) -> Data? {
        UIImage(data: data).flatMap { preparedData(from: $0) }
    }

    static func preparedData(from image: UIImage, maxDimension: CGFloat = 2048) -> Data? {
        let pixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        guard pixelSize.width > 0, pixelSize.height > 0 else { return nil }

        let ratio = min(1, maxDimension / max(pixelSize.width, pixelSize.height))
        let target = CGSize(width: (pixelSize.width * ratio).rounded(), height: (pixelSize.height * ratio).rounded())

        let alphaInfo = image.cgImage?.alphaInfo
        let hasAlpha = [.first, .last, .premultipliedFirst, .premultipliedLast].contains(alphaInfo)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = !hasAlpha
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return hasAlpha ? resized.pngData() : resized.jpegData(compressionQuality: 0.85)
    }
}
