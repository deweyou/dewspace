import SwiftUI

struct AboutSettings: View {
  let language: AppLanguage
  let showWelcome: () -> Void
  @State private var showingNotes = false
  @ObservedObject private var updates = UpdateCheck.shared

  var body: some View {
    VStack(spacing: 18) {
      Spacer()
      Image(nsImage: NSApp.applicationIconImage)
        .resizable().frame(width: 96, height: 96)
      VStack(spacing: 5) {
        Text(verbatim: AppBuild.name).font(.title.weight(.semibold))
        Text(verbatim: "\(AppBuild.version) (\(AppBuild.number))")
          .monospacedDigit().foregroundStyle(.secondary)
      }
      HStack(spacing: 16) {
        Button("Setup Guide", action: showWelcome).buttonStyle(.borderless)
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
      }
      Button {
        updates.check(language: language)
      } label: {
        Text(updates.checking ? "Checking…" : "Check for Updates…")
      }
      .disabled(!updates.canCheck)
      Spacer()
      Spacer()
    }
  }

  private var notes: String {
    guard
      let url = Bundle.main.url(
        forResource: "ReleaseNotes", withExtension: "txt", subdirectory: nil,
        localization: language.resolved().rawValue),
      let value = try? String(contentsOf: url, encoding: .utf8)
    else { return language.text("Release notes unavailable.") }
    return value
  }
}
