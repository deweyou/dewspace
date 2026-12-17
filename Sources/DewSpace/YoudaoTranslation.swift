import Alamofire
import Foundation

extension Translator {
  private static let youdaoSession = Session(configuration: .af.ephemeral)

  static func youdao(_ query: TranslationQuery) async throws -> String {
    let request = youdaoSession.request(
      "https://dict.youdao.com/jsonapi_s",
      parameters: [
        "q": query.text, "le": "en",
        "dicts": #"{"count":1,"dicts":[["fanyi","ec","ce"]]}"#,
      ]
    ).validate(statusCode: 200..<300)
    let data = try await request.serializingData().value
    return try decodeYoudao(data, query: query)
  }

  static func decodeYoudao(_ data: Data, query: TranslationQuery) throws -> String {
    typealias Object = [String: Any]
    guard let response = try JSONSerialization.jsonObject(with: data) as? Object,
      response["input"] as? String == query.text
    else { throw URLError(.cannotParseResponse) }

    let translation: String
    if let sentence = response["fanyi"] as? Object {
      guard sentence["type"] as? String == (query.toEnglish ? "zh-CHS2en" : "en2zh-CHS"),
        let text = sentence["tran"] as? String
      else { throw URLError(.cannotParseResponse) }
      translation = text
    } else {
      // Dictionary hits use a mix of literal text, spaces and linked words.
      guard let dictionary = response[query.toEnglish ? "ce" : "ec"] as? Object,
        let word = (dictionary["word"] as? [Object])?.first,
        let sense = (word["trs"] as? [Object])?.first,
        let entry = (sense["tr"] as? [Object])?.first,
        let line = entry["l"] as? Object, let parts = line["i"] as? [Any]
      else { throw URLError(.cannotParseResponse) }
      let meaning = try parts.map { part -> String in
        if let text = part as? String { return text }
        if let text = (part as? Object)?["#text"] as? String { return text }
        throw URLError(.cannotParseResponse)
      }.joined()
      // Keep the first definition suitable for copying and reading aloud.
      translation =
        query.toEnglish
        ? meaning
        : String(
          meaning.replacingOccurrences(of: #"^[a-z]+\.\s*"#, with: "", options: .regularExpression)
            .prefix { !"；：".contains($0) })
    }
    let text = translation.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { throw URLError(.cannotParseResponse) }
    return text
  }
}
