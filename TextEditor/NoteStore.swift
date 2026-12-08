import SwiftData
import UIKit

enum NoteStore {
    static func write(_ text: NSAttributedString, to note: Note, in context: ModelContext) {
        guard !note.isDeleted, note.modelContext != nil else { return }

        let encoded = RichTextCodec.encode(text)
        note.content = encoded.data
        note.plainText = encoded.plainText

        let lines = encoded.plainText
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        note.title = String((lines.first ?? "").prefix(120))
        note.preview = String((lines.dropFirst().first ?? "").prefix(200))
        note.updatedAt = .now

        let existing = Set(note.images.map(\.imageID))
        for image in note.images where encoded.images[image.imageID] == nil {
            context.delete(image)
        }
        for (id, data) in encoded.images where !existing.contains(id) {
            let image = NoteImage(imageID: id, data: data)
            context.insert(image)
            image.note = note
        }
    }

    static func images(of note: Note) -> [UUID: Data] {
        Dictionary(note.images.map { ($0.imageID, $0.data) }, uniquingKeysWith: { first, _ in first })
    }

    static func duplicate(_ note: Note, in context: ModelContext) -> Note {
        let copy = Note()
        context.insert(copy)
        copy.title = note.title
        copy.preview = note.preview
        copy.plainText = note.plainText
        copy.content = note.content
        copy.folder = note.folder
        for image in note.images {
            let imageCopy = NoteImage(imageID: image.imageID, data: image.data)
            context.insert(imageCopy)
            imageCopy.note = copy
        }
        return copy
    }
}
