import AppKit
import Testing

@testable import DewSpace

@Test func translationRecommendationsUseTheCurrentText() {
  for input in ["", "  ", " /tr hello", "/unknown", "42", "😀", "https://example.org", "www.apple.com"] {
    #expect(QuerySuggestion.matches(input).isEmpty)
  }
  for text in ["Hello World", "你好", "こんにちは", "C++", "100% ready", "a/b"] {
    #expect(QuerySuggestion.matches("  \(text) ") == [.translate(text)])
  }
}

@MainActor @Test func returnSubmitsLatestSuggestionOnceWithoutChangingSlashRanking() async throws {
  _ = NSApplication.shared
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  var requests: [String] = []
  let launcher = Launcher(commandUsage: SlashCommandUsage(defaults: defaults)) { query in
    requests.append(query.text)
    return .translated("你好，世界", provider: "Google")
  }
  defer { launcher.orderOut(nil) }
  let field = launcher.field
  for input in ["Hello", "Hello World"] {
    field.stringValue = input
    launcher.controlTextDidChange(
      Notification(name: NSControl.textDidChangeNotification, object: field))
  }
  #expect(requests.isEmpty)
  #expect(launcher.translation == .ready)
  _ = launcher.control(
    field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
  for _ in 0..<50 where launcher.translation == .loading {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(requests == ["Hello World"])
  #expect(launcher.translation.output == "你好，世界")
  #expect(SlashCommandUsage(defaults: defaults).matches("/") == SlashCommand.allCases)
}
