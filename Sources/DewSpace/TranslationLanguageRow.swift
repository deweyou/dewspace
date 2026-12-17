import SwiftUI
import Translation

struct TranslationLanguageRow: View {
  let presentation: Int
  @State private var status: LanguageAvailability.Status?
  @State private var download = LanguageDownload()
  @State private var retry = false
  @State private var refresh = 0

  var body: some View {
    LabeledContent {
      if download.isPreparing {
        ProgressView().controlSize(.small)
      } else {
        switch status {
        case .installed:
          Label("Installed", systemImage: "checkmark").foregroundStyle(.secondary)
        case .supported:
          Button(retry ? "Retry" : "Download…") {
            retry = false
            download.start()
          }
        case nil:
          ProgressView().controlSize(.small)
        default:
          Text("Unavailable").foregroundStyle(.secondary)
        }
      }
    } label: {
      HStack(spacing: 10) {
        SettingsRowIcon(symbol: "translate")
        VStack(alignment: .leading, spacing: 2) {
          Text("Apple Offline Translation")
          Text("Simplified Chinese ↔ English").font(.caption).foregroundStyle(.secondary)
        }
      }
    }
    .onChange(of: presentation) { refresh += 1 }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification))
    {
      _ in refresh += 1
    }
    .task(id: refresh) {
      let availability = LanguageAvailability()
      repeat {
        let result = await availability.status(
          from: LanguageDownload.english, to: LanguageDownload.chinese)
        guard !Task.isCancelled else { return }
        status = result
        if result == .installed { retry = false }
        // Approval can return before macOS finishes installing the models.
        guard result == .supported, download.configuration != nil, !retry,
          NSApp.isActive
        else { return }
        try? await Task.sleep(for: .seconds(3))
      } while !Task.isCancelled
    }
    .translationTask(download.configuration, action: prepare)
  }

  private nonisolated func prepare(_ session: TranslationSession) async {
    guard await MainActor.run(body: { download.isPreparing }) else { return }
    let failed: Bool
    do {
      try await session.prepareTranslation()
      failed = false
    } catch {
      failed = !(error is CancellationError) && (error as NSError).code != NSUserCancelledError
    }
    await MainActor.run {
      retry = failed
      download.finish()
      refresh += 1
    }
  }
}

struct LanguageDownload {
  static let english = Locale.Language(identifier: "en")
  static let chinese = Locale.Language(identifier: "zh-Hans")
  private(set) var configuration: TranslationSession.Configuration?
  private(set) var isPreparing = false

  mutating func start() {
    guard !isPreparing else { return }
    isPreparing = true
    // SwiftUI needs a new configuration version to present the same pair again.
    if configuration == nil {
      configuration = .init(source: Self.english, target: Self.chinese)
    } else {
      configuration?.invalidate()
    }
  }

  mutating func finish() {
    isPreparing = false
  }
}
