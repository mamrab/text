import UIKit

enum BlockStyle: CaseIterable {
    case title
    case heading
    case subheading
    case body
    case monospaced

    var title: String {
        switch self {
        case .title: "Заголовок"
        case .heading: "Подзаголовок"
        case .subheading: "Заголовок раздела"
        case .body: "Основной текст"
        case .monospaced: "Моноширинный"
        }
    }

    var symbol: String {
        switch self {
        case .title: "textformat.size.larger"
        case .heading: "textformat"
        case .subheading: "textformat.size.smaller"
        case .body: "text.alignleft"
        case .monospaced: "chevron.left.forwardslash.chevron.right"
        }
    }

    func font(base: UIFont) -> UIFont {
        switch self {
        case .title: base.scaled(by: 1.6, bold: true)
        case .heading: base.scaled(by: 1.3, bold: true)
        case .subheading: base.scaled(by: 1.1, bold: true)
        case .body: base
        case .monospaced: .monospacedSystemFont(ofSize: base.pointSize, weight: .regular)
        }
    }
}

enum TextColor: CaseIterable {
    case standard
    case red
    case orange
    case green
    case blue
    case purple
    case gray

    var title: String {
        switch self {
        case .standard: "Обычный"
        case .red: "Красный"
        case .orange: "Оранжевый"
        case .green: "Зелёный"
        case .blue: "Синий"
        case .purple: "Фиолетовый"
        case .gray: "Серый"
        }
    }

    var uiColor: UIColor {
        switch self {
        case .standard: .label
        case .red: .systemRed
        case .orange: .systemOrange
        case .green: .systemGreen
        case .blue: .systemBlue
        case .purple: .systemPurple
        case .gray: .secondaryLabel
        }
    }
}

extension UIFont {
    func scaled(by factor: CGFloat, bold: Bool) -> UIFont {
        var descriptor = fontDescriptor
        if bold, let boldDescriptor = descriptor.withSymbolicTraits(descriptor.symbolicTraits.union(.traitBold)) {
            descriptor = boldDescriptor
        }
        return UIFont(descriptor: descriptor, size: (pointSize * factor).rounded())
    }
}

/// Formatting controls shown above the keyboard.
final class FormattingBar: UIToolbar {
    init(controller: RichTextController) {
        super.init(frame: CGRect(x: 0, y: 0, width: 390, height: 44))
        weak let target = controller

        func action(_ title: String, _ symbol: String, _ handler: @escaping @MainActor (RichTextController) -> Void) -> UIAction {
            UIAction(title: title, image: UIImage(systemName: symbol)) { _ in
                if let target { handler(target) }
            }
        }

        func button(_ title: String, _ symbol: String, _ handler: @escaping @MainActor (RichTextController) -> Void) -> UIBarButtonItem {
            let item = UIBarButtonItem(primaryAction: action(title, symbol, handler))
            item.accessibilityLabel = title
            return item
        }

        let styleMenu = UIMenu(children: [
            UIMenu(options: .displayInline, children: BlockStyle.allCases.map { style in
                action(style.title, style.symbol) { $0.applyBlockStyle(style) }
            }),
            UIMenu(options: .displayInline, children: [
                action("Подчёркнутый", "underline") { $0.toggleUnderline() },
                action("Зачёркнутый", "strikethrough") { $0.toggleStrikethrough() },
                action("Маркер", "highlighter") { $0.toggleHighlight() },
            ]),
            UIMenu(title: "Цвет текста", image: UIImage(systemName: "paintpalette"), children: TextColor.allCases.map { color in
                UIAction(
                    title: color.title,
                    image: UIImage(systemName: "circle.fill")?.withTintColor(color.uiColor, renderingMode: .alwaysOriginal)
                ) { _ in
                    target?.setTextColor(color)
                }
            }),
        ])

        var mediaActions = [action("Фото", "photo.on.rectangle") { $0.mediaRequest = .photos }]
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            mediaActions.append(action("Камера", "camera") { $0.mediaRequest = .camera })
        }

        items = [
            UIBarButtonItem(title: "Стиль", image: UIImage(systemName: "textformat"), primaryAction: nil, menu: styleMenu),
            button("Жирный", "bold") { $0.toggleBold() },
            button("Курсив", "italic") { $0.toggleItalic() },
            button("Список", "list.bullet") { $0.toggleList() },
            button("Чеклист", "checklist") { $0.toggleChecklist() },
            UIBarButtonItem(title: "Изображение", image: UIImage(systemName: "photo"), primaryAction: nil, menu: UIMenu(children: mediaActions)),
            .flexibleSpace(),
            button("Скрыть клавиатуру", "keyboard.chevron.compact.down") { $0.dismissKeyboard() },
        ]
        sizeToFit()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
