import Foundation

@MainActor
public final class SearchPreferences {
  private let defaults: UserDefaults
  private var aliases: [String: [String]]
  private var aliasKeys: [String: [SearchKey]]
  private var choices: [[String: String]]

  public init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    let stored = defaults.dictionary(forKey: "applicationAliases") as? [String: [String]] ?? [:]
    aliases = stored
    aliasKeys = stored.mapValues { $0.map(SearchKey.init) }
    choices = defaults.array(forKey: "launchChoices") as? [[String: String]] ?? []
  }

  public func aliases(for app: Application) -> [String] {
    aliases[app.url.path] ?? []
  }

  public func setAliases(_ text: String, for app: Application) {
    var seen = Set<String>()
    let names = text.split(whereSeparator: { ",，\n".contains($0) })
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty && seen.insert(SearchKey.normalize($0)).inserted }
    aliases[app.url.path] = names.isEmpty ? nil : names
    aliasKeys[app.url.path] = names.isEmpty ? nil : names.map(SearchKey.init)
    defaults.set(aliases, forKey: "applicationAliases")
  }

  public var launchQueries: [String] {
    choices.compactMap { $0["displayQuery"] ?? $0["query"] }
  }

  public func recordLaunch(_ app: Application, query: String) {
    let term = SearchKey.normalize(query)
    guard !term.isEmpty else { return }
    choices.insert(["query": term, "displayQuery": query, "path": app.url.path], at: 0)
    choices = Array(choices.prefix(200))
    defaults.set(choices, forKey: "launchChoices")
  }

  public func search(_ query: String, in apps: [Application]) -> [Application] {
    let term = SearchKey.normalize(query)
    guard !term.isEmpty else { return [] }
    // Break ties using successful launches, with more weight on the last 20.
    var usage: [String: Int] = [:]
    for (index, choice) in choices.enumerated() {
      if let path = choice["path"] { usage[path, default: 0] += index < 20 ? 3 : 1 }
    }
    let recent = choices.lazy.filter { $0["query"] == term }.prefix(5).compactMap { $0["path"] }
    var counts = [String: Int]()
    for path in recent { counts[path, default: 0] += 1 }
    let preferred = recent.max { counts[$0, default: 0] < counts[$1, default: 0] }
    return Application.search(
      query, in: apps, aliases: aliasKeys,
      preferred: preferred.flatMap { counts[$0, default: 0] >= 2 ? $0 : nil }, usage: usage)
  }
}
