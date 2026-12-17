import SwiftUI

enum SearchEngine: String, CaseIterable {
  case google = "Google"
  case bing = "Bing"
  case baidu = "Baidu"
  case duckDuckGo = "DuckDuckGo"

  static let key = "webSearchEngine"

  func url(for query: String) -> URL {
    let (host, path, parameter) =
      switch self {
      case .google: ("www.google.com", "/search", "q")
      case .bing: ("www.bing.com", "/search", "q")
      case .baidu: ("www.baidu.com", "/s", "wd")
      case .duckDuckGo: ("duckduckgo.com", "/", "q")
      }
    var components = URLComponents()
    components.scheme = "https"
    components.host = host
    components.path = path
    components.queryItems = [URLQueryItem(name: parameter, value: query)]
    // Search engines decode literal plus signs as spaces.
    components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(
      of: "+", with: "%2B")
    return components.url!
  }
}

struct Browser: Identifiable {
  static let key = "webBrowserIdentifier"
  let id: String
  let name: String
  let url: URL

  @MainActor static func installed() -> [Browser] {
    let handlers = NSWorkspace.shared.urlsForApplications(
      toOpen: URL(string: "https://example.com")!)
    var seen = Set<String>()
    return handlers.compactMap { url -> Browser? in
      guard let id = Bundle(url: url)?.bundleIdentifier, seen.insert(id).inserted else {
        return nil
      }
      return Browser(id: id, name: FileManager.default.displayName(atPath: url.path), url: url)
    }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }

  @MainActor static func open(_ url: URL) async throws {
    let id = UserDefaults.standard.string(forKey: key) ?? ""
    if !id.isEmpty, let browser = installed().first(where: { $0.id == id }) {
      _ = try await NSWorkspace.shared.open(
        [url], withApplicationAt: browser.url, configuration: .init())
    } else if !NSWorkspace.shared.open(url) {
      throw CocoaError(.fileReadUnknown)
    }
  }
}

struct BrowserSettings: View {
  @AppStorage(Browser.key) private var browser = ""
  @AppStorage(SearchEngine.key) private var engine = SearchEngine.google
  @State private var browsers: [Browser] = []

  var body: some View {
    Section {
      Picker("Browser", selection: $browser) {
        Text("System default").tag("")
        if !browser.isEmpty && !browsers.contains(where: { $0.id == browser }) {
          Text("Unavailable (using system default)").tag(browser)
        }
        ForEach(browsers) { browser in
          Text(verbatim: browser.name).tag(browser.id)
        }
      }
      Picker("Search engine", selection: $engine) {
        ForEach(SearchEngine.allCases, id: \.self) { engine in
          Text(verbatim: engine.rawValue).tag(engine)
        }
      }
    } footer: {
      Text("DewSpace opens links and search results in this browser.")
    }
    .padding(.horizontal, 8)
    .onAppear { browsers = Browser.installed() }
  }
}
