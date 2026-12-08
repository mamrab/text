import SwiftUI

struct EditorView: View {
    @Binding var document: TextDocument

    @StateObject private var editor = EditorController()

    @AppStorage(SettingsKey.font) private var font = FontChoice.system
    @AppStorage(SettingsKey.fontSize) private var fontSize = 17.0
    @AppStorage(SettingsKey.autocorrection) private var autocorrection = true
    @AppStorage(SettingsKey.smartPunctuation) private var smartPunctuation = true
    @AppStorage(SettingsKey.autocapitalization) private var autocapitalization = true

    @State private var showsInfo = false
    @State private var showsAppearance = false
    @State private var showsGoToLine = false
    @State private var lineInput = ""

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
        TextView(text: $document.text, controller: editor, style: style)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarRole(.editor)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Найти", systemImage: "magnifyingglass") {
                        editor.showFind(replace: false)
                    }
                    moreMenu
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
                    Text("Стр. \(editor.line), стлб. \(editor.column)")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarSpacer(.flexible, placement: .bottomBar)

                ToolbarItem(placement: .bottomBar) {
                    Button("Скрыть клавиатуру", systemImage: "keyboard.chevron.compact.down") {
                        editor.dismissKeyboard()
                    }
                    .disabled(!editor.isEditing)
                }
            }
            .sheet(isPresented: $showsInfo) {
                InfoView(document: $document)
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showsAppearance) {
                AppearanceView()
                    .presentationDetents([.medium, .large])
            }
            .alert("Перейти к строке", isPresented: $showsGoToLine) {
                TextField("Номер строки", text: $lineInput)
                    .keyboardType(.numberPad)
                Button("Перейти") {
                    if let number = Int(lineInput), number > 0 {
                        editor.goToLine(number)
                    }
                    lineInput = ""
                }
                Button("Отмена", role: .cancel) {
                    lineInput = ""
                }
            } message: {
                Text("Всего строк: \(editor.lineCount)")
            }
    }

    private var moreMenu: some View {
        Menu("Ещё", systemImage: "ellipsis") {
            Button("Найти и заменить", systemImage: "text.magnifyingglass") {
                editor.showFind(replace: true)
            }
            Button("Перейти к строке", systemImage: "arrow.right.to.line") {
                showsGoToLine = true
            }
            .keyboardShortcut("l", modifiers: .command)

            Divider()

            ShareLink(item: document.text) {
                Label("Отправить текст", systemImage: "square.and.arrow.up")
            }

            Divider()

            Button("Сведения", systemImage: "info.circle") {
                showsInfo = true
            }
            .keyboardShortcut("i", modifiers: [.command, .shift])

            Button("Оформление", systemImage: "textformat.size") {
                showsAppearance = true
            }
        }
    }
}
