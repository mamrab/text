import SwiftUI

struct NoteInfoView: View {
    let note: Note
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let stats = TextStats(note.plainText)
        let finished = note.sessions.filter { $0.endedAt != nil }
        let editingSeconds = finished.reduce(0.0) { $0 + ($1.endedAt ?? $1.startedAt).timeIntervalSince($1.startedAt) }
        let wordChange = finished.reduce(0) { $0 + $1.wordsAfter - $1.wordsBefore }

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
                    LabeledContent("Теги", value: note.tags.isEmpty ? "Нет" : note.tags.map(\.name).sorted().joined(separator: ", "))
                    if let reminder = note.upcomingReminder {
                        LabeledContent("Напоминание", value: reminder.fireDate.formatted(date: .long, time: .shortened))
                    }
                }

                Section("Правки") {
                    row("Сеансы правки", finished.count)
                    LabeledContent(
                        "Время правки",
                        value: Duration.seconds(editingSeconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
                    )
                    LabeledContent("Изменение числа слов") {
                        Text(wordChange, format: .number.sign(strategy: .always(includingZero: false)))
                            .monospacedDigit()
                    }
                    row("Сохранённые версии", note.versions.count)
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
