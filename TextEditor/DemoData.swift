import SwiftData
import UIKit

/// Example records for all eight tables, so the app has something to show on first launch.
@MainActor
enum DemoData {
    private static let seededKey = "demo.seeded"

    static func populateOnFirstLaunch(in context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: seededKey) else { return }
        defaults.set(true, forKey: seededKey)
        let existing = (try? context.fetchCount(FetchDescriptor<Note>())) ?? 0
        if existing == 0 {
            populate(in: context)
        }
    }

    static func populate(in context: ModelContext) {
        let now = Date.now
        let day: TimeInterval = 86_400
        let calendar = Calendar.current
        func at(_ daysAgo: Double, _ hour: Int, _ minute: Int = 0) -> Date {
            let date = now.addingTimeInterval(-daysAgo * day)
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date) ?? date
        }

        let study = folder("Учёба", in: context)
        let work = folder("Работа", in: context)
        let personal = folder("Личное", in: context)

        let important = tag("важное", color: 4, in: context)
        let ideas = tag("идеи", color: 1, in: context)
        let coursework = tag("курсовая", color: 0, in: context)
        let shopping = tag("покупки", color: 2, in: context)

        // 1. Coursework plan: checklist, pinned, two earlier versions.
        var plan = RichDoc()
        plan.title("План курсовой")
        plan.paragraph("Что осталось сделать до сдачи:")
        plan.checklist([
            ("Выбрать тему", true),
            ("Написать приложение", true),
            ("Настроить сборку IPA", true),
            ("Написать отчёт", true),
            ("Заполнить титульный лист", false),
            ("Подготовить презентацию к защите", false),
        ])
        let planNote = note(plan, folder: study, tags: [coursework, important], pinned: true,
                            created: at(3, 19), updated: at(0, 9, 30), in: context)

        var planV1 = RichDoc()
        planV1.title("План курсовой")
        planV1.checklist([("Выбрать тему", true), ("Написать приложение", false), ("Написать отчёт", false)])
        version(planV1, of: planNote, at: at(3, 19, 45), in: context)

        var planV2 = RichDoc()
        planV2.title("План курсовой")
        planV2.paragraph("Что осталось сделать до сдачи:")
        planV2.checklist([("Выбрать тему", true), ("Написать приложение", true), ("Настроить сборку IPA", true), ("Написать отчёт", false)])
        version(planV2, of: planNote, at: at(1, 20, 30), in: context)

        session(of: planNote, start: at(3, 19), minutes: 45, words: (0, 14), in: context)
        session(of: planNote, start: at(1, 20), minutes: 30, words: (14, 22), in: context)

        // 2. Shopping list with a reminder.
        var groceries = RichDoc()
        groceries.title("Список покупок")
        groceries.checklist([("Молоко", true), ("Хлеб", false), ("Яблоки", true), ("Кофе", false), ("Батарейки AA", false)])
        let groceriesNote = note(groceries, folder: personal, tags: [shopping], pinned: false,
                                 created: at(1, 12), updated: at(1, 12, 10), in: context)
        reminder(for: groceriesNote, at: at(-1, 18), in: context)

        // 3. Ideas: bulleted list.
        var ideasDoc = RichDoc()
        ideasDoc.title("Идеи для приложения")
        ideasDoc.heading("Для следующих версий")
        ideasDoc.bullets([
            "Синхронизация через iCloud",
            "Виджет с закреплёнными заметками",
            "Экспорт в Markdown",
            "Фильтр по нескольким тегам сразу",
        ])
        ideasDoc.paragraph("Сначала iCloud: без него заметки живут только на одном устройстве.")
        let ideasNote = note(ideasDoc, folder: work, tags: [ideas], pinned: false,
                             created: at(1, 21), updated: at(1, 21, 10), in: context)
        session(of: ideasNote, start: at(1, 21), minutes: 10, words: (0, 27), in: context)

        // 4. Lecture notes with code and a version.
        var swiftData = RichDoc()
        swiftData.title("Конспект: SwiftData")
        swiftData.paragraph("Модель описывается классом с макросом @Model:")
        swiftData.code("@Model final class Note { var title: String }")
        swiftData.heading("Связи")
        swiftData.bullets([
            "deleteRule: .cascade удаляет связанные записи вместе с основной",
            "deleteRule: .nullify только отвязывает их",
        ])
        swiftData.paragraph("В интерфейсе записи читаются через @Query, изменения сохраняются автоматически.")
        let swiftDataNote = note(swiftData, folder: study, tags: [coursework], pinned: false,
                                 created: at(2, 16), updated: at(2, 16, 25), in: context)

        var swiftDataV1 = RichDoc()
        swiftDataV1.title("Конспект: SwiftData")
        swiftDataV1.paragraph("Модель описывается классом с макросом @Model.")
        version(swiftDataV1, of: swiftDataNote, at: at(2, 16, 10), in: context)
        session(of: swiftDataNote, start: at(2, 16), minutes: 25, words: (0, 38), in: context)

        // 5. Meeting with a reminder.
        var meeting = RichDoc()
        meeting.title("Встреча с руководителем")
        meeting.paragraph("Показать рабочую версию приложения и черновик отчёта.")
        meeting.heading("Вопросы")
        meeting.bullets([
            "Нужна ли презентация на защите?",
            "Сколько страниц должно быть в отчёте?",
            "Как оформить приложение с кодом?",
        ])
        let meetingNote = note(meeting, folder: study, tags: [coursework, important], pinned: false,
                               created: at(0, 8, 40), updated: at(0, 8, 45), in: context)
        reminder(for: meetingNote, at: at(-2, 10), in: context)

        // 6. Note with a picture.
        var sketch = RichDoc()
        sketch.title("Схема экранов")
        sketch.paragraph("Набросок главного экрана:")
        if let image = whiteboardImage() {
            sketch.image(image)
        }
        sketch.paragraph("Слева папки и теги, в центре список заметок, справа редактор.")
        _ = note(sketch, folder: work, tags: [ideas], pinned: false,
                 created: at(2, 11), updated: at(2, 11, 5), in: context)

        // Templates.
        var minutes = RichDoc()
        minutes.title("Протокол встречи")
        minutes.paragraph("Дата: ")
        minutes.paragraph("Участники: ")
        minutes.heading("Решения")
        minutes.bullets([""])
        minutes.heading("Задачи")
        minutes.checklist([("", false)])
        template("Протокол встречи", minutes, in: context)

        var daily = RichDoc()
        daily.title("План на день")
        daily.checklist([("", false), ("", false), ("", false)])
        daily.heading("Заметки")
        daily.paragraph("")
        template("План на день", daily, in: context)
    }

    // MARK: Records

    private static func folder(_ name: String, in context: ModelContext) -> Folder {
        let existing = (try? context.fetch(FetchDescriptor<Folder>(predicate: #Predicate { $0.name == name }))) ?? []
        if let found = existing.first { return found }
        let folder = Folder(name: name)
        context.insert(folder)
        return folder
    }

    private static func tag(_ name: String, color: Int, in context: ModelContext) -> NoteTag {
        let existing = (try? context.fetch(FetchDescriptor<NoteTag>(predicate: #Predicate { $0.name == name }))) ?? []
        if let found = existing.first { return found }
        let tag = NoteTag(name: name, colorIndex: color)
        context.insert(tag)
        return tag
    }

    private static func note(
        _ doc: RichDoc, folder: Folder?, tags: [NoteTag], pinned: Bool,
        created: Date, updated: Date, in context: ModelContext
    ) -> Note {
        let note = Note()
        context.insert(note)
        note.folder = folder
        note.tags = tags
        note.isPinned = pinned
        NoteStore.write(doc.text, to: note, in: context)
        note.createdAt = created
        note.updatedAt = updated
        return note
    }

    private static func version(_ doc: RichDoc, of note: Note, at date: Date, in context: ModelContext) {
        let encoded = RichTextCodec.encode(doc.text)
        let version = NoteVersion(content: encoded.data, plainText: encoded.plainText)
        context.insert(version)
        version.note = note
        version.createdAt = date
    }

    private static func session(of note: Note, start: Date, minutes: Int, words: (Int, Int), in context: ModelContext) {
        let session = EditSession(wordsBefore: words.0)
        context.insert(session)
        session.note = note
        session.startedAt = start
        session.endedAt = start.addingTimeInterval(TimeInterval(minutes * 60))
        session.wordsAfter = words.1
    }

    private static func reminder(for note: Note, at date: Date, in context: ModelContext) {
        let reminder = Reminder(fireDate: date)
        context.insert(reminder)
        reminder.note = note
        Task {
            _ = await ReminderScheduler.schedule(reminder, for: note, askPermission: false)
        }
    }

    private static func template(_ name: String, _ doc: RichDoc, in context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<NoteTemplate>(predicate: #Predicate { $0.name == name }))) ?? []
        guard existing.isEmpty else { return }
        let encoded = RichTextCodec.encode(doc.text)
        context.insert(NoteTemplate(name: name, content: encoded.data, plainText: encoded.plainText))
    }

    // MARK: Picture

    private static func whiteboardImage() -> Data? {
        let size = CGSize(width: 1200, height: 700)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let accent = UIColor(red: 0.91, green: 0.35, blue: 0.05, alpha: 1)
        let ink = UIColor(white: 0.2, alpha: 1)

        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(white: 0.97, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))

            let titleAttributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 60, weight: .bold), .foregroundColor: ink]
            ("Главный экран" as NSString).draw(at: CGPoint(x: 80, y: 90), withAttributes: titleAttributes)

            let labelAttributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 44, weight: .semibold), .foregroundColor: ink]
            let columns = [("Папки", 80.0), ("Список", 460.0), ("Редактор", 840.0)]
            for (label, x) in columns {
                let rect = CGRect(x: x, y: 280, width: 280, height: 220)
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 28)
                UIColor.white.setFill()
                path.fill()
                accent.setStroke()
                path.lineWidth = 6
                path.stroke()
                let text = label as NSString
                let textSize = text.size(withAttributes: labelAttributes)
                text.draw(at: CGPoint(x: rect.midX - textSize.width / 2, y: rect.midY - textSize.height / 2), withAttributes: labelAttributes)
            }

            ink.setStroke()
            for x in [360.0, 740.0] {
                let arrow = UIBezierPath()
                arrow.move(to: CGPoint(x: x + 12, y: 390))
                arrow.addLine(to: CGPoint(x: x + 88, y: 390))
                arrow.move(to: CGPoint(x: x + 70, y: 372))
                arrow.addLine(to: CGPoint(x: x + 88, y: 390))
                arrow.addLine(to: CGPoint(x: x + 70, y: 408))
                arrow.lineWidth = 6
                arrow.lineCapStyle = .round
                arrow.stroke()
            }
        }
        return image.jpegData(compressionQuality: 0.85)
    }
}

