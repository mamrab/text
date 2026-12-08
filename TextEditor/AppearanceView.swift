import SwiftUI

struct AppearanceView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage(SettingsKey.font) private var font = FontChoice.system
    @AppStorage(SettingsKey.fontSize) private var fontSize = 17.0
    @AppStorage(SettingsKey.autocorrection) private var autocorrection = true
    @AppStorage(SettingsKey.smartPunctuation) private var smartPunctuation = true
    @AppStorage(SettingsKey.autocapitalization) private var autocapitalization = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Шрифт", selection: $font) {
                        ForEach(FontChoice.allCases) { choice in
                            Text(choice.title).tag(choice)
                        }
                    }
                    Stepper(value: $fontSize, in: 10...36) {
                        LabeledContent("Размер", value: "\(Int(fontSize)) пт")
                    }
                    Text("Съешь же ещё этих мягких французских булок, да выпей чаю.")
                        .font(Font(font.uiFont(size: fontSize) as CTFont))
                } header: {
                    Text("Текст")
                } footer: {
                    Text("Применяется к новому тексту. Заголовки строятся от этого размера.")
                }

                Section {
                    Toggle("Автоисправление", isOn: $autocorrection)
                    Toggle("Умная пунктуация", isOn: $smartPunctuation)
                    Toggle("Заглавная в начале предложения", isOn: $autocapitalization)
                } header: {
                    Text("Ввод")
                } footer: {
                    Text("Для кода и разметки эти параметры лучше выключить: иначе кавычки и дефисы будут заменяться типографскими.")
                }
            }
            .navigationTitle("Оформление")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}
