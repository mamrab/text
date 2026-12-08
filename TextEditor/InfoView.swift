import SwiftUI

struct TextStats {
    let characters: Int
    let charactersWithoutSpaces: Int
    let words: Int
    let lines: Int
    let bytes: Int

    init(text: String, encoding: String.Encoding) {
        characters = text.count
        charactersWithoutSpaces = text.reduce(0) { $1.isWhitespace ? $0 : $0 + 1 }

        var words = 0
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .substringNotRequired]) { _, _, _, _ in
            words += 1
        }
        self.words = words

        lines = text.isEmpty ? 0 : text.reduce(1) { $1.isNewline ? $0 + 1 : $0 }
        bytes = text.data(using: encoding)?.count ?? text.utf8.count
    }
}

struct InfoView: View {
    @Binding var document: TextDocument
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let stats = TextStats(text: document.text, encoding: document.encoding)

        NavigationStack {
            Form {
                Section {
                    row("Символы", stats.characters)
                    row("Без пробелов", stats.charactersWithoutSpaces)
                    row("Слова", stats.words)
                    row("Строки", stats.lines)
                }

                Section {
                    Picker("Кодировка", selection: $document.encoding) {
                        ForEach(TextEncodingOption.all) { option in
                            Text(option.name).tag(option.encoding)
                        }
                    }
                    LabeledContent("Размер", value: ByteCountFormatter.string(fromByteCount: Int64(stats.bytes), countStyle: .file))
                } header: {
                    Text("Файл")
                } footer: {
                    if !document.fitsEncoding {
                        Text("В тексте есть символы, которых нет в \(TextEncodingOption.name(for: document.encoding)). Файл будет сохранён в UTF-8.")
                    }
                }
            }
            .navigationTitle("Сведения")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }

    private func row(_ title: LocalizedStringKey, _ value: Int) -> some View {
        LabeledContent(title) {
            Text(value, format: .number)
                .monospacedDigit()
        }
    }
}
