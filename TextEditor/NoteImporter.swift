import SwiftData
import UIKit
import UniformTypeIdentifiers

extension UTType {
    static let markdown = UTType(importedAs: "net.daringfireball.markdown", conformingTo: .plainText)
}

enum NoteImporter {
    static let contentTypes: [UTType] = [
        .plainText, .markdown, .json, .xml, .yaml, .html, .commaSeparatedText, .rtf, .rtfd, .flatRTFD,
    ]

    @MainActor
    @discardableResult
    static func importFile(at url: URL, folder: Folder?, context: ModelContext) throws -> Note {
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing { url.stopAccessingSecurityScopedResource() }
        }

        let type = (try? url.resourceValues(forKeys: [.contentTypeKey]))?.contentType
            ?? UTType(filenameExtension: url.pathExtension)
        let isRichText = type.map { type in
            [UTType.rtf, .rtfd, .flatRTFD].contains { type.conforms(to: $0) }
        } ?? false

        let text: NSMutableAttributedString
        if isRichText {
            text = NSMutableAttributedString(attributedString: try NSAttributedString(url: url, options: [:], documentAttributes: nil))
            let full = NSRange(location: 0, length: text.length)
            text.enumerateAttribute(.foregroundColor, in: full) { value, range, _ in
                if value == nil || (value as? UIColor).map(isNearlyBlack) == true {
                    text.addAttribute(.foregroundColor, value: UIColor.label, range: range)
                }
            }
        } else {
            let data = try Data(contentsOf: url)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: EditorStyle.current.baseFont,
                .foregroundColor: UIColor.label,
            ]
            text = NSMutableAttributedString(string: TextDecoding.decode(data), attributes: attributes)
        }
        RichTextCodec.normalizeAttachments(in: text)

        let note = Note()
        context.insert(note)
        note.folder = folder
        NoteStore.write(text, to: note, in: context)
        if note.title.isEmpty {
            note.title = url.deletingPathExtension().lastPathComponent
        }
        return note
    }

    private static func isNearlyBlack(_ color: UIColor) -> Bool {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        guard color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return false }
        return red + green + blue < 0.3
    }
}

enum TextDecoding {
    static func decode(_ data: Data) -> String {
        let hasUTF16BOM = data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF])
        if hasUTF16BOM, let string = String(data: data, encoding: .utf16) {
            return string
        }
        if let string = String(data: data, encoding: .utf8) {
            return string.hasPrefix("\u{FEFF}") ? String(string.dropFirst()) : string
        }
        if let string = String(data: data, encoding: .windowsCP1251) {
            return string
        }
        return String(decoding: data, as: UTF8.self)
    }
}
