import SwiftData
import SwiftUI

@main
struct TextEditorApp: App {
    var body: some Scene {
        WindowGroup {
            LibraryView()
        }
        .modelContainer(for: [
            Note.self,
            Folder.self,
            NoteImage.self,
            NoteTag.self,
            NoteVersion.self,
            NoteTemplate.self,
            Reminder.self,
            EditSession.self,
        ])
    }
}
