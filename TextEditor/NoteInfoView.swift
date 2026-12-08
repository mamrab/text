import SwiftUI

struct NoteInfoView: View {
    let note: Note
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let stats = TextStats(note.plainText)

        NavigationStack {
            Form {
                Section("Текст") {
                    row("Символы", stats.characters)
                    row("Без пробелов", stats.charactersWithoutSpaces)
                    row("Слова", stats.words)
                    row("Абзацы", stats.paragraphs)
                    row("Изображения", note.images.count)
                }

                Section("Заметка") {
                    LabeledContent("Создана", value: note.createdAt.formatted(date: .long, time: .shortened))
                    LabeledContent("Изменена", value: note.updatedAt.formatted(date: .long, time: .shortened))
                    LabeledContent("Папка", value: note.folder?.name ?? "Без папки")
                }
            }
            .navigationTitle("Сведения")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }

    private func row(_ title: LocalizedStringKey, _ value: Int) -> some View {
        LabeledContent(title) {
            Text(value, format: .number)
                .monospacedDigit()
        }
    }
}
