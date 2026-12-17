import Alamofire
import Foundation

extension TranslationQuery {
  // jsonapi_s translates between Simplified Chinese and a single dictionary language.
  var youdaoLanguage: String? {
    guard source == .simplified || target == .simplified else { return nil }
    let other = source == .simplified ? target : source
    switch other {
    case .english, .japanese, .korean, .french, .spanish, .german, .russian: return other.rawValue
    case .brazilian: return "pt"
    default: return nil
    }
  }
}

extension Translator {
  private static let youdaoSession = Session(configuration: .af.ephemeral)

  static func youdao(_ query: TranslationQuery) async throws -> String {
    guard let language = query.youdaoLanguage else { throw URLError(.unsupportedURL) }
    let request = youdaoSession.request(
      "https://dict.youdao.com/jsonapi_s",
      parameters: [
        "q": query.text, "le": language,
        "dicts": #"{"count":1,"dicts":[["fanyi","ec","ce","jc","cj","fc","cf","kc","ck"]]}"#,
      ]
    ).validate(statusCode: 200..<300)
    let data = try await request.serializingData().value
    return try decodeYoudao(data, query: query)
  }

  static func decodeYoudao(_ data: Data, query: TranslationQuery) throws -> String {
    typealias Object = [String: Any]
    guard let language = query.youdaoLanguage,
      let response = try JSONSerialization.jsonObject(with: data) as? Object,
      response["input"] as? String == query.text
    else { throw URLError(.cannotParseResponse) }

    let fromChinese = query.source == .simplified
    let translation: String
    if let sentence = response["fanyi"] as? Object {
      guard
        sentence["type"] as? String == (fromChinese ? "zh-CHS2\(language)" : "\(language)2zh-CHS"),
        let text = sentence["tran"] as? String
      else { throw URLError(.cannotParseResponse) }
      translation = text
    } else {
      // Dictionary hits use a mix of literal text, spaces and linked words.
      guard let key = ["en": "e", "ja": "j", "ko": "k", "fr": "f"][language],
        let dictionary = response[fromChinese ? "c" + key : key + "c"] as? Object,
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
        fromChinese
        ? meaning
        : String(
          meaning.replacingOccurrences(
            of: #"^(?:[a-z]+\.|\d+[.、]|【[^】]+】|\s)+"#, with: "", options: .regularExpression
          )
          .prefix { !"；：。".contains($0) })
    }
    let text = translation.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { throw URLError(.cannotParseResponse) }
    return text
  }
}
