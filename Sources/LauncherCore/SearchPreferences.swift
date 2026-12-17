import Foundation
import Observation

@MainActor @Observable
public final class SearchPreferences {
  private static let importKey = "importedApplicationPaths"
  public private(set) var importedURLs: [URL]
  @ObservationIgnored public var onImportsChanged: (([URL]) -> Void)?
  private let defaults: UserDefaults
  private var aliases: [String: [String]]
  private var aliasKeys: [String: [SearchKey]]
  private var choices: [[String: String]]

  public init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    importedURLs = (defaults.stringArray(forKey: Self.importKey) ?? []).map {
      URL(filePath: $0, directoryHint: .isDirectory)
    }
    let stored = defaults.dictionary(forKey: "applicationAliases") as? [String: [String]] ?? [:]
    aliases = stored
    aliasKeys = stored.mapValues { $0.map(SearchKey.init) }
    choices = defaults.array(forKey: "launchChoices") as? [[String: String]] ?? []
  }

  public func aliases(for app: Application) -> [String] {
    aliases[app.url.path] ?? []
  }

  public func addApplication(at url: URL) -> Application? {
    guard let app = Application.scan([], extraURLs: [url]).first else { return nil }
    if !importedURLs.contains(where: { $0.path == app.url.path }) {
      importedURLs.insert(app.url, at: 0)
      saveImports()
    }
    return app
  }

  public func removeImport(at url: URL) {
    importedURLs.removeAll { $0.path == url.path }
    saveImports()
  }

  private func saveImports() {
    defaults.set(importedURLs.map(\.path), forKey: Self.importKey)
    onImportsChanged?(importedURLs)
  }

  public static func normalizedAliases(_ values: [String]) -> [String] {
    var seen = Set<String>()
    return values.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty && seen.insert(SearchKey.normalize($0)).inserted }
  }

  public func setAliases(_ values: [String], for app: Application) {
    let names = Self.normalizedAliases(values)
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
