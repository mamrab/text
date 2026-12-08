import SwiftData
import SwiftUI

struct TemplatesView: View {
    let onPick: (NoteTemplate) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \NoteTemplate.name) private var templates: [NoteTemplate]

    var body: some View {
        NavigationStack {
            List {
                ForEach(templates) { template in
                    Button {
                        onPick(template)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(template.name)
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Text(template.plainText)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }
                .onDelete { offsets in
                    for index in offsets {
                        context.delete(templates[index])
                    }
                }
            }
            .overlay {
                if templates.isEmpty {
                    ContentUnavailableView(
                        "Нет шаблонов",
                        systemImage: "doc.on.doc",
                        description: Text("Откройте заметку и выберите «Сохранить как шаблон» в меню «Ещё».")
                    )
                }
            }
            .navigationTitle("Новая из шаблона")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}
