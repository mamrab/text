import UIKit
import UniformTypeIdentifiers

extension NSAttributedString.Key {
    static let imageID = NSAttributedString.Key("TextEditor.imageID")
}

final class ImageAttachment: NSTextAttachment {
    let imageID: UUID
    let imageData: Data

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

        copy.enumerateAttribute(.attachment, in: full) { value, range, _ in
            guard value != nil else { return }
            copy.removeAttribute(.attachment, range: range)
            if let attachment = value as? ImageAttachment {
                images[attachment.imageID] = attachment.imageData
                copy.addAttribute(.imageID, value: attachment.imageID.uuidString, range: range)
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
        result.enumerateAttribute(.imageID, in: full) { value, range, _ in
            guard let string = value as? String else { return }
            result.removeAttribute(.imageID, range: range)
            guard let id = UUID(uuidString: string), let data = images[id] else { return }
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
        return result
    }

    /// Replaces attachments that came from paste or import with `ImageAttachment`, so they can be stored.
    @discardableResult
    static func normalizeAttachments(in text: NSMutableAttributedString) -> Bool {
        var replacements: [(NSRange, ImageAttachment)] = []
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            guard let attachment = value as? NSTextAttachment, !(attachment is ImageAttachment) else { return }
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
