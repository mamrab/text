import SwiftData
import SwiftUI
import UserNotifications

enum NoteHistory {
    static let maxVersions = 20

    static func beginSession(for note: Note, in context: ModelContext) -> EditSession {
        let session = EditSession(wordsBefore: TextStats.countWords(note.plainText))
        context.insert(session)
        session.note = note
        return session
    }

    /// Closes a session and stores a version. A session without changes is dropped.
    static func endSession(_ session: EditSession, note: Note, in context: ModelContext) {
        guard !session.isDeleted, !note.isDeleted else { return }
        guard note.updatedAt > session.startedAt else {
            context.delete(session)
            return
        }
        session.endedAt = .now
        session.wordsAfter = TextStats.countWords(note.plainText)
        saveVersionIfChanged(note, in: context)
    }

    static func saveVersionIfChanged(_ note: Note, in context: ModelContext) {
        let existing = note.versions.sorted { $0.createdAt > $1.createdAt }
        guard existing.first?.content != note.content else { return }

        let version = NoteVersion(content: note.content, plainText: note.plainText)
        context.insert(version)
        version.note = note
        for old in existing.dropFirst(maxVersions - 1) {
            context.delete(old)
        }
    }
}

@MainActor
enum ReminderScheduler {
    /// Returns false when notifications are not allowed. With `askPermission` off it never shows the system prompt.
    static func schedule(_ reminder: Reminder, for note: Note, askPermission: Bool = true) async -> Bool {
        let center = UNUserNotificationCenter.current()
        if askPermission {
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else { return false }
        } else {
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized else { return false }
        }

        let content = UNMutableNotificationContent()
        content.title = note.displayTitle
        content.body = note.preview
        content.sound = .default

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
        let request = UNNotificationRequest(
            identifier: reminder.reminderID.uuidString,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        )
        do {
            try await center.add(request)
            return true
        } catch {
            return false
        }
    }

    static func cancel(_ reminders: [Reminder]) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: reminders.map { $0.reminderID.uuidString })
    }
}

extension NoteTag {
    static let palette: [Color] = [.orange, .blue, .green, .purple, .red, .teal, .pink, .gray]

    var color: Color {
        Self.palette[colorIndex % Self.palette.count]
    }
}
