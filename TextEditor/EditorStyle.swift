import SwiftUI
import UIKit

enum SettingsKey {
    static let font = "editor.font"
    static let fontSize = "editor.fontSize"
    static let autocorrection = "editor.autocorrection"
    static let smartPunctuation = "editor.smartPunctuation"
    static let autocapitalization = "editor.autocapitalization"
}

enum FontChoice: String, CaseIterable, Identifiable {
    case system
    case monospaced
    case serif

    var id: Self { self }

    var title: String {
        switch self {
        case .system: "Системный"
        case .monospaced: "Моноширинный"
        case .serif: "С засечками"
        }
    }

    func uiFont(size: CGFloat) -> UIFont {
        switch self {
        case .system:
            return .systemFont(ofSize: size)
        case .monospaced:
            return .monospacedSystemFont(ofSize: size, weight: .regular)
        case .serif:
            let base = UIFont.systemFont(ofSize: size)
            guard let descriptor = base.fontDescriptor.withDesign(.serif) else { return base }
            return UIFont(descriptor: descriptor, size: size)
        }
    }
}

struct EditorStyle: Equatable {
    var font: FontChoice
    var fontSize: Double
    var autocorrection: Bool
    var smartPunctuation: Bool
    var autocapitalization: Bool

    @MainActor
    func apply(to textView: UITextView) {
        let uiFont = font.uiFont(size: fontSize)
        if textView.font != uiFont {
            textView.font = uiFont
        }

        var inputChanged = false
        func update<Value: Equatable>(_ keyPath: ReferenceWritableKeyPath<UITextView, Value>, _ value: Value) {
            guard textView[keyPath: keyPath] != value else { return }
            textView[keyPath: keyPath] = value
            inputChanged = true
        }

        update(\.autocorrectionType, autocorrection ? .default : .no)
        update(\.spellCheckingType, autocorrection ? .default : .no)
        update(\.inlinePredictionType, autocorrection ? .default : .no)
        update(\.smartQuotesType, smartPunctuation ? .default : .no)
        update(\.smartDashesType, smartPunctuation ? .default : .no)
        update(\.smartInsertDeleteType, smartPunctuation ? .default : .no)
        update(\.autocapitalizationType, autocapitalization ? .sentences : UITextAutocapitalizationType.none)

        if inputChanged, textView.isFirstResponder {
            textView.reloadInputViews()
        }
    }
}
