import Foundation

enum SlashCommand: String, CaseIterable {
  case settings = "/settings"

  case translate = "/translate"

  static func translationInput(_ query: String) -> String? {
    let input = query.drop(while: { $0.isWhitespace })
    guard let end = input.firstIndex(where: { $0.isWhitespace }),
      ["/tr", translate.rawValue].contains(input[..<end].lowercased())
    else { return nil }
    return String(input[end...].drop(while: { $0.isWhitespace }))
  }

  // nil leaves the query to app search. An empty list is an unknown command.
  static func matches(_ query: String) -> [Self]? {
    let prefix = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard prefix.hasPrefix("/") else { return nil }
    return allCases.filter { $0.rawValue.hasPrefix(prefix) }
  }

  var symbol: String {
    switch self {
    case .settings: "gearshape"
    case .translate: "translate"
    }
  }

  func title(in language: AppLanguage) -> String {
    switch self {
    case .settings: language.text("Open Settings")
    case .translate: language.text("Translate")
    }
  }
}
