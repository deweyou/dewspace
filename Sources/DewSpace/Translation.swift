import Alamofire
import Foundation
import Translation

struct TranslationQuery: Equatable {
  let text: String
  let source: TranslationLanguage
  let target: TranslationLanguage

  init(
    _ text: String, preferences: TranslationPreferences = .load(),
    source: TranslationLanguage? = nil, target: TranslationLanguage? = nil
  ) {
    self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    let detected = source ?? TranslationLanguage.detect(self.text, preferences: preferences)
    self.source = detected
    self.target = target.flatMap { $0 == detected ? nil : $0 } ?? preferences.target(for: detected)
  }

  // Match Easydict 2.28.1's GTX text translation request.
  func googleRequest(in session: Session) -> DataRequest {
    let parameters: Parameters = [
      "client": "gtx", "dj": "1", "dt": "t", "ie": "UTF-8", "q": text,
      "sl": source.googleCode, "tl": target.googleCode,
    ]
    return session.request(
      "https://translate.google.com/translate_a/single", method: .get,
      parameters: parameters,
      requestModifier: { $0.timeoutInterval = Translator.googleTimeout }
    ).validate(statusCode: 200..<300)
  }
}

enum TranslationState: Equatable {
  case ready, loading, missingLanguages, failed
  case translated(String, provider: String)

  var output: String? {
    if case .translated(let text, _) = self { return text }
    return nil
  }
}

enum Translator {
  static let googleTimeout: TimeInterval = 2.5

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
      let page = session.request(
        home, requestModifier: { $0.timeoutInterval = Translator.googleTimeout }
      )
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
    return try response.result.get()
  }

  static func apple(_ query: TranslationQuery) async throws -> TranslationState {
    let status = await LanguageAvailability().status(
      from: query.source.locale, to: query.target.locale)
    try Task.checkCancellation()
    guard status == .installed else { return status == .supported ? .missingLanguages : .failed }
    let session = TranslationSession(
      installedSource: query.source.locale, target: query.target.locale)
    let response = try await session.translate(query.text)
    return .translated(response.targetText, provider: "Apple")
  }

  // Bound the entire attempt, including Google's initial cookie request.
  static func within(_ limit: Duration, operation: @escaping @Sendable () async throws -> String)
    async throws -> String
  {
    try await withThrowingTaskGroup(of: String.self) { group in
      group.addTask { try await operation() }
      group.addTask {
        try await Task.sleep(for: limit)
        throw URLError(.timedOut)
      }
      defer { group.cancelAll() }
      guard let text = try await group.next() else { throw CancellationError() }
      return text
    }
  }

  static func translate(
    _ query: TranslationQuery,
    primary: @escaping @Sendable (TranslationQuery) async throws -> String = google,
    secondary: @escaping @Sendable (TranslationQuery) async throws -> String = youdao,
    local: (TranslationQuery) async throws -> TranslationState = apple
  ) async throws -> TranslationState {
    for (provider, limit, fetch) in [
      ("Google", Duration.seconds(googleTimeout), primary),
      ("Youdao", .milliseconds(1500), secondary),
    ] {
      try Task.checkCancellation()
      if provider == "Youdao", query.youdaoLanguage == nil { continue }
      do {
        let text = try await within(limit) { try await fetch(query) }
        try Task.checkCancellation()
        return .translated(text, provider: provider)
      } catch {
        try Task.checkCancellation()
        let cause = (error as? AFError)?.underlyingError ?? error
        if (cause as? URLError)?.code == .notConnectedToInternet { break }
      }
    }
    try Task.checkCancellation()
    return try await local(query)
  }
}
