import Foundation
import Testing

@testable import DewSpace

@Test func speechRequestsPreserveTextAndLanguage() throws {
  for provider in [OnlineSpeech.google, .youdao] {
    for (text, language) in [("C++ & B #1?", "en-US"), ("早上好", "zh-CN")] {
      let url = try #require(provider.request(text, language: language).url)
      let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
      let params = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
      #expect(!url.absoluteString.contains("+"))
      if provider == .google {
        #expect(params["q"] == text)
        #expect(params["tl"] == language)
      } else {
        #expect(params["audio"] == text)
        #expect(params["le"] == String(language.prefix(2)))
      }
    }
  }
}

@MainActor @Test(arguments: [1, 2, 3])
func speechStopsAtFirstPlayableVoice(successAt: Int) async {
  var attempts: [String] = []
  await OnlineSpeech.speak(
    "hello", language: "en-US",
    load: { request in
      attempts.append(request.url?.host ?? "")
      if successAt == 2 && attempts.count == 1 { throw URLError(.timedOut) }
      return Data([1])
    },
    play: { _ in attempts.count == successAt },
    system: { attempts.append("apple") })
  #expect(attempts == Array(["translate.google.com", "dict.youdao.com", "apple"].prefix(successAt)))
}

@MainActor @Test func offlineSpeechSkipsSecondNetworkRequest() async {
  var attempts = 0
  var usedSystem = false
  await OnlineSpeech.speak(
    "早上好", language: "zh-CN",
    load: { _ in
      attempts += 1
      throw URLError(.notConnectedToInternet)
    },
    play: { _ in Issue.record("Unexpected playback"); return false },
    system: { usedSystem = true })
  #expect(attempts == 1)
  #expect(usedSystem)
}

@MainActor @Test func cancelledDownloadCannotStartSpeechOrFallback() async {
  let task = Task { @MainActor in
    await OnlineSpeech.speak(
      "hello", language: "en-US",
      load: { _ in
        withUnsafeCurrentTask { $0?.cancel() }
        return Data([1])
      },
      play: { _ in Issue.record("Played cancelled audio"); return false },
      system: { Issue.record("Started cancelled fallback") })
  }
  await task.value
}

@MainActor @Test func longSpeechStaysOnDevice() async {
  var usedSystem = false
  await OnlineSpeech.speak(
    String(repeating: "好", count: 201), language: "zh-CN",
    load: { _ in Issue.record("Unexpected upload"); return Data() },
    play: { _ in false },
    system: { usedSystem = true })
  #expect(usedSystem)
}
