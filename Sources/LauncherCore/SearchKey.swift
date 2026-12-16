import Foundation

struct SearchKey: Sendable {
  let text: String
  private let initials: String
  private let words: [String]
  private let syllables: [String]
  private let pinyin: String

  static func normalize(_ text: String) -> String {
    text.folding(
      options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
      locale: Locale(identifier: "en_US_POSIX")
    ).filter { !$0.isWhitespace }
  }

  init(_ name: String) {
    text = Self.normalize(name)
    var tokens: [String] = []
    var token = ""
    for character in name {
      let boundary = !character.isLetter && !character.isNumber
      if boundary || (character.isUppercase && token.last?.isLowercase == true) {
        if !token.isEmpty { tokens.append(Self.normalize(token)) }
        token = ""
      }
      if !boundary { token.append(character) }
    }
    if !token.isEmpty { tokens.append(Self.normalize(token)) }
    words = tokens
    if name.range(of: #"\p{Han}"#, options: .regularExpression) != nil {
      // Foundation reads 乐 in 音乐 as lè.
      let source = name.replacingOccurrences(of: "音乐", with: " yin yue ")
      let latin = source.applyingTransform(.mandarinToLatin, reverse: false) ?? source
      syllables = latin.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        .map { Self.normalize(String($0)) }
      pinyin = syllables.joined()
      initials = String(syllables.compactMap(\.first))
    } else {
      syllables = []
      pinyin = ""
      initials = String(tokens.compactMap(\.first))
    }
  }

  func rank(_ term: String, learned: Bool = false) -> Int? {
    if text == term { return 0 }
    if pinyin == term || (initials == term && initials.count > 1) { return 1 }
    if text.hasPrefix(term) { return 2 }
    if pinyin.hasPrefix(term) || initials.hasPrefix(term) { return 3 }
    if words.dropFirst().contains(where: { $0.hasPrefix(term) }) { return 3 }
    if !learned, term.count == 1, let letter = term.first, letter.isASCII, letter.isLetter {
      return nil
    }
    if text.contains(term) { return 4 }
    if term.count < 2 { return nil }
    if matchesSyllables(term) { return 5 }
    if pinyin.contains(term) { return 6 }
    // Two scattered letters were matching many unrelated long names.
    if term.count == 2 && !learned && term.first != text.first { return nil }
    guard term.allSatisfy({ $0.isASCII && $0.isLetter || $0.isNumber }) else { return nil }
    var remaining = term[...]
    for character in text where character == remaining.first {
      remaining.removeFirst()
      if remaining.isEmpty { return text.first == term.first ? 7 : 8 }
    }
    return nil
  }

  // Each syllable can contribute its initial or a longer prefix, e.g. j + suan + q.
  private func matchesSyllables(_ term: String) -> Bool {
    guard syllables.count > 1, term.first == pinyin.first else { return false }
    var positions: Set<String.Index> = [term.startIndex]
    for syllable in syllables {
      var next = Set<String.Index>()
      for start in positions {
        var index = start
        for letter in syllable {
          guard term[index] == letter else { break }
          term.formIndex(after: &index)
          if index == term.endIndex { return true }
          next.insert(index)
        }
      }
      if next.isEmpty { break }
      positions = next
    }
    return false
  }
}
