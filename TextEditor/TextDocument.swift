import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let markdown = UTType(importedAs: "net.daringfireball.markdown", conformingTo: .plainText)
}

struct TextDocument: FileDocument {
    static let readableContentTypes: [UTType] = [
        .plainText, .markdown, .json, .xml, .yaml, .html, .commaSeparatedText, .tabSeparatedText,
    ]

    var text: String
    var encoding: String.Encoding

    init(text: String = "") {
        self.text = text
        self.encoding = .utf8
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        (text, encoding) = Self.decode(data)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let data = text.data(using: encoding) ?? Data(text.utf8)
        return FileWrapper(regularFileWithContents: data)
    }

    var fitsEncoding: Bool {
        text.canBeConverted(to: encoding)
    }

    private static func decode(_ data: Data) -> (String, String.Encoding) {
        let hasUTF16BOM = data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF])
        if hasUTF16BOM, let string = String(data: data, encoding: .utf16) {
            return (string, .utf16)
        }
        if let string = String(data: data, encoding: .utf8) {
            return (string.hasPrefix("\u{FEFF}") ? String(string.dropFirst()) : string, .utf8)
        }
        for encoding in [String.Encoding.windowsCP1251, .isoLatin1] {
            if let string = String(data: data, encoding: encoding) {
                return (string, encoding)
            }
        }
        return (String(decoding: data, as: UTF8.self), .utf8)
    }
}

struct TextEncodingOption: Identifiable {
    let name: String
    let encoding: String.Encoding

    var id: UInt { encoding.rawValue }

    static let all: [TextEncodingOption] = [
        .init(name: "UTF-8", encoding: .utf8),
        .init(name: "UTF-16", encoding: .utf16),
        .init(name: "Windows-1251", encoding: .windowsCP1251),
        .init(name: "ISO Latin 1", encoding: .isoLatin1),
        .init(name: "ASCII", encoding: .ascii),
    ]

    static func name(for encoding: String.Encoding) -> String {
        all.first { $0.encoding == encoding }?.name ?? encoding.description
    }
}
