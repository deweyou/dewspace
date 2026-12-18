import Alamofire
import AppKit
import SwiftUI
import Testing

@testable import DewSpace

private func bilingualQuery(_ text: String) -> TranslationQuery {
  TranslationQuery(text, preferences: TranslationPreferences(preferred: ["zh-Hans", "en"]))
}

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
  #expect(bilingualQuery("打开 Finder").source == .simplified)
  let query = bilingualQuery("  C++ & B #1?  ")
  #expect(query.source == .english)
  let url = try #require(offlineRequest(query).url)
  let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
  #expect(components?.queryItems?.first(where: { $0.name == "q" })?.value == query.text)
}

@Test func googleTextRequestUsesExplicitLanguageAndUTF8() throws {
  for (text, source, target) in [("Hello world", "en", "zh-CN"), ("你好世界", "zh-CN", "en")] {
    let request = try offlineRequest(bilingualQuery(text))
    #expect(request.httpMethod == "GET")
    #expect(request.timeoutInterval == 2.5)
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

@Test func translationUsesFirstSuccessfulProvider() async throws {
  let query = bilingualQuery("hello")
  let primary = try await Translator.translate(
    query, primary: { _ in "你好" },
    secondary: { _ in
      Issue.record("Unexpected Youdao request")
      return ""
    },
    local: { _ in .failed })
  #expect(primary == .translated("你好", provider: "Google"))
  let secondary = try await Translator.translate(
    query, primary: { _ in throw URLError(.timedOut) },
    secondary: { _ in "你好" }, local: { _ in .failed })
  #expect(secondary == .translated("你好", provider: "Youdao"))
  let offline = try await Translator.translate(
    query, primary: { _ in throw URLError(.badServerResponse) },
    secondary: { _ in throw URLError(.cannotParseResponse) },
    local: { _ in .translated("你好", provider: "Apple") })
  #expect(offline == .translated("你好", provider: "Apple"))
}

@Test func offlineSkipsYoudao() async throws {
  let result = try await Translator.translate(
    bilingualQuery("hello"),
    primary: { _ in throw AFError.sessionTaskFailed(error: URLError(.notConnectedToInternet)) },
    secondary: { _ in
      Issue.record("Offline")
      return ""
    },
    local: { _ in .missingLanguages })
  #expect(result == .missingLanguages)
}

@Test func deadlineCancelsSlowTranslation() async {
  await #expect(throws: URLError(.timedOut)) {
    try await Translator.within(.milliseconds(20)) {
      try await Task.sleep(for: .seconds(5))
      return "late"
    }
  }
}

@Test func cancellingTranslationDoesNotForwardText() async {
  let task = Task {
    try await Translator.translate(
      bilingualQuery("hello"),
      primary: { _ in
        try await Task.sleep(for: .seconds(5))
        return "late"
      },
      secondary: { _ in
        Issue.record("Unexpected Youdao request")
        return ""
      },
      local: { _ in
        Issue.record("Unexpected system request")
        return .failed
      })
  }
  task.cancel()
  await #expect(throws: CancellationError.self) { try await task.value }
}

@Test func youdaoHandlesSentencesAndDictionaryEntries() throws {
  let sentence = #"{"input":"打开 Finder","fanyi":{"type":"zh-CHS2en","tran":"Open Finder"}}"#
  let english =
    #"{"input":"calendar","ec":{"word":[{"trs":[{"tr":[{"l":{"i":["n. 日历；日程表"]}}]}]}]}}"#
  let chinese =
    ##"{"input":"早上好","ce":{"word":[{"trs":[{"tr":[{"l":{"i":["",{"#text":"good"}," ",{"#text":"morning"}]}}]}]}]}}"##
  for (text, input, expected) in [
    (sentence, "打开 Finder", "Open Finder"), (english, "calendar", "日历"),
    (chinese, "早上好", "good morning"),
  ] {
    #expect(
      try Translator.decodeYoudao(Data(text.utf8), query: bilingualQuery(input)) == expected)
  }
  for invalid in [
    sentence, #"{"input":"hello","fanyi":{"type":"en2zh-CHS","tran":" "}}"#,
    #"{"input":"hello","fanyi":{"type":"zh-CHS2en","tran":"hi"}}"#, "{}",
  ] {
    #expect(throws: URLError.self) {
      try Translator.decodeYoudao(Data(invalid.utf8), query: bilingualQuery("hello"))
    }
  }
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

