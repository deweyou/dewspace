import Alamofire
import AppKit
import Testing

@testable import DewSpace

@Test func translationCommandsRequireAWordBoundary() {
  #expect(SlashCommand.matches("/tr") == [.translate])
  #expect(SlashCommand.matches("/translate") == [.translate])
  #expect(SlashCommand.translationInput("/tr ") == "")
  #expect(SlashCommand.translationInput(" /TRANSLATE  Hello world") == "Hello world")
  #expect(SlashCommand.translationInput("/tr 你好") == "你好")
  for input in ["/tr", "/tree hello", "/t hello", "tr hello", "/settings hello"] {
    #expect(SlashCommand.translationInput(input) == nil)
  }
}

private func offlineRequest(_ query: TranslationQuery) throws -> URLRequest {
  let session = Session(startRequestsImmediately: false)
  let request = query.googleRequest(in: session)
  defer { request.cancel() }
  return try request.convertible.asURLRequest()
}

@Test func translationDirectionAndEncoding() throws {
  #expect(TranslationQuery("打开 Finder").toEnglish)
  let query = TranslationQuery("  C++ & B #1?  ")
  #expect(!query.toEnglish)
  for url in [query.baiduURL, try offlineRequest(query).url] {
    let components = URLComponents(url: try #require(url), resolvingAgainstBaseURL: false)
    #expect(
      components?.queryItems?.last(where: { ["q", "query"].contains($0.name) })?.value == query.text
    )
  }
}

@Test func googleTextRequestUsesExplicitLanguageAndUTF8() throws {
  for (text, source, target) in [("Hello world", "en", "zh-CN"), ("你好世界", "zh-CN", "en")] {
    let request = try offlineRequest(TranslationQuery(text))
    #expect(request.httpMethod == "GET")
    #expect(request.timeoutInterval == 15)
    let url = try #require(request.url)
    #expect(url.host == "translate.google.com")
    #expect(url.path == "/translate_a/single")
    let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
    let params = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    #expect(
      params == [
        "client": "gtx", "dj": "1", "dt": "t", "ie": "UTF-8", "q": text,
        "sl": source, "tl": target,
      ])
  }
}

@Test func combinesSentencesAndRejectsEmptyResponses() throws {
  let data = Data(
    #"{"sentences":[{"trans":"Hello. "},{"src_translit":"hello"},{"trans":"Bye."}]}"#.utf8)
  #expect(try Translator.decodeGoogle(data) == "Hello. Bye.")
  #expect(throws: URLError.self) {
    try Translator.decodeGoogle(Data(#"{"sentences":[]}"#.utf8))
  }
}

@Test func offlineFallbackOnlyOnFailure() async throws {
  let query = TranslationQuery("hello")
  let online = try await Translator.translate(
    query, online: { _ in "你好" },
    local: { _ in
      Issue.record("Unexpected fallback")
      return .failed
    })
  #expect(online == .translated("你好", provider: "Google"))
  let offline = try await Translator.translate(
    query, online: { _ in throw URLError(.timedOut) },
    local: { _ in .translated("你好", provider: "Apple") })
  #expect(offline == .translated("你好", provider: "Apple"))
}

@Test func rateLimitWithoutOfflineLanguages() async throws {
  let result = try await Translator.translate(
    TranslationQuery("hello"), online: { _ in throw Translator.RateLimit() },
    local: { _ in .missingLanguages })
  #expect(result == .rateLimited)
}

@MainActor @Test func translationOnlySubmitsOnReturnAndInvalidatesOnEdit() async throws {
  _ = NSApplication.shared
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  var calls = 0
  let launcher = Launcher(pasteboard: board) { _ in
    calls += 1
    return .translated("你好", provider: "Google")
  }
  let field = launcher.field
  let editor = NSTextView()
  func edit(_ text: String) {
    field.stringValue = text
    editor.string = text
    launcher.controlTextDidChange(
      Notification(name: NSControl.textDidChangeNotification, object: field))
  }
  func submit() async throws {
    let handled = launcher.control(
      field, textView: editor, doCommandBy: #selector(NSResponder.insertNewline(_:)))
    #expect(handled)
    for _ in 0..<50 where launcher.translation == .loading {
      try await Task.sleep(for: .milliseconds(5))
    }
  }
  edit("/tr hello")
  #expect(field.stringValue == "hello")
  #expect(calls == 0)
  try await submit()
  #expect(launcher.translation.output == "你好")
  edit("hello!")
  #expect(launcher.translation.output == nil)
  try await submit()
  try await submit()
  #expect(calls == 2)
  #expect(board.string(forType: .string) == "你好")
  edit("/translate")
  try await submit()
  #expect(field.stringValue.isEmpty)
  editor.string = ""
  let exited = launcher.control(
    field, textView: editor, doCommandBy: #selector(NSResponder.deleteBackward(_:)))
  #expect(exited)
}

private final class GoogleSessionStub: URLProtocol, @unchecked Sendable {
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    guard let url = request.url else { return }
    let home = url.path == "/"
    let status: Int
    if home {
      // A fresh session must not put the translation text in the homepage URL.
      status = url.query == nil ? 429 : 400
    } else {
      status = url.path == "/translate_a/single" ? 200 : 404
    }
    let response = HTTPURLResponse(
      url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data(#"{"sentences":[{"trans":"你好"}]}"#.utf8))
    client?.urlProtocolDidFinishLoading(self)
  }

  override func stopLoading() {}
}

@Test func googleStartsAnAnonymousSessionOnlyWhenNeeded() async throws {
  let configuration = URLSessionConfiguration.ephemeral
  configuration.protocolClasses = [GoogleSessionStub.self]
  let session = Session(configuration: configuration)
  let query = TranslationQuery("Hello")
  await #expect(throws: Translator.RateLimit.self) {
    try await Translator.google(query, in: session)
  }
  let cookie = try #require(
    HTTPCookie(properties: [
      .name: "test", .value: "example", .domain: "translate.google.com", .path: "/",
    ]))
  let storage = try #require(session.session.configuration.httpCookieStorage)
  storage.setCookie(cookie)
  #expect(try await Translator.google(query, in: session) == "你好")
  storage.deleteCookie(cookie)
  await #expect(throws: Translator.RateLimit.self) {
    try await Translator.google(query, in: session)
  }
}

@Test func speechFollowsTranslationDirection() {
  let english = TranslationQuery("The train leaves at nine.")
  let chinese = TranslationQuery("火车九点出发。")
  #expect(SpeechPart.original.language(for: english) == "en-US")
  #expect(SpeechPart.translation.language(for: english) == "zh-CN")
  #expect(SpeechPart.original.language(for: chinese) == "zh-CN")
  #expect(SpeechPart.translation.language(for: chinese) == "en-US")
}

@MainActor @Test func unavailableSpeechDoesNotStartPlayback() {
  let speech = TranslationSpeech()
  speech.toggle(.original, query: TranslationQuery("  "), output: nil)
  #expect(speech.playing == nil)
  speech.toggle(.translation, query: TranslationQuery("Hello"), output: nil)
  #expect(speech.playing == nil)
}
