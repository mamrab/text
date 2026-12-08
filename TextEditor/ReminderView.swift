import SwiftData
import SwiftUI

struct ReminderView: View {
    let note: Note

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var isDenied = false

    init(note: Note) {
        self.note = note
        _date = State(initialValue: note.upcomingReminder?.fireDate ?? Date.now.addingTimeInterval(3600))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Когда", selection: $date, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                        .datePickerStyle(.graphical)
                } footer: {
                    if isDenied {
                        Text("Уведомления выключены. Разрешите их в Настройках, раздел «Текст».")
                    }
                }

                if note.upcomingReminder != nil {
                    Section {
                        Button("Удалить напоминание", role: .destructive) {
                            removeReminders()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Напоминание")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        Task { await save() }
                    }
                }
            }
        }
    }

    private func removeReminders() {
        ReminderScheduler.cancel(note.reminders)
        for reminder in note.reminders {
            context.delete(reminder)
        }
    }

    private func save() async {
        removeReminders()
        let reminder = Reminder(fireDate: date)
        context.insert(reminder)
        reminder.note = note
        if await ReminderScheduler.schedule(reminder, for: note) {
            dismiss()
        } else {
            context.delete(reminder)
            isDenied = true
        }
    }
}
