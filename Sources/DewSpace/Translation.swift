import Alamofire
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

  // Match Easydict 2.28.1's GTX text translation request.
  func googleRequest(in session: Session) -> DataRequest {
    let parameters: Parameters = [
      "client": "gtx", "dj": "1", "dt": "t", "ie": "UTF-8", "q": text,
      "sl": toEnglish ? "zh-CN" : "en", "tl": toEnglish ? "en" : "zh-CN",
    ]
    return session.request(
      "https://translate.google.com/translate_a/single", method: .get,
      parameters: parameters,
      requestModifier: { $0.timeoutInterval = 15 }
    ).validate(statusCode: 200..<300)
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

  static func decodeGoogle(_ data: Data) throws -> String {
    struct Response: Decodable {
      struct Sentence: Decodable { let trans: String? }
      let sentences: [Sentence]
    }
    let response = try JSONDecoder().decode(Response.self, from: data)
    let text = response.sentences.compactMap(\.trans).joined().trimmingCharacters(
      in: .whitespacesAndNewlines)
    guard !text.isEmpty else { throw URLError(.cannotParseResponse) }
    return text
  }

  // Keep the anonymous web session in memory, separate from other app traffic.
  private static let googleSession = Session(configuration: .af.ephemeral)
  private static let home = URL(string: "https://translate.google.com/")!

  static func google(_ query: TranslationQuery) async throws -> String {
    try await google(query, in: googleSession)
  }

  static func google(_ query: TranslationQuery, in session: Session) async throws -> String {
    try Task.checkCancellation()
    let cookies = session.session.configuration.httpCookieStorage?.cookies(for: home) ?? []
    if cookies.isEmpty {
      // Start a session without sending the user's text to the homepage.
      let page = session.request(home, requestModifier: { $0.timeoutInterval = 5 })
        .validate(statusCode: 200..<300)
      _ = try await googleData(page)
    }
    try Task.checkCancellation()
    let data = try await googleData(query.googleRequest(in: session))
    return try decodeGoogle(data)
  }

  private static func googleData(_ request: DataRequest) async throws -> Data {
    let response = await request.serializingData().response
    try Task.checkCancellation()
    if response.response?.statusCode == 429 { throw RateLimit() }
    return try response.result.get()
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