/// Builds formatted note text line by line.
@MainActor
private struct RichDoc {
    let base = EditorStyle.current.baseFont
    private(set) var text = NSMutableAttributedString()

    private var plain: [NSAttributedString.Key: Any] {
        [.font: base, .foregroundColor: UIColor.label]
    }

    mutating func title(_ string: String) { line(string, font: BlockStyle.title.font(base: base)) }
    mutating func heading(_ string: String) { line(string, font: BlockStyle.heading.font(base: base)) }
    mutating func paragraph(_ string: String) { line(string, font: base) }
    mutating func code(_ string: String) { line(string, font: BlockStyle.monospaced.font(base: base)) }

    mutating func bullets(_ items: [String]) {
        for item in items {
            line(RichTextController.bullet + item, font: base)
        }
    }

    mutating func checklist(_ items: [(String, Bool)]) {
        for (item, isChecked) in items {
            let box = NSMutableAttributedString(attributedString: NSAttributedString(attachment: CheckboxAttachment(isChecked: isChecked)))
            box.addAttributes(plain, range: NSRange(location: 0, length: box.length))
            text.append(box)
            text.append(NSAttributedString(string: " ", attributes: plain))

            var itemAttributes = plain
            if isChecked {
                itemAttributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
                itemAttributes[.foregroundColor] = UIColor.secondaryLabel
            }
            text.append(NSAttributedString(string: item, attributes: itemAttributes))
            text.append(NSAttributedString(string: "\n", attributes: plain))
        }
    }

    mutating func image(_ data: Data) {
        let picture = NSMutableAttributedString(attributedString: NSAttributedString(attachment: ImageAttachment(imageID: UUID(), data: data)))
        picture.addAttributes(plain, range: NSRange(location: 0, length: picture.length))
        text.append(picture)
        text.append(NSAttributedString(string: "\n", attributes: plain))
    }

    private mutating func line(_ string: String, font: UIFont) {
        text.append(NSAttributedString(string: string + "\n", attributes: [.font: font, .foregroundColor: UIColor.label]))
    }
}
