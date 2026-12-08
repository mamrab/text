import SwiftData
import SwiftUI

struct TagPickerView: View {
    let note: Note

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \NoteTag.name) private var tags: [NoteTag]
    @State private var newName = ""

    private var trimmedName: String {
        newName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            List {
                if !tags.isEmpty {
                    Section {
                        ForEach(tags) { tag in
                            Button {
                                toggle(tag)
                            } label: {
                                HStack {
                                    Image(systemName: "number")
                                        .foregroundStyle(tag.color)
                                    Text(tag.name)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    if note.tags.contains(tag) {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.tint)
                                    }
                                }
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                context.delete(tags[index])
                            }
                        }
                    } footer: {
                        Text("Удаление тега не удаляет заметки.")
                    }
                }

                Section {
                    HStack {
                        TextField("Новый тег", text: $newName)
                            .onSubmit(addTag)
                        Button("Добавить", action: addTag)
                            .disabled(trimmedName.isEmpty)
                    }
                }
            }
            .navigationTitle("Теги")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }

    private func toggle(_ tag: NoteTag) {
        if let index = note.tags.firstIndex(of: tag) {
            note.tags.remove(at: index)
        } else {
            note.tags.append(tag)
        }
    }

    private func addTag() {
        let name = trimmedName
        guard !name.isEmpty else { return }
        if let existing = tags.first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
            if !note.tags.contains(existing) {
                note.tags.append(existing)
            }
        } else {
            let tag = NoteTag(name: name, colorIndex: tags.count % NoteTag.palette.count)
            context.insert(tag)
            note.tags.append(tag)
        }
        newName = ""
    }
}
