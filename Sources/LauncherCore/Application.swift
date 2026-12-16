import Foundation

public struct Application: Identifiable, Sendable {
  public let url: URL
  public let name: String
  private let keys: Set<String>
  public var id: URL { url }

  init(url: URL, name: String) {
    self.url = url
    self.name = name
    keys = [Self.normalize(name), Self.normalize(url.deletingPathExtension().lastPathComponent)]
  }

  private static func normalize(_ text: String) -> String {
    text.folding(
      options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
      locale: .current
    ).filter { !$0.isWhitespace }
  }

  public static func search(_ query: String, in apps: [Application]) -> [Application] {
    let term = normalize(query)
    guard !term.isEmpty else { return [] }
    return apps.compactMap { app -> (Application, Int)? in
      if app.keys.contains(term) { return (app, 0) }
      if app.keys.contains(where: { $0.hasPrefix(term) }) { return (app, 1) }
      if app.keys.contains(where: { $0.contains(term) }) { return (app, 2) }
      return nil
    }.sorted { lhs, rhs in
      if lhs.1 != rhs.1 { return lhs.1 < rhs.1 }
      return lhs.0.name.localizedStandardCompare(rhs.0.name) == .orderedAscending
    }.map(\.0)
  }

  public static func installed() -> [Application] {
    let roots = [
      URL(filePath: "/Applications"), URL(filePath: "/System/Applications"),
      URL.homeDirectory.appending(path: "Applications"),
    ]
    let finder = URL(filePath: "/System/Library/CoreServices/Finder.app")
    return scan(roots) + [Application(url: finder, name: displayName(finder))]
  }

  private static func displayName(_ url: URL) -> String {
    let name = FileManager.default.displayName(atPath: url.path)
    return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
  }

  static func scan(_ roots: [URL]) -> [Application] {
    let files = FileManager.default
    var apps: [Application] = []
    var seen = Set<URL>()
    for root in roots {
      guard
        let entries = files.enumerator(
          at: root, includingPropertiesForKeys: [.isDirectoryKey],
          options: [.skipsHiddenFiles, .skipsPackageDescendants])
      else { continue }
      for case let url as URL in entries where url.pathExtension.lowercased() == "app" {
        entries.skipDescendants()
        guard let bundle = Bundle(url: url), bundle.executableURL != nil,
          bundle.object(forInfoDictionaryKey: "LSBackgroundOnly") as? Bool != true,
          seen.insert(url.resolvingSymlinksInPath()).inserted
        else { continue }
        apps.append(Application(url: url, name: displayName(url)))
      }
    }
    return apps
  }
}
