import SwiftUI

struct CurrencySettings: View {
  let language: AppLanguage
  @AppStorage(Currency.key) private var selection = ""
  @Environment(\.locale) private var locale

  var body: some View {
    Section {
      Picker("Home currency", selection: $selection) {
        Text(verbatim: "\(language.text("System")) (\(Currency.home(override: "")))")
          .tag("")
        Divider()
        options(Currency.common)
        Divider()
        options(Currency.codes.subtracting(Currency.common).sorted())
      }
      .padding(.horizontal, 8)
    } footer: {
      Text("Exchange rates from Frankfurter are for reference only.")
    }
  }

  private func options(_ codes: [String]) -> some View {
    ForEach(codes, id: \.self) { code in
      let name = locale.localizedString(forCurrencyCode: code) ?? code
      Text(verbatim: name == code ? code : "\(code) · \(name)").tag(code)
    }
  }
}
