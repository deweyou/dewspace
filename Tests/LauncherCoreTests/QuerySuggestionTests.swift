import AppKit
import Testing

@testable import DewSpace

@Test func translationRecommendationsUseTheCurrentText() {
  for input in ["", "  ", " /tr hello", "/unknown"] {
    #expect(QuerySuggestion.matches(input).isEmpty)
  }
  for text in ["Hello World", "你好", "こんにちは", "C++", "100% ready", "a/b"] {
    #expect(QuerySuggestion.matches("  \(text) ") == [.translate(text), .search(text, .google)])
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

@Test func webAddressesKeepPathPortAndQuery() throws {
  for (input, expected) in [
    ("example.com", "https://example.com"),
    ("www.apple.com", "https://www.apple.com"),
    ("example.dev:8080/a?q=C%2B%2B#part", "https://example.dev:8080/a?q=C%2B%2B#part"),
    ("https://example.bar/path", "https://example.bar/path"),
    ("localhost:3000", "http://localhost:3000"),
    ("127.0.0.1:8080/a", "http://127.0.0.1:8080/a"),
    ("[::1]:8000", "http://[::1]:8000"),
    ("http://example.com", "http://example.com"),
  ] {
    let url = try #require(URL(string: expected))
    #expect(QuerySuggestion.matches(input) == [.open(url, query: input)])
  }
}

@Test func ambiguousOrInvalidAddressesStaySearchable() {
  for text in [
    "42", "😀", "foo.bar", "v1.2", "v1.2.3", "hello.swift", "Safari.app", "test.json",
    "node.js", "file:///tmp/test", "javascript:alert(1)", "example..com", "foo.com extra",
    "example.com:99999", "name@example.org", "https://foo.com@other.com", "999.0.0.1",
    "search example.com", ".com", "-bad.com", "foo.com\\path", "3.14",
  ] {
    let actions = QuerySuggestion.matches(text, engine: .bing)
    #expect(actions.last == .search(text, .bing))
    #expect(
      actions.allSatisfy {
        if case .open = $0 { return false }
        return true
      })
  }
}

@Test func webSearchPreservesSpecialCharacters() throws {
  let query = "C++ 入门 & a=b #1 %2B"
  for engine in SearchEngine.allCases {
    let url = engine.url(for: query)
    #expect(!url.absoluteString.contains("+"))
    let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
    #expect(components.scheme == "https")
    #expect(
      components.queryItems == [URLQueryItem(name: engine == .baidu ? "wd" : "q", value: query)])
  }
}

@Test func recommendationTitlesKeepTheOriginalQuerySeparate() throws {
  let address = try #require(QuerySuggestion.matches("github.com").first)
  let title = address.title(in: .english)
  #expect(title.query == "github.com")
  #expect(title.full == "Open “github.com” in browser")
  let query = String(repeating: "100% %@ {query} ", count: 60) + "end"
  for action in QuerySuggestion.matches(query) {
    let title = action.title(in: .english)
    #expect(title.query == query)
    #expect(title.prefix.hasSuffix("“"))
    #expect(title.suffix == "”")
  }
}
