import SwiftData
import SwiftUI

enum DatabaseTable: String, CaseIterable, Identifiable {
    case note = "Note"
    case folder = "Folder"
    case image = "NoteImage"
    case tag = "NoteTag"
    case version = "NoteVersion"
    case template = "NoteTemplate"
    case reminder = "Reminder"
    case session = "EditSession"

    var id: Self { self }

    var title: String {
        switch self {
        case .note: "Заметки"
        case .folder: "Папки"
        case .image: "Изображения"
        case .tag: "Теги"
        case .version: "Версии"
        case .template: "Шаблоны"
        case .reminder: "Напоминания"
        case .session: "Сеансы правки"
        }
    }

    var symbol: String {
        switch self {
        case .note: "note.text"
        case .folder: "folder"
        case .image: "photo"
        case .tag: "number"
        case .version: "clock.arrow.circlepath"
        case .template: "doc.on.doc"
        case .reminder: "bell"
        case .session: "timer"
        }
    }
}

struct DatabaseRecord: Identifiable {
    let id: Int
    let title: String
    let fields: [(name: String, value: String)]
}

struct DatabaseView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Note.createdAt) private var notes: [Note]
    @Query(sort: \Folder.name) private var folders: [Folder]
    @Query(sort: \NoteImage.createdAt) private var images: [NoteImage]
    @Query(sort: \NoteTag.name) private var tags: [NoteTag]
    @Query(sort: \NoteVersion.createdAt) private var versions: [NoteVersion]
    @Query(sort: \NoteTemplate.name) private var templates: [NoteTemplate]
    @Query(sort: \Reminder.fireDate) private var reminders: [Reminder]
    @Query(sort: \EditSession.startedAt) private var sessions: [EditSession]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(DatabaseTable.allCases) { table in
                        NavigationLink(value: table) {
                            LabeledContent {
                                Text(count(of: table), format: .number)
                                    .monospacedDigit()
                            } label: {
                                Label {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(table.rawValue)
                                        Text(table.title)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                } icon: {
                                    Image(systemName: table.symbol)
                                }
                            }
                        }
                    }
                } footer: {
                    Text("SwiftData хранит каждую модель в отдельной таблице SQLite на устройстве.")
                }

                Section {
                    Button("Добавить демо-данные", systemImage: "plus.circle") {
                        DemoData.populate(in: context)
                    }
                } footer: {
                    Text("Добавляет 6 заметок с чеклистами и картинкой, а также папки, теги, версии, шаблоны, напоминания и сеансы правки. Папки, теги и шаблоны с такими же названиями не дублируются.")
                }
            }
            .navigationTitle("База данных")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: DatabaseTable.self) { table in
                DatabaseTableView(table: table, records: records(of: table))
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }

    private func count(of table: DatabaseTable) -> Int {
        switch table {
        case .note: notes.count
        case .folder: folders.count
        case .image: images.count
        case .tag: tags.count
        case .version: versions.count
        case .template: templates.count
        case .reminder: reminders.count
        case .session: sessions.count
        }
    }

    private func records(of table: DatabaseTable) -> [DatabaseRecord] {
        switch table {
        case .note:
            return notes.enumerated().map { index, note in
                DatabaseRecord(id: index, title: note.displayTitle, fields: [
                    ("folder", note.folder?.name ?? "—"),
                    ("tags", note.tags.map(\.name).sorted().joined(separator: ", ").ifEmpty("—")),
                    ("isPinned", note.isPinned ? "да" : "нет"),
                    ("createdAt", date(note.createdAt)),
                    ("updatedAt", date(note.updatedAt)),
                    ("images", "\(note.images.count)"),
                    ("versions", "\(note.versions.count)"),
                    ("content", bytes(note.content?.count ?? 0)),
                ])
            }
        case .folder:
            return folders.enumerated().map { index, folder in
                DatabaseRecord(id: index, title: folder.name, fields: [
                    ("createdAt", date(folder.createdAt)),
                    ("notes", "\(folder.notes.count)"),
                ])
            }
        case .image:
            return images.enumerated().map { index, image in
                DatabaseRecord(id: index, title: String(image.imageID.uuidString.prefix(8)), fields: [
                    ("note", image.note?.displayTitle ?? "—"),
                    ("data", bytes(image.data.count)),
                    ("createdAt", date(image.createdAt)),
                ])
            }
        case .tag:
            return tags.enumerated().map { index, tag in
                DatabaseRecord(id: index, title: tag.name, fields: [
                    ("colorIndex", "\(tag.colorIndex)"),
                    ("notes", "\(tag.notes.count)"),
                    ("createdAt", date(tag.createdAt)),
                ])
            }
        case .version:
            return versions.enumerated().map { index, version in
                DatabaseRecord(id: index, title: version.note?.displayTitle ?? "—", fields: [
                    ("createdAt", date(version.createdAt)),
                    ("plainText", snippet(version.plainText)),
                    ("content", bytes(version.content?.count ?? 0)),
                ])
            }
        case .template:
            return templates.enumerated().map { index, template in
                DatabaseRecord(id: index, title: template.name, fields: [
                    ("plainText", snippet(template.plainText)),
                    ("createdAt", date(template.createdAt)),
                ])
            }
        case .reminder:
            return reminders.enumerated().map { index, reminder in
                DatabaseRecord(id: index, title: reminder.note?.displayTitle ?? "—", fields: [
                    ("fireDate", date(reminder.fireDate)),
                    ("reminderID", String(reminder.reminderID.uuidString.prefix(8))),
                    ("createdAt", date(reminder.createdAt)),
                ])
            }
        case .session:
            return sessions.enumerated().map { index, session in
                let minutes = session.endedAt.map { Int($0.timeIntervalSince(session.startedAt) / 60) }
                return DatabaseRecord(id: index, title: session.note?.displayTitle ?? "—", fields: [
                    ("startedAt", date(session.startedAt)),
                    ("endedAt", session.endedAt.map(date) ?? "идёт"),
                    ("минут", minutes.map(String.init) ?? "—"),
                    ("wordsBefore", "\(session.wordsBefore)"),
                    ("wordsAfter", "\(session.wordsAfter)"),
                ])
            }
        }
    }

    private func date(_ date: Date) -> String {
        date.formatted(date: .numeric, time: .shortened)
    }

    private func bytes(_ count: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(count), countStyle: .file)
    }

    private func snippet(_ text: String) -> String {
        let flat = text.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        return flat.count > 80 ? String(flat.prefix(80)) + "…" : flat.ifEmpty("—")
    }
}

private struct DatabaseTableView: View {
    let table: DatabaseTable
    let records: [DatabaseRecord]

    var body: some View {
        List(records) { record in
            Section(record.title) {
                ForEach(record.fields, id: \.name) { field in
                    LabeledContent(field.name, value: field.value)
                        .font(.subheadline)
                }
            }
        }
        .overlay {
            if records.isEmpty {
                ContentUnavailableView("Таблица пуста", systemImage: table.symbol)
            }
        }
        .navigationTitle(table.rawValue)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension String {
    func ifEmpty(_ placeholder: String) -> String {
        isEmpty ? placeholder : self
    }
}
