import Sparkle
import SwiftUI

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

struct VersionFooter: View {
  let language: AppLanguage
  @State private var showingNotes = false
  @State private var canCheck = false

  var body: some View {
    HStack(spacing: 12) {
      Text(verbatim: "v\(AppBuild.version) (\(AppBuild.number))")
        .monospacedDigit()
        .foregroundStyle(.secondary)
      Spacer(minLength: 4)
      Button("Release Notes") { showingNotes.toggle() }
        .buttonStyle(.borderless)
        .popover(isPresented: $showingNotes) {
          VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: "DewSpace \(AppBuild.version)").font(.headline)
            ScrollView {
              Text(verbatim: notes).font(.body).lineSpacing(4).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
          }
          .frame(width: 300, height: 176)
          .padding(18)
        }
      if let controller = AppBuild.updater {
        Button("Check for Updates…") { controller.checkForUpdates(nil) }
          .disabled(!canCheck)
          .onReceive(controller.updater.publisher(for: \.canCheckForUpdates)) { canCheck = $0 }
      } else {
        Link("View Releases", destination: URL(string: "https://github.com/deweyou/dewspace/releases")!)
      }
    }
    .buttonStyle(.bordered)
    .controlSize(.small)
    .font(.callout)
    .padding(.horizontal, 22)
    .padding(.bottom, 16)
  }

  private var notes: String {
    guard let url = Bundle.main.url(
      forResource: "ReleaseNotes", withExtension: "txt", subdirectory: nil,
      localization: language.resolved().rawValue),
      let value = try? String(contentsOf: url, encoding: .utf8)
    else { return language.text("Release notes unavailable.") }
    return value
  }
}
