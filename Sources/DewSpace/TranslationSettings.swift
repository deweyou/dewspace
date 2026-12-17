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
    Form {
      Section {
        Picker(
          "First language",
          selection: Binding(get: { preferences.first }, set: { preferences.selectFirst($0) })
        ) {
          TranslationLanguageOptions(language: language)
        }
        Picker(
          "Second language",
          selection: Binding(get: { preferences.second }, set: { preferences.selectSecond($0) })
        ) {
          TranslationLanguageOptions(language: language)
        }
      } header: {
        Text("Preferred languages")
      } footer: {
        Text(
          String(
            format: language.text("Translate %1$@ into %2$@. Translate other languages into %1$@."),
            preferences.first.name(in: language), preferences.second.name(in: language)))
      }
      Section {
        LabeledContent("Apple Offline Translation") {
          Link("Manage languages ↗", destination: TranslationSettings.manageURL)
        }
      } footer: {
        Text("Download or remove offline languages in System Settings.")
      }
    }
    .onChange(of: preferences) { preferences.save() }
  }

  static let manageURL = URL(
    string: "x-apple.systempreferences:com.apple.Localization-Settings.extension?translation")!
}