@MainActor @Test func translateButtonStaysBesideSpeechControlAsInputChanges() async throws {
  _ = NSApplication.shared
  let launcher = Launcher { query in .translated(query.text, provider: "Google") }
  let field = launcher.field
  func typeText(_ text: String) {
    field.stringValue = text
    launcher.controlTextDidChange(
      Notification(name: NSControl.textDidChangeNotification, object: field))
  }
  typeText("/tr ")
  let controls = try #require(field.superview?.subviews)
  let button = try #require(controls.compactMap { $0 as? NSHostingView<TranslateButton> }.first)
  let speech = try #require(controls.compactMap { $0 as? NSHostingView<SpeechButton> }.first)
  #expect(button.isHidden)
  typeText("早")
  #expect(!button.isHidden)
  let start = button.frame.minX
  typeText("早上好")
  #expect(button.frame.minX == start)
  typeText(String(repeating: "早上好", count: 40))
  #expect(button.frame.minX == start)
  #expect(button.frame.minX > field.frame.maxX)
  #expect(button.frame.maxX == speech.frame.minX - 8)
  button.rootView.submit()
  #expect(button.isHidden)
  for _ in 0..<50 where launcher.translation == .loading {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(launcher.translation.output == field.stringValue)
  #expect(button.isHidden)
  typeText("早")
  #expect(!button.isHidden)
  #expect(button.frame.minX == start)
}

@MainActor @Test func compactTranslationResizesWithoutMovingTheInput() async throws {
  _ = NSApplication.shared
  let launcher = Launcher { query in
    if query.text == "error" { return .failed }
    return .translated(String(repeating: "你好。", count: query.text.count), provider: "Google")
  }
  let field = launcher.field
  var heights: [CGFloat] = []
  for input in ["/tr a", "error", String(repeating: "x", count: 200), "b"] {
    field.stringValue = input
    launcher.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
    let ready = launcher.frame
    _ = launcher.control(
      field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
    #expect(launcher.frame == ready)
    for _ in 0..<50 where launcher.translation == .loading {
      try await Task.sleep(for: .milliseconds(5))
    }
    #expect(launcher.frame.maxY == ready.maxY)
    #expect(launcher.frame.height > ready.height)
    heights.append(launcher.frame.height)
  }
  #expect(heights[0] < heights[2])
  #expect(heights[2] == 310)
  #expect(heights[3] == heights[0])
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
  let query = bilingualQuery("Hello")
  await #expect(throws: AFError.self) {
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
  await #expect(throws: AFError.self) {
    try await Translator.google(query, in: session)
  }
}

@Test func speechFollowsTranslationDirection() {
  let english = bilingualQuery("The train leaves at nine.")
  let chinese = bilingualQuery("火车九点出发。")
  #expect(SpeechPart.original.language(for: english) == "en-US")
  #expect(SpeechPart.translation.language(for: english) == "zh-CN")
  #expect(SpeechPart.original.language(for: chinese) == "zh-CN")
  #expect(SpeechPart.translation.language(for: chinese) == "en-US")
}

@MainActor @Test func unavailableSpeechDoesNotStartPlayback() {
  let speech = TranslationSpeech()
  speech.toggle(.original, query: bilingualQuery("  "), output: nil)
  #expect(speech.playing == nil)
  speech.toggle(.translation, query: bilingualQuery("Hello"), output: nil)
  #expect(speech.playing == nil)
}
