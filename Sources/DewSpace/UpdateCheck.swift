import AppKit
import Combine
import Sparkle

enum AppBuild {
  static let isDev = Bundle.main.bundleIdentifier == "dev.deweyou.dewspace.dev"
  static let name = isDev ? "DewSpace Dev" : "DewSpace"
  static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
  static let number = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"

  @MainActor static let updater: SPUStandardUpdaterController? = {
    guard !isDev, Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil,
      Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil
    else { return nil }
    return SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
  }()
}

// Local builds only display version metadata. Sparkle handles all installation and verification.
enum ReleaseStatus: Equatable {
  case unpublished
  case current
  case available(String)

  static func read(_ data: Data, status: Int, installed: String) throws -> Self {
    if status == 404 { return .unpublished }
    guard status == 200, let local = Int(installed) else { throw URLError(.badServerResponse) }
    let feed = try XMLDocument(data: data, options: .nodeLoadExternalEntitiesNever)
    let namespace = "http://www.andymatuschak.org/xml-namespaces/sparkle"
    guard let item = feed.rootElement()?.elements(forName: "channel").first?
      .elements(forName: "item").first,
      let build = item.elements(forLocalName: "version", uri: namespace).first?.stringValue,
      let number = Int(build), number > 0,
      let version = item.elements(forLocalName: "shortVersionString", uri: namespace).first?.stringValue,
      version.wholeMatch(of: /[0-9]+\.[0-9]+\.[0-9]+/) != nil
    else { throw URLError(.cannotParseResponse) }
    return number > local ? .available(version) : .current
  }
}

@MainActor final class UpdateCheck: ObservableObject {
  static let shared = UpdateCheck()
  @Published private(set) var checking = false
  @Published private var ready = true
  var canCheck: Bool { ready && !checking }

  private init() {
    AppBuild.updater?.updater.publisher(for: \.canCheckForUpdates)
      .assign(to: &$ready)
  }

  func check(language: AppLanguage) {
    guard canCheck else { return }
    NSApp.activate()
    if let controller = AppBuild.updater {
      controller.checkForUpdates(nil)
      return
    }
    checking = true
    Task {
      defer { checking = false }
      let alert = NSAlert()
      alert.addButton(withTitle: language.text("OK"))
      do {
        let url = URL(string: "https://github.com/deweyou/dewspace/releases/latest/download/appcast.xml")!
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        let (data, response) = try await URLSession.shared.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch try ReleaseStatus.read(data, status: code, installed: AppBuild.number) {
        case .unpublished:
          alert.messageText = language.text("No stable release available yet.")
        case .current:
          alert.messageText = language.text("No newer version available.")
        case .available(let version):
          alert.messageText = String(format: language.text("DewSpace %@ is available."), version)
          alert.informativeText = language.text("This build checks for updates only.")
        }
      } catch {
        alert.messageText = language.text("Couldn’t check for updates. Try again later.")
        alert.alertStyle = .warning
      }
      alert.runModal()
    }
  }
}
