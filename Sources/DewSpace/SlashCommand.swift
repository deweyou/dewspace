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

// Only command identifiers and counters are stored, never translation text.
struct SlashCommandUsage {
  private static let key = "slashCommandUsage"
  private let defaults: UserDefaults?
  private var records: [String: [String: Int]]

  init(defaults: UserDefaults? = nil) {
    self.defaults = defaults
    records = defaults?.dictionary(forKey: Self.key) as? [String: [String: Int]] ?? [:]
  }

  mutating func record(_ command: SlashCommand) {
    let last = records.values.compactMap { $0["last"] }.max() ?? 0
    records[command.rawValue] = ["count": rank(command).count + 1, "last": last + 1]
    defaults?.set(records, forKey: Self.key)
  }

  private func rank(_ command: SlashCommand) -> (count: Int, last: Int) {
    let record = records[command.rawValue]
    return (record?["count"] ?? 0, record?["last"] ?? 0)
  }

  func matches(_ query: String) -> [SlashCommand]? {
    SlashCommand.matches(query)?.sorted { rank($0) > rank($1) }
  }
}
