import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct NoteEditorView: View {
    let note: Note
    let onDelete: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Folder.name) private var folders: [Folder]
    @StateObject private var editor = RichTextController()

    @AppStorage(SettingsKey.font) private var font = FontChoice.system
    @AppStorage(SettingsKey.fontSize) private var fontSize = 17.0
    @AppStorage(SettingsKey.autocorrection) private var autocorrection = true
    @AppStorage(SettingsKey.smartPunctuation) private var smartPunctuation = true
    @AppStorage(SettingsKey.autocapitalization) private var autocapitalization = true

    @State private var showsInfo = false
    @State private var showsGallery = false
    @State private var showsAppearance = false
    @State private var showsPhotoPicker = false
    @State private var showsCamera = false
    @State private var showsDeleteConfirmation = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var exportDocument: ExportDocument?
    @State private var exportType: UTType = .plainText
    @State private var showsExporter = false
    @State private var errorMessage: String?
    @State private var session: EditSession?
    @State private var showsTags = false
    @State private var showsReminder = false
    @State private var showsVersions = false
    @State private var showsTemplateName = false
    @State private var templateName = ""

    private var style: EditorStyle {
        EditorStyle(
            font: font,
            fontSize: fontSize,
            autocorrection: autocorrection,
            smartPunctuation: smartPunctuation,
            autocapitalization: autocapitalization
        )
    }

    var body: some View {
        RichTextView(
            note: note,
            controller: editor,
            style: style,
            onSave: { text in NoteStore.write(text, to: note, in: context) },
            onClose: {
                guard !note.isDeleted else { return }
                if note.isBlank {
                    context.delete(note)
                } else if let session {
                    NoteHistory.endSession(session, note: note, in: context)
                }
            }
        )
        .onAppear {
            if session == nil {
                session = NoteHistory.beginSession(for: note, in: context)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .photosPicker(isPresented: $showsPhotoPicker, selection: $photoItems, maxSelectionCount: 10, matching: .images)
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            photoItems = []
            Task {
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        editor.insertImage(image)
                    }
                }
            }
        }
        .onChange(of: editor.mediaRequest) { _, request in
            switch request {
            case .photos: showsPhotoPicker = true
            case .camera: showsCamera = true
            case nil: return
            }
            editor.mediaRequest = nil
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .background else {
                if phase != .active { editor.flush() }
                return
            }
            editor.flush()
            if let session, !note.isDeleted, !note.isBlank {
                NoteHistory.endSession(session, note: note, in: context)
                self.session = NoteHistory.beginSession(for: note, in: context)
            }
        }
        .sheet(isPresented: $showsTags) {
            TagPickerView(note: note)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showsReminder) {
            ReminderView(note: note)
        }
        .sheet(isPresented: $showsVersions) {
            VersionHistoryView(note: note) { version in
                let text = RichTextCodec.decode(version.content, images: NoteStore.images(of: note), baseFont: style.baseFont)
                editor.replaceAll(with: text)
            }
        }
        .alert("Сохранить как шаблон", isPresented: $showsTemplateName) {
            TextField("Название шаблона", text: $templateName)
            Button("Сохранить") {
                editor.flush()
                let name = templateName.trimmingCharacters(in: .whitespacesAndNewlines)
                NoteStore.makeTemplate(from: note, name: name.isEmpty ? note.displayTitle : name, in: context)
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Шаблон сохранит текст и оформление без изображений.")
        }
        .fullScreenCover(isPresented: $showsCamera) {
            CameraPicker { image in editor.insertImage(image) }
                .ignoresSafeArea()
        }
        .sheet(isPresented: $showsInfo) {
            NoteInfoView(note: note)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showsGallery) {
            ImageGalleryView(note: note)
        }
        .sheet(isPresented: $showsAppearance) {
            AppearanceView()
                .presentationDetents([.medium, .large])
        }
        .fileExporter(
            isPresented: $showsExporter,
            document: exportDocument,
            contentType: exportType,
            defaultFilename: note.displayTitle
        ) { result in
            if case .failure(let error) = result {
                errorMessage = error.localizedDescription
            }
        }
        .confirmationDialog("Удалить заметку?", isPresented: $showsDeleteConfirmation, titleVisibility: .visible) {
            Button("Удалить", role: .destructive, action: onDelete)
        } message: {
            Text("Изображения в ней тоже будут удалены.")
        }
        .alert("Ошибка", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button("Найти", systemImage: "magnifyingglass") {
                editor.showFind(replace: false)
            }
            moreMenu
        }

        if editor.isEditing {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .confirm) {
                    editor.dismissKeyboard()
                }
            }
        }

        ToolbarItemGroup(placement: .bottomBar) {
            Button("Отменить", systemImage: "arrow.uturn.backward") {
                editor.undo()
            }
            .disabled(!editor.canUndo)

            Button("Повторить", systemImage: "arrow.uturn.forward") {
                editor.redo()
            }
            .disabled(!editor.canRedo)
        }

        ToolbarSpacer(.flexible, placement: .bottomBar)

        ToolbarItem(placement: .bottomBar) {
            Text(pluralized(editor.wordCount, "слово", "слова", "слов"))
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .sharedBackgroundVisibility(.hidden)

        ToolbarSpacer(.flexible, placement: .bottomBar)

        ToolbarItem(placement: .bottomBar) {
            Menu("Вставить изображение", systemImage: "photo.badge.plus") {
                Button("Фото", systemImage: "photo.on.rectangle") {
                    showsPhotoPicker = true
                }
                if CameraPicker.isAvailable {
                    Button("Камера", systemImage: "camera") {
                        showsCamera = true
                    }
                }
            }
        }
    }

    private var moreMenu: some View {
        Menu("Ещё", systemImage: "ellipsis") {
            Section {
                Button("Найти и заменить", systemImage: "text.magnifyingglass") {
                    editor.showFind(replace: true)
                }
                Button("Чеклист", systemImage: "checklist") {
                    editor.toggleChecklist()
                }
                Button("Вставить дату и время", systemImage: "calendar") {
                    editor.insertDate()
                }
            }

            Section {
                Button(note.isPinned ? "Открепить" : "Закрепить", systemImage: note.isPinned ? "pin.slash" : "pin") {
                    note.isPinned.toggle()
                }
                FolderPicker(note: note, folders: folders)
                Button("Теги", systemImage: "number") {
                    showsTags = true
                }
                Button(note.upcomingReminder == nil ? "Напомнить" : "Напоминание", systemImage: "bell") {
                    showsReminder = true
                }
                Button("Изображения", systemImage: "photo.on.rectangle.angled") {
                    showsGallery = true
                }
                Button("Сведения", systemImage: "info.circle") {
                    editor.flush()
                    showsInfo = true
                }
            }

            Section {
                Button("История версий", systemImage: "clock.arrow.circlepath") {
                    editor.flush()
                    showsVersions = true
                }
                Button("Сохранить как шаблон", systemImage: "doc.badge.plus") {
                    templateName = note.displayTitle
                    showsTemplateName = true
                }
            }

            Section {
                ShareLink(item: note.plainText) {
                    Label("Отправить текст", systemImage: "square.and.arrow.up")
                }
                Menu("Экспорт", systemImage: "square.and.arrow.up.on.square") {
                    ForEach(ExportFormat.allCases) { format in
                        Button(format.title) { export(format) }
                    }
                }
                Button("Печать", systemImage: "printer") {
                    editor.printText(jobName: note.displayTitle)
                }
            }

            Section {
                Button("Оформление", systemImage: "textformat.size") {
                    showsAppearance = true
                }
                Button("Удалить заметку", systemImage: "trash", role: .destructive) {
                    showsDeleteConfirmation = true
                }
            }
        }
    }

    private func export(_ format: ExportFormat) {
        editor.flush()
        do {
            exportDocument = try editor.makeExport(format)
            exportType = format.contentType
            showsExporter = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct FolderPicker: View {
    let note: Note
    let folders: [Folder]

    var body: some View {
        Menu("Переместить в папку", systemImage: "folder") {
            Picker("Папка", selection: Binding(get: { note.folder }, set: { note.folder = $0 })) {
                Text("Без папки").tag(Folder?.none)
                ForEach(folders) { folder in
                    Text(folder.name).tag(Optional(folder))
                }
            }
        }
    }
}

struct ExportDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText, .rtf, .rtfd, .pdf]

    nonisolated(unsafe) let wrapper: FileWrapper

    init(wrapper: FileWrapper) {
        self.wrapper = wrapper
    }

    init(configuration: ReadConfiguration) throws {
        wrapper = configuration.file
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        wrapper
    }
}
