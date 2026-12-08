import Foundation

struct TextStats {
    let characters: Int
    let charactersWithoutSpaces: Int
    let words: Int
    let paragraphs: Int

    init(_ text: String) {
        characters = text.count
        charactersWithoutSpaces = text.reduce(0) { $1.isWhitespace ? $0 : $0 + 1 }
        words = Self.countWords(text)
        paragraphs = text
            .split(whereSeparator: \.isNewline)
            .filter { !$0.allSatisfy(\.isWhitespace) }
            .count
    }

    static func countWords(_ text: String) -> Int {
        var count = 0
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .substringNotRequired]) { _, _, _, _ in
            count += 1
        }
        return count
    }
}

/// Russian plural form: 1 заметка, 2 заметки, 5 заметок.
func pluralized(_ count: Int, _ one: String, _ few: String, _ many: String) -> String {
    let mod10 = count % 10
    let mod100 = count % 100
    let word: String
    if mod10 == 1 && mod100 != 11 {
        word = one
    } else if (2...4).contains(mod10) && !(12...14).contains(mod100) {
        word = few
    } else {
        word = many
    }
    return "\(count) \(word)"
}
