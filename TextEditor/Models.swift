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
