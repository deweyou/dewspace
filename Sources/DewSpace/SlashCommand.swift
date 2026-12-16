import Foundation

enum SlashCommand: String, CaseIterable {
  case settings = "/settings"

  // nil leaves the query to app search. An empty list is an unknown command.
  static func matches(_ query: String) -> [Self]? {
    let prefix = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard prefix.hasPrefix("/") else { return nil }
    return allCases.filter { $0.rawValue.hasPrefix(prefix) }
  }

  var symbol: String {
    switch self {
    case .settings: "gearshape"
    }
  }

  func title(in language: AppLanguage) -> String {
    switch self {
    case .settings: language.text("Open Settings")
    }
  }
}
