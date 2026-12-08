import SwiftUI

struct VersionHistoryView: View {
    let note: Note
    let onRestore: (NoteVersion) -> Void

    @Environment(\.dismiss) private var dismiss

    private var versions: [NoteVersion] {
        note.versions.sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        NavigationStack {
            List(versions) { version in
                NavigationLink(value: version) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(version.createdAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.headline)
                        Text(version.plainText.isEmpty ? "Нет текста" : version.plainText)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            }
            .overlay {
                if versions.isEmpty {
                    ContentUnavailableView(
                        "Версий пока нет",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("Версия сохраняется, когда вы закрываете заметку после правок.")
                    )
                }
            }
            .navigationDestination(for: NoteVersion.self) { version in
                ScrollView {
                    Text(version.plainText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .textSelection(.enabled)
                }
                .navigationTitle(version.createdAt.formatted(date: .abbreviated, time: .shortened))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Восстановить") {
                            onRestore(version)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("История версий")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}
