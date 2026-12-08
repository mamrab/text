import SwiftData
import SwiftUI

enum LibraryFilter: Hashable {
    case all
    case pinned
    case folder(Folder)
    case tag(NoteTag)

    var title: String {
        switch self {
        case .all: "Все заметки"
        case .pinned: "Закреплённые"
        case .folder(let folder): folder.name
        case .tag(let tag): tag.name
        }
    }
}

struct LibraryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Folder.name) private var folders: [Folder]
    @Query private var notes: [Note]
    @Query(sort: \NoteTag.name) private var tags: [NoteTag]

    @State private var filter: LibraryFilter? = .all
    @State private var selectedNote: Note?
    @State private var compactColumn = NavigationSplitViewColumn.content
    @State private var showsAppearance = false
    @State private var showsDatabase = false
    @State private var showsNewFolder = false
    @State private var renamingFolder: Folder?
    @State private var folderName = ""
    @State private var importError: String?

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $compactColumn) {
            sidebar
        } content: {
            NoteListView(filter: filter ?? .all, selection: $selectedNote, showsAppearance: $showsAppearance)
        } detail: {
            if let note = selectedNote, !note.isDeleted {
                NoteEditorView(note: note) { delete(note) }
                    .id(note.persistentModelID)
            } else {
                ContentUnavailableView(
                    "Заметка не выбрана",
                    systemImage: "note.text",
                    description: Text("Выберите заметку в списке или создайте новую.")
                )
            }
        }
        .sheet(isPresented: $showsAppearance) {
            AppearanceView()
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showsDatabase) {
            DatabaseView()
        }
        .task {
            DemoData.populateOnFirstLaunch(in: context)
        }
        .onOpenURL { url in
            do {
                selectedNote = try NoteImporter.importFile(at: url, folder: nil, context: context)
            } catch {
                importError = error.localizedDescription
            }
        }
        .alert("Не удалось открыть файл", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("OK") {}
        } message: {
            Text(importError ?? "")
        }
    }

    private var sidebar: some View {
        List(selection: $filter) {
            Section {
                NavigationLink(value: LibraryFilter.all) {
                    Label("Все заметки", systemImage: "note.text")
                }
                .badge(notes.count)

                NavigationLink(value: LibraryFilter.pinned) {
                    Label("Закреплённые", systemImage: "pin")
                }
                .badge(notes.filter(\.isPinned).count)
            }

            Section("Папки") {
                ForEach(folders) { folder in
                    NavigationLink(value: LibraryFilter.folder(folder)) {
                        Label(folder.name, systemImage: "folder")
                    }
                    .badge(folder.notes.count)
                    .contextMenu {
                        Button("Переименовать", systemImage: "pencil") {
                            folderName = folder.name
                            renamingFolder = folder
                        }
                        Button("Удалить папку", systemImage: "trash", role: .destructive) {
                            delete(folder)
                        }
                    }
                    .swipeActions {
                        Button("Удалить", systemImage: "trash", role: .destructive) {
                            delete(folder)
                        }
                    }
                }
            }

            if !tags.isEmpty {
                Section("Теги") {
                    ForEach(tags) { tag in
                        NavigationLink(value: LibraryFilter.tag(tag)) {
                            Label {
                                Text(tag.name)
                            } icon: {
                                Image(systemName: "number")
                                    .foregroundStyle(tag.color)
                            }
                        }
                        .badge(tag.notes.count)
                        .swipeActions {
                            Button("Удалить", systemImage: "trash", role: .destructive) {
                                delete(tag)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Папки")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("База данных", systemImage: "cylinder.split.1x2") {
                    showsDatabase = true
                }
                Button("Оформление", systemImage: "textformat.size") {
                    showsAppearance = true
                }
            }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) {
                Button("Новая папка", systemImage: "folder.badge.plus") {
                    folderName = ""
                    showsNewFolder = true
                }
            }
        }
        .alert("Новая папка", isPresented: $showsNewFolder) {
            TextField("Название", text: $folderName)
            Button("Создать") { createFolder() }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Переименовать папку", isPresented: Binding(get: { renamingFolder != nil }, set: { if !$0 { renamingFolder = nil } })) {
            TextField("Название", text: $folderName)
            Button("Сохранить") {
                let name = folderName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { renamingFolder?.name = name }
                renamingFolder = nil
            }
            Button("Отмена", role: .cancel) {
                renamingFolder = nil
            }
        }
    }

    private func createFolder() {
        let name = folderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        let folder = Folder(name: name)
        context.insert(folder)
        filter = .folder(folder)
    }

    private func delete(_ folder: Folder) {
        if filter == .folder(folder) {
            filter = .all
        }
        context.delete(folder)
    }

    private func delete(_ tag: NoteTag) {
        if filter == .tag(tag) {
            filter = .all
        }
        context.delete(tag)
    }

    private func delete(_ note: Note) {
        if selectedNote == note {
            selectedNote = nil
        }
        NoteStore.delete(note, in: context)
    }
}
