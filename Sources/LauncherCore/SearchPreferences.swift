import Foundation
import Observation

@MainActor @Observable
public final class SearchPreferences {
  private static let importKey = "importedApplicationPaths"
  public private(set) var importedURLs: [URL]
  @ObservationIgnored public var onImportsChanged: (([URL]) -> Void)?
  private let defaults: UserDefaults
  private var aliases: [String: [String]]
  private static let displayNameKey = "importedApplicationNames"
  private var displayNames: [String: String]
  private var customKeys: [String: [SearchKey]] = [:]
  private var choices: [[String: String]]

  public init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    let importedPaths = defaults.stringArray(forKey: Self.importKey) ?? []
    importedURLs = importedPaths.map {
      URL(filePath: $0, directoryHint: .isDirectory)
    }
    let stored = defaults.dictionary(forKey: "applicationAliases") as? [String: [String]] ?? [:]
    aliases = stored
    let names = defaults.dictionary(forKey: Self.displayNameKey) as? [String: String] ?? [:]
    let paths = Set(importedPaths)
    displayNames = names.filter { paths.contains($0.key) }
    choices = defaults.array(forKey: "launchChoices") as? [[String: String]] ?? []
    for path in Set(stored.keys).union(displayNames.keys) { updateKeys(for: path) }
  }

  public func alias(for app: Application) -> String? {
    // Older versions stored several aliases. Leave those records intact until edited.
    aliases[app.url.path]?.first
  }

  public func displayName(for app: Application) -> String {
    displayNames[app.url.path] ?? app.name
  }

  public func setDisplayName(_ value: String, for app: Application) {
    guard importedURLs.contains(where: { $0.path == app.url.path }) else { return }
    let name = value.trimmingCharacters(in: .whitespacesAndNewlines)
    saveDisplayName(name.isEmpty || name == app.name ? nil : name, for: app.url.path)
  }

  private func saveDisplayName(_ value: String?, for path: String) {
    guard displayNames[path] != value else { return }
    displayNames[path] = value
    defaults.set(displayNames, forKey: Self.displayNameKey)
    updateKeys(for: path)
  }

  private func updateKeys(for path: String) {
    let keys = [aliases[path]?.first, displayNames[path]].compactMap { $0 }.map(SearchKey.init)
    customKeys[path] = keys.isEmpty ? nil : keys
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
    saveDisplayName(nil, for: url.path)
    importedURLs.removeAll { $0.path == url.path }
    saveImports()
  }

  private func saveImports() {
    defaults.set(importedURLs.map(\.path), forKey: Self.importKey)
    onImportsChanged?(importedURLs)
  }

  public func setAlias(_ value: String, for app: Application) {
    let name = value.trimmingCharacters(in: .whitespacesAndNewlines)
    aliases[app.url.path] = name.isEmpty ? nil : [name]
    updateKeys(for: app.url.path)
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
      query, in: apps, aliases: customKeys,
      preferred: preferred.flatMap { counts[$0, default: 0] >= 2 ? $0 : nil }, usage: usage)
  }
}
