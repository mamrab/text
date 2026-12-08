import Foundation
import SwiftData

@Model
final class Folder {
    var name: String
    var createdAt: Date

    @Relationship(deleteRule: .nullify, inverse: \Note.folder)
    var notes: [Note] = []

    init(name: String) {
        self.name = name
        self.createdAt = .now
    }
}

@Model
final class Note {
    var title: String
    var preview: String
    var plainText: String
    @Attribute(.externalStorage) var content: Data?
    var createdAt: Date
    var updatedAt: Date
    var isPinned: Bool
    var folder: Folder?

    @Relationship(deleteRule: .cascade, inverse: \NoteImage.note)
    var images: [NoteImage] = []

    var tags: [NoteTag] = []

    @Relationship(deleteRule: .cascade, inverse: \NoteVersion.note)
    var versions: [NoteVersion] = []

    @Relationship(deleteRule: .cascade, inverse: \Reminder.note)
    var reminders: [Reminder] = []

    @Relationship(deleteRule: .cascade, inverse: \EditSession.note)
    var sessions: [EditSession] = []

    init() {
        title = ""
        preview = ""
        plainText = ""
        content = nil
        createdAt = .now
        updatedAt = .now
        isPinned = false
    }

    var displayTitle: String {
        title.isEmpty ? "Новая заметка" : title
    }

    var isBlank: Bool {
        plainText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && images.isEmpty
    }

    var upcomingReminder: Reminder? {
        reminders.filter { $0.fireDate > .now }.min { $0.fireDate < $1.fireDate }
    }
}

@Model
final class NoteImage {
    var imageID: UUID
    @Attribute(.externalStorage) var data: Data
    var createdAt: Date
    var note: Note?

    init(imageID: UUID, data: Data) {
        self.imageID = imageID
        self.data = data
        self.createdAt = .now
    }
}

@Model
final class NoteTag {
    var name: String
    var colorIndex: Int
    var createdAt: Date

    @Relationship(inverse: \Note.tags)
    var notes: [Note] = []

    init(name: String, colorIndex: Int) {
        self.name = name
        self.colorIndex = colorIndex
        self.createdAt = .now
    }
}

/// A saved state of a note, taken when an editing session with changes ends.
@Model
final class NoteVersion {
    @Attribute(.externalStorage) var content: Data?
    var plainText: String
    var createdAt: Date
    var note: Note?

    init(content: Data?, plainText: String) {
        self.content = content
        self.plainText = plainText
        self.createdAt = .now
    }
}

@Model
final class NoteTemplate {
    var name: String
    @Attribute(.externalStorage) var content: Data?
    var plainText: String
    var createdAt: Date

    init(name: String, content: Data?, plainText: String) {
        self.name = name
        self.content = content
        self.plainText = plainText
        self.createdAt = .now
    }
}

@Model
final class Reminder {
    var reminderID: UUID
    var fireDate: Date
    var createdAt: Date
    var note: Note?

    init(fireDate: Date) {
        self.reminderID = UUID()
        self.fireDate = fireDate
        self.createdAt = .now
    }
}

/// One stretch of editing a note: from opening it to closing it.
@Model
final class EditSession {
    var startedAt: Date
    var endedAt: Date?
    var wordsBefore: Int
    var wordsAfter: Int
    var note: Note?

    init(wordsBefore: Int) {
        self.startedAt = .now
        self.endedAt = nil
        self.wordsBefore = wordsBefore
        self.wordsAfter = wordsBefore
    }
}
