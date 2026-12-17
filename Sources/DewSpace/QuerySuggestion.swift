import Foundation
import Network

enum QuerySuggestion: Equatable {
  case open(URL, query: String)
  case translate(String)
  case search(String, SearchEngine)

  // Bare names overlap with file names and code. Prefer search for ambiguous suffixes.
  private static let commonSuffixes: Set<String> = [
    "com", "net", "org", "edu", "gov", "mil", "int", "cn", "io", "ai", "dev", "co", "me",
    "us", "uk", "jp", "de", "fr", "ca", "au", "hk", "tw", "sg", "kr", "in", "ru", "xyz",
    "info", "biz", "cc", "tv", "gg", "so", "site", "cloud", "tech", "online", "中国", "公司", "网络",
  ]

  static func matches(_ query: String, engine: SearchEngine = .google) -> [Self] {
    let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, !text.hasPrefix("/") else { return [] }
    if let url = webURL(text) { return [.open(url, query: text)] }
    var actions: [Self] = []
    if text.contains(where: \.isLetter) { actions.append(.translate(text)) }
    actions.append(.search(text, engine))
    return actions
  }

  private static func webURL(_ text: String) -> URL? {
    guard !text.contains(where: \.isWhitespace), !text.contains("\\") else { return nil }
    let explicit = text.lowercased().hasPrefix("https://") || text.lowercased().hasPrefix("http://")
    guard var parts = URLComponents(string: explicit ? text : "https://" + text),
      let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme),
      let host = parts.host?.lowercased(), !host.isEmpty, parts.user == nil, parts.password == nil,
      (1...65535).contains(parts.port ?? 443)
    else { return nil }
    // IPv4Address accepts abbreviated addresses like "42" and "3.14".
    let labels = host.split(separator: ".", omittingEmptySubsequences: false)
    let isIPv4 =
      labels.count == 4
      && labels.allSatisfy { part in
        guard let byte = UInt8(part) else { return false }
        return String(byte) == part
      }
    let isIPv6 =
      host.hasPrefix("[") && host.hasSuffix("]")
      && IPv6Address(String(host.dropFirst().dropLast())) != nil
    if host == "localhost" || isIPv4 || isIPv6 {
      if !explicit { parts.scheme = "http" }
      return parts.url
    }
    guard host.utf8.count <= 253,
      labels.allSatisfy({ label in
        (1...63).contains(label.utf8.count) && label.first != "-" && label.last != "-"
          && label.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
      }), let suffix = labels.last, suffix.contains(where: \.isLetter)
    else { return nil }
    if !explicit {
      guard labels.count >= 2,
        labels.dropLast().contains(where: { $0.contains(where: \.isLetter) }),
        commonSuffixes.contains(String(suffix))
          || (suffix == "app" && (labels.count > 2 || !parts.path.isEmpty))
      else { return nil }
    }
    return parts.url
  }

  var symbol: String {
    switch self {
    case .open: "globe"
    case .translate: SlashCommand.translate.symbol
    case .search: "magnifyingglass"
    }
  }

  struct Title {
    let prefix: String
    let query: String
    let suffix: String

    var full: String { prefix + query + suffix }

    init(_ template: String, query: String) {
      let parts = template.components(separatedBy: "{query}")
      prefix = parts[0]
      self.query = query
      suffix = parts.dropFirst().first ?? ""
    }
  }

  func title(in language: AppLanguage) -> Title {
    switch self {
    case .open(_, let text):
      Title(language.text("Open “{query}” in browser"), query: text)
    case .translate(let text):
      Title(language.text("Translate “{query}”"), query: text)
    case .search(let text, let engine):
      Title(String(format: language.text("Search %@ for “{query}”"), engine.rawValue), query: text)
    }
  }
}
