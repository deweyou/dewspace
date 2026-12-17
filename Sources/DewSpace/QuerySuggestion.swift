import Foundation

enum QuerySuggestion: Equatable {
  case translate(String)

  private static let links = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

  static func matches(_ query: String) -> [Self] {
    let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.hasPrefix("/"), text.contains(where: \.isLetter) else { return [] }
    if !text.contains(where: \.isWhitespace) {
      let range = NSRange(text.startIndex..., in: text)
      if links?.firstMatch(in: text, range: range)?.range == range { return [] }
    }
    return [.translate(text)]
  }

  var symbol: String {
    switch self {
    case .translate: SlashCommand.translate.symbol
    }
  }

  func title(in language: AppLanguage) -> String {
    switch self {
    case .translate(let text): String(format: language.text("Translate “%@”"), text)
    }
  }
}
