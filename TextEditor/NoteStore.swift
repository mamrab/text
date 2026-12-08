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

    @MainActor
    static func delete(_ note: Note, in context: ModelContext) {
        ReminderScheduler.cancel(note.reminders)
        context.delete(note)
    }

    /// Creates a note from a template. Templates keep text and formatting, not images.
    static func createNote(from template: NoteTemplate, in context: ModelContext) -> Note {
        let note = Note()
        context.insert(note)
        let text = RichTextCodec.decode(template.content, images: [:], baseFont: EditorStyle.current.baseFont)
        write(text, to: note, in: context)
        return note
    }

    static func makeTemplate(from note: Note, name: String, in context: ModelContext) {
        let text = RichTextCodec.decode(note.content, images: [:], baseFont: EditorStyle.current.baseFont)
        let encoded = RichTextCodec.encode(text)
        let template = NoteTemplate(name: name, content: encoded.data, plainText: encoded.plainText)
        context.insert(template)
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
        copy.tags = note.tags
        for image in note.images {
            let imageCopy = NoteImage(imageID: image.imageID, data: image.data)
            context.insert(imageCopy)
            imageCopy.note = copy
        }
        return copy
    }
}
