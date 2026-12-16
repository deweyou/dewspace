import Foundation

public struct Application: Identifiable, Sendable {
  public let url: URL
  public let name: String
  private let keys: [SearchKey]
  public var id: URL { url }

  init(url: URL, name: String) {
    self.url = url
    self.name = name
    keys = Set([name, url.deletingPathExtension().lastPathComponent]).map(SearchKey.init)
  }

  public static func search(_ query: String, in apps: [Application]) -> [Application] {
    search(query, in: apps, aliases: [:], preferred: nil)
  }

  static func search(
    _ query: String, in apps: [Application], aliases: [String: [SearchKey]], preferred: String?,
    usage: [String: Int] = [:]
  ) -> [Application] {
    let term = SearchKey.normalize(query)
    guard !term.isEmpty else { return [] }
    return apps.compactMap { app -> (Application, Int)? in
      let learned = app.url.path == preferred
      let custom = aliases[app.url.path] ?? []
      if custom.contains(where: { $0.text == term }) { return (app, -2) }
      guard let rank = (app.keys + custom).compactMap({ $0.rank(term, learned: learned) }).min()
      else { return nil }
      if rank == 0 { return (app, -1) }
      if learned { return (app, 0) }
      return (app, rank)
    }.sorted { lhs, rhs in
      if lhs.1 != rhs.1 { return lhs.1 < rhs.1 }
      let left = usage[lhs.0.url.path, default: 0]
      let right = usage[rhs.0.url.path, default: 0]
      if left != right { return left > right }
      let order = lhs.0.name.localizedStandardCompare(rhs.0.name)
      return order == .orderedSame ? lhs.0.url.path < rhs.0.url.path : order == .orderedAscending
    }.map(\.0)
  }

  public static let roots = [
    URL(filePath: "/Applications"), URL(filePath: "/System/Applications"),
    URL.homeDirectory.appending(path: "Applications"),
  ]
  public static func installed(roots: [URL] = Application.roots, extraURLs: [URL] = [])
    -> [Application]
  {
    let finder = URL(filePath: "/System/Library/CoreServices/Finder.app")
    return scan(roots, extraURLs: [finder] + extraURLs)
  }

  private static func displayName(_ url: URL) -> String {
    let name = FileManager.default.displayName(atPath: url.path)
    return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
  }

  static func scan(_ roots: [URL], extraURLs: [URL] = []) -> [Application] {
    let files = FileManager.default
    var apps: [Application] = []
    var seen = Set<String>()

    func include(_ candidate: URL) {
      let url = candidate.resolvingSymlinksInPath()
      guard url.pathExtension.lowercased() == "app", seen.insert(url.path).inserted,
        let bundle = Bundle(url: url), let executable = bundle.executableURL,
        files.isExecutableFile(atPath: executable.path),
        bundle.object(forInfoDictionaryKey: "LSBackgroundOnly") as? Bool != true
      else { return }
      apps.append(Application(url: url, name: displayName(url)))
    }

    let keys: Set<URLResourceKey> = [.isHiddenKey, .isAliasFileKey, .isSymbolicLinkKey]
    for root in roots {
      guard
        let entries = files.enumerator(
          at: root, includingPropertiesForKeys: Array(keys),
          options: [.skipsPackageDescendants])
      else { continue }
      for case let url as URL in entries {
        guard let flags = try? url.resourceValues(forKeys: keys) else { continue }
        // Safari is a hidden symlink. Keep hidden backup folders out of the index.
        if url.lastPathComponent.hasPrefix(".")
          || (flags.isHidden == true && flags.isSymbolicLink != true)
        {
          entries.skipDescendants()
          continue
        }
        if flags.isAliasFile == true && flags.isSymbolicLink != true {
          if let target = try? URL(
            resolvingAliasFileAt: url, options: [.withoutUI, .withoutMounting])
          {
            include(target)
          }
        } else if url.pathExtension.lowercased() == "app" || flags.isSymbolicLink == true {
          entries.skipDescendants()
          include(url)
        }
      }
    }
    extraURLs.forEach(include)
    return apps
  }
}
