import AppKit
import Testing

@testable import DewSpace

@Test func languageOptionsAreDistinctAndPersistAcrossLaunches() throws {
  let languages = TranslationLanguage.allCases
  #expect(languages.count == 52)
  #expect(Set(languages.map(\.googleCode)).count == languages.count)
  for language in languages {
    #expect(TranslationLanguage.matching(language.rawValue) == language)
    #expect(language.name(in: .chinese) != language.rawValue)
    #expect(language.name(in: .english) != language.rawValue)
  }
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  var preferences = TranslationPreferences(preferred: ["zh-Hant-TW", "zh-HK", "ja-JP"])
  #expect(preferences.first == .traditional)
  #expect(preferences.second == .japanese)
  preferences.selectFirst(.japanese)
  #expect(preferences.second == .traditional)
  preferences.selectSecond(.japanese)
  #expect(preferences.first == .traditional)
  preferences.selectSecond(.portuguese)
  preferences.save(to: defaults)
  #expect(TranslationPreferences.load(from: defaults) == preferences)
}

@Test func automaticTranslationUsesBothPreferencesAndMatchesSpeech() {
  let preferences = TranslationPreferences(preferred: ["zh-CN", "ja-JP"])
  for (text, source, target, voice) in [
    ("今天的天气真好。", TranslationLanguage.simplified, TranslationLanguage.japanese, "zh-CN"),
    ("今日はいい天気ですね。", .japanese, .simplified, "ja-JP"),
    ("오늘 날씨가 좋습니다.", .korean, .simplified, "ko-KR"),
    ("Le train part à neuf heures.", .french, .simplified, "fr-FR"),
    ("calendar", .english, .simplified, "en-US"),
    ("繁體中文", .traditional, .simplified, "zh-TW"),
  ] {
    let query = TranslationQuery(text, preferences: preferences)
    #expect(query.source == source)
    #expect(query.target == target)
    #expect(SpeechPart.original.language(for: query) == voice)
    #expect(SpeechPart.translation.language(for: query) == target.voiceCode)
  }
}

@Test func unsupportedYoudaoPairSkipsNetworkAndPreservesDirection() async throws {
  let query = TranslationQuery("Hej världen", source: .swedish, target: .french)
  let result = try await Translator.translate(
    query, primary: { _ in throw URLError(.timedOut) },
    secondary: { _ in
      Issue.record("Unsupported pair")
      return ""
    },
    local: { request in
      #expect(request == query)
      return .missingLanguages
    })
  #expect(result == .missingLanguages)
  #expect(throws: URLError.self) { try OnlineSpeech.youdao.request(query.text, language: "sv-SE") }
}

@Test func youdaoChecksTheActualLanguagePair() throws {
  let query = TranslationQuery("今天天气很好。", source: .simplified, target: .japanese)
  let json = #"{"input":"今天天气很好。","fanyi":{"type":"zh-CHS2ja","tran":"今日はいい天気です。"}}"#
  #expect(try Translator.decodeYoudao(Data(json.utf8), query: query) == "今日はいい天気です。")
  let wrong = TranslationQuery(query.text, source: .simplified, target: .korean)
  #expect(throws: URLError.self) { try Translator.decodeYoudao(Data(json.utf8), query: wrong) }
}

@MainActor @Test func changingLanguageClearsStaleTranslationAndWaitsForReturn() async throws {
  _ = NSApplication.shared
  var calls: [TranslationQuery] = []
  let launcher = Launcher { query in
    calls.append(query)
    return .translated("test", provider: "Google")
  }
  let field = launcher.field
  field.stringValue = "/tr こんにちは"
  launcher.controlTextDidChange(
    Notification(name: NSControl.textDidChangeNotification, object: field))
  func submit() async throws {
    _ = launcher.control(
      field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
    for _ in 0..<50 where launcher.translation == .loading {
      try await Task.sleep(for: .milliseconds(5))
    }
  }
  launcher.chooseLanguage(.simplified, for: .translation)
  try await submit()
  #expect(launcher.translation.output == "test")
  launcher.chooseLanguage(.french, for: .translation)
  #expect(launcher.translation == .ready)
  #expect(calls.count == 1)
  try await submit()
  #expect(calls.last?.source == .japanese)
  #expect(calls.last?.target == .french)
  launcher.chooseLanguage(.french, for: .original)
  #expect(launcher.translationQuery.source != launcher.translationQuery.target)
}

@Test func dictionarySpeechExcludesUsageNotes() throws {
  let query = TranslationQuery("안녕하세요", source: .korean, target: .simplified)
  let json =
    #"{"input":"안녕하세요","kc":{"word":[{"trs":[{"tr":[{"l":{"i":["1.【常用句】你好。单词原型为 안녕하다."]}}]}]}]}}"#
  #expect(try Translator.decodeYoudao(Data(json.utf8), query: query) == "你好")
}

@MainActor @Test func manualSourcePersistsUntilAutomaticDetectionIsRestored() {
  _ = NSApplication.shared
  let launcher = Launcher()
  let field = launcher.field
  func edit(_ text: String) {
    field.stringValue = text
    launcher.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
  }
  edit("/tr こんにちは")
  #expect(launcher.translationQuery.source == .japanese)
  launcher.chooseLanguage(.french, for: .original)
  edit("오늘 날씨가 좋습니다.")
  #expect(launcher.translationQuery.source == .french)
  launcher.chooseLanguage(nil, for: .original)
  #expect(launcher.translationQuery.source == .korean)
  #expect(launcher.translation == .ready)
}
