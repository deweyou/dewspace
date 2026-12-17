import SwiftUI

struct TranslationLanguageOptions: View {
  let language: AppLanguage

  var body: some View {
    ForEach(TranslationLanguage.allCases, id: \.self) { option in
      Text(verbatim: option.name(in: language)).tag(option)
    }
  }
}

struct TranslationSettings: View {
  let language: AppLanguage
  @State private var preferences = TranslationPreferences.load()

  var body: some View {
    Section("Translation") {
      Picker(selection: Binding(get: { preferences.first }, set: { preferences.selectFirst($0) })) {
        TranslationLanguageOptions(language: language)
      } label: {
        label("First language", symbol: "1.circle")
      }
      Picker(selection: Binding(get: { preferences.second }, set: { preferences.selectSecond($0) }))
      {
        TranslationLanguageOptions(language: language)
      } label: {
        label("Second language", symbol: "2.circle")
      }
      LabeledContent {
        Link("Manage languages ↗", destination: TranslationSettings.manageURL)
      } label: {
        label("Apple Offline Translation", symbol: "translate")
      }
    }
    .padding(.horizontal, 8)
    .onChange(of: preferences) { preferences.save() }
  }

  static let manageURL = URL(
    string: "x-apple.systempreferences:com.apple.Localization-Settings.extension?translation")!

  private func label(_ title: LocalizedStringKey, symbol: String) -> some View {
    HStack(spacing: 10) {
      SettingsRowIcon(symbol: symbol)
      Text(title)
    }
  }
}
