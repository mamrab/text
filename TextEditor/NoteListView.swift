import SwiftData
import SwiftUI

enum NoteSort: String, CaseIterable, Identifiable {
    case updated
    case created
    case title

    var id: Self { self }

    var title: String {
        switch self {
        case .updated: "По дате изменения"
        case .created: "По дате создания"
        case .title: "По названию"
        }
    }
}

struct NoteListView: View {
    let filter: LibraryFilter
    @Binding var selection: Note?
    @Binding var showsAppearance: Bool

    @Environment(\.modelContext) private var context
    @Query(sort: \Note.updatedAt, order: .reverse) private var allNotes: [Note]
    @Query(sort: \Folder.name) private var folders: [Folder]
    @AppStorage("library.sort") private var sort = NoteSort.updated

    @State private var searchText = ""
    @State private var showsImporter = false
    @State private var showsTemplates = false
    @State private var importError: String?

    private var currentFolder: Folder? {
        if case .folder(let folder) = filter { folder } else { nil }
    }

    private var visibleNotes: [Note] {
        var result = allNotes.filter { note in
            switch filter {
            case .all: true
            case .pinned: note.isPinned
            case .folder(let folder): note.folder == folder
            case .tag(let tag): note.tags.contains(tag)
            }
        }
        let query = searchText.trimmingCharacters(in: .whitespaces)
        if !query.isEmpty {
            result = result.filter { $0.plainText.localizedStandardContains(query) }
        }
        switch sort {
        case .updated:
            break
        case .created:
            result.sort { $0.createdAt > $1.createdAt }
        case .title:
            result.sort { $0.displayTitle.localizedStandardCompare($1.displayTitle) == .orderedAscending }
        }
        return result
    }

    var body: some View {
        let notes = visibleNotes
        let pinned = filter == .pinned ? [] : notes.filter(\.isPinned)
        let others = filter == .pinned ? notes : notes.filter { !$0.isPinned }

        List(selection: $selection) {
            if pinned.isEmpty {
                rows(others)
            } else {
                Section("Закреплённые") {
                    rows(pinned)
                }
                if !others.isEmpty {
                    Section("Заметки") {
                        rows(others)
                    }
                }
            }
        }
        .navigationTitle(filter.title)
        .searchable(text: $searchText, prompt: "Поиск")
        .overlay {
            if notes.isEmpty {
                if searchText.isEmpty {
                    ContentUnavailableView(
                        "Нет заметок",
                        systemImage: "note.text",
                        description: Text("Создайте заметку кнопкой внизу или импортируйте файлы.")
                    )
                } else {
                    ContentUnavailableView.search(text: searchText)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Ещё", systemImage: "ellipsis") {
                    Picker("Сортировка", selection: $sort) {
                        ForEach(NoteSort.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    Section {
                        Button("Новая из шаблона", systemImage: "doc.on.doc") {
                            showsTemplates = true
                        }
                        Button("Импорт файлов", systemImage: "square.and.arrow.down") {
                            showsImporter = true
                        }
                        Button("Оформление", systemImage: "textformat.size") {
                            showsAppearance = true
                        }
                    }
                }
            }

            ToolbarSpacer(.flexible, placement: .bottomBar)

            ToolbarItem(placement: .bottomBar) {
                Text(pluralized(notes.count, "заметка", "заметки", "заметок"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .sharedBackgroundVisibility(.hidden)

            ToolbarSpacer(.flexible, placement: .bottomBar)

            ToolbarItem(placement: .bottomBar) {
                Button("Новая заметка", systemImage: "square.and.pencil") {
                    createNote()
                }
            }
        }
        .sheet(isPresented: $showsTemplates) {
            TemplatesView { template in
                let note = NoteStore.createNote(from: template, in: context)
                place(note)
                selection = note
            }
        }
        .fileImporter(isPresented: $showsImporter, allowedContentTypes: NoteImporter.contentTypes, allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                var lastImported: Note?
                for url in urls {
                    do {
                        lastImported = try NoteImporter.importFile(at: url, folder: currentFolder, context: context)
                    } catch {
                        importError = error.localizedDescription
                    }
                }
                if let lastImported {
                    selection = lastImported
                }
            case .failure(let error):
                importError = error.localizedDescription
            }
        }
        .alert("Не удалось импортировать", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("OK") {}
        } message: {
            Text(importError ?? "")
        }
    }

    private func rows(_ notes: [Note]) -> some View {
        ForEach(notes) { note in
            NavigationLink(value: note) {
                NoteRow(note: note)
            }
            .swipeActions(edge: .leading) {
                Button(note.isPinned ? "Открепить" : "Закрепить", systemImage: note.isPinned ? "pin.slash" : "pin") {
                    note.isPinned.toggle()
                }
                .tint(.orange)
            }
            .swipeActions(edge: .trailing) {
                Button("Удалить", systemImage: "trash", role: .destructive) {
                    delete(note)
                }
            }
            .contextMenu {
                Button(note.isPinned ? "Открепить" : "Закрепить", systemImage: note.isPinned ? "pin.slash" : "pin") {
                    note.isPinned.toggle()
                }
                FolderPicker(note: note, folders: folders)
                Button("Дублировать", systemImage: "plus.square.on.square") {
                    selection = NoteStore.duplicate(note, in: context)
                }
                Divider()
                Button("Удалить", systemImage: "trash", role: .destructive) {
                    delete(note)
                }
            }
        }
    }

    private func createNote() {
        let note = Note()
        context.insert(note)
        place(note)
        selection = note
    }

    /// Puts a new note into the folder, tag or pinned list that is open.
    private func place(_ note: Note) {
        note.folder = currentFolder
        note.isPinned = filter == .pinned
        if case .tag(let tag) = filter {
            note.tags = [tag]
        }
    }

    private func delete(_ note: Note) {
        if selection == note {
            selection = nil
        }
        NoteStore.delete(note, in: context)
    }
}

struct NoteRow: View {
    let note: Note

    private var dateText: String {
        if Calendar.current.isDateInToday(note.updatedAt) {
            note.updatedAt.formatted(date: .omitted, time: .shortened)
        } else {
            note.updatedAt.formatted(date: .numeric, time: .omitted)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(note.displayTitle)
                .font(.headline)
                .lineLimit(1)

            HStack(spacing: 6) {
                Text(dateText)
                Text(note.preview.isEmpty ? "Нет текста" : note.preview)
                    .lineLimit(1)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            if !note.images.isEmpty || note.folder != nil || !note.tags.isEmpty || note.upcomingReminder != nil {
                HStack(spacing: 10) {
                    if let reminder = note.upcomingReminder {
                        Label(reminder.fireDate.formatted(date: .abbreviated, time: .shortened), systemImage: "bell")
                    }
                    if let folder = note.folder {
                        Label(folder.name, systemImage: "folder")
                    }
                    if !note.images.isEmpty {
                        Label("\(note.images.count)", systemImage: "photo")
                    }
                    ForEach(Array(note.tags.prefix(3))) { tag in
                        Text("#" + tag.name)
                            .foregroundStyle(tag.color)
                    }
                }
                .lineLimit(1)
                .font(.caption)
                .foregroundStyle(.secondary)
                .labelStyle(.titleAndIcon)
            }
        }
        .padding(.vertical, 2)
    }
}
