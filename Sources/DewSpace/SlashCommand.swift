import Foundation

enum SlashCommand: String, CaseIterable {
  case settings = "/settings"

  case translate = "/translate"

  var defaultNames: [String] {
    switch self {
    case .settings: [rawValue, "/setting"]
    case .translate: [rawValue, "/tr"]
    }
  }

  static func translationInput(_ query: String, names: SlashNames = SlashNames()) -> String? {
    let input = query.drop(while: { $0.isWhitespace })
    guard let end = input.firstIndex(where: { $0.isWhitespace }),
      names[.translate].contains(input[..<end].lowercased())
    else { return nil }
    return String(input[end...].drop(while: { $0.isWhitespace }))
  }

  // nil leaves the query to app search. An empty list is an unknown command.
  static func matches(_ query: String, names: SlashNames = SlashNames()) -> [Self]? {
    let prefix = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard prefix.hasPrefix("/") else { return nil }
    if let exact = allCases.first(where: { names[$0].contains(prefix) }) { return [exact] }
    // Removing /tr must also stop Return from completing it to /translate.
    if names.removed.contains(prefix) { return [] }
    return allCases.filter { names[$0].contains { $0.hasPrefix(prefix) } }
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

struct SlashNames: Equatable {
  enum ValidationError: Error {
    case missing, invalid
    case duplicate(String)
  }

  private static let key = "slashCommandNames"
  private var names: [String: [String]] = [:]
  private(set) var removed: Set<String> = []

  subscript(command: SlashCommand) -> [String] {
    names[command.rawValue] ?? command.defaultNames
  }

  var fields: [SlashCommand: String] {
    Dictionary(
      uniqueKeysWithValues: SlashCommand.allCases.map { ($0, self[$0].joined(separator: ", ")) })
  }

  func editing(_ fields: [SlashCommand: String]) throws -> Self {
    var updated = Self()
    var used = Set<String>()
    for command in SlashCommand.allCases {
      var aliases = [String]()
      for part in (fields[command] ?? "").components(separatedBy: CharacterSet(charactersIn: ",，"))
      {
        let value = part.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if value.isEmpty { continue }
        let word = value.hasPrefix("/") ? String(value.dropFirst()) : value
        guard !word.isEmpty,
          word.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
        else { throw ValidationError.invalid }
        let alias = "/" + word
        guard used.insert(alias).inserted else { throw ValidationError.duplicate(alias) }
        aliases.append(alias)
      }
      guard !aliases.isEmpty else { throw ValidationError.missing }
      updated.names[command.rawValue] = aliases
    }
    let previous = removed.union(SlashCommand.allCases.flatMap { self[$0] + $0.defaultNames })
    updated.removed = previous.subtracting(used).filter { old in
      used.contains { $0.hasPrefix(old) }
    }
    if updated.removed.isEmpty && updated.fields == Self().fields { return Self() }
    return updated
  }

  static func load(from defaults: UserDefaults = .standard) -> Self {
    guard var values = defaults.dictionary(forKey: key) as? [String: [String]] else {
      return Self()
    }
    var result = Self()
    result.removed = Set(values.removeValue(forKey: "removed") ?? [])
    result.names = values
    return result
  }

  func save(to defaults: UserDefaults = .standard) {
    if names.isEmpty {
      defaults.removeObject(forKey: Self.key)
    } else {
      var values = names
      values["removed"] = Array(removed)
      defaults.set(values, forKey: Self.key)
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

  func matches(_ query: String, names: SlashNames = SlashNames()) -> [SlashCommand]? {
    SlashCommand.matches(query, names: names)?.sorted { rank($0) > rank($1) }
  }
}
