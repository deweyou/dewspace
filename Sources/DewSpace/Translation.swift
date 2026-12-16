import Foundation
import Translation

struct TranslationQuery: Equatable {
  let text: String
  let toEnglish: Bool

  init(_ text: String) {
    self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    toEnglish = self.text.unicodeScalars.contains { $0.properties.isIdeographic }
  }

  var source: Locale.Language { Locale.Language(identifier: toEnglish ? "zh-Hans" : "en") }
  var target: Locale.Language { Locale.Language(identifier: toEnglish ? "en" : "zh-Hans") }

  private func encodedURL(_ components: URLComponents?) -> URL? {
    var url = components
    let query = components?.percentEncodedQuery
    url?.percentEncodedQuery = query?.replacingOccurrences(of: "+", with: "%2B")
    return url?.url
  }

  var baiduURL: URL? {
    var url = URLComponents(string: "https://fanyi.baidu.com/mtpe-individual/transText")
    url?.queryItems = [
      URLQueryItem(name: "query", value: text),
      URLQueryItem(name: "lang", value: toEnglish ? "zh2en" : "en2zh"),
    ]
    return encodedURL(url)
  }

  var googleURL: URL? {
    var url = URLComponents(string: "https://translate.google.com/translate_a/single")
    url?.queryItems = [
      URLQueryItem(name: "client", value: "gtx"), URLQueryItem(name: "sl", value: "auto"),
      URLQueryItem(name: "tl", value: toEnglish ? "en" : "zh-CN"),
      URLQueryItem(name: "dt", value: "t"), URLQueryItem(name: "dj", value: "1"),
      URLQueryItem(name: "q", value: text),
    ]
    return encodedURL(url)
  }
}

enum TranslationState: Equatable {
  case ready, loading, missingLanguages, rateLimited, failed
  case translated(String, provider: String)

  var output: String? {
    if case .translated(let text, _) = self { return text }
    return nil
  }
}

enum Translator {
  struct RateLimit: Error {}
  private static let session = URLSession(configuration: .ephemeral)

  static func decodeGoogle(_ data: Data) throws -> String {
    struct Response: Decodable {
      struct Sentence: Decodable { let trans: String }
      let sentences: [Sentence]
    }
    let response = try JSONDecoder().decode(Response.self, from: data)
    let text = response.sentences.map(\.trans).joined().trimmingCharacters(
      in: .whitespacesAndNewlines)
    guard !text.isEmpty else { throw URLError(.cannotParseResponse) }
    return text
  }

  static func google(_ query: TranslationQuery) async throws -> String {
    guard let url = query.googleURL else { throw URLError(.badURL) }
    let request = URLRequest(
      url: url, cachePolicy: .reloadIgnoringLocalCacheData,
      timeoutInterval: 1.5)
    let (data, response) = try await session.data(for: request)
    let code = (response as? HTTPURLResponse)?.statusCode
    if code == 429 { throw RateLimit() }
    guard code == 200 else {
      throw URLError(.badServerResponse)
    }
    return try decodeGoogle(data)
  }

  static func apple(_ query: TranslationQuery) async throws -> TranslationState {
    let status = await LanguageAvailability().status(from: query.source, to: query.target)
    try Task.checkCancellation()
    guard status == .installed else { return status == .supported ? .missingLanguages : .failed }
    let session = TranslationSession(installedSource: query.source, target: query.target)
    let response = try await session.translate(query.text)
    return .translated(response.targetText, provider: "Apple")
  }

  static func translate(
    _ query: TranslationQuery,
    online: (TranslationQuery) async throws -> String = google,
    local: (TranslationQuery) async throws -> TranslationState = apple
  ) async throws -> TranslationState {
    do {
      return .translated(try await online(query), provider: "Google")
    } catch {
      try Task.checkCancellation()
      let fallback = try await local(query)
      if error is RateLimit, fallback == .missingLanguages { return .rateLimited }
      return fallback
    }
  }
}
