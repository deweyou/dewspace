import Foundation
import NaturalLanguage

enum TranslationLanguage: String, CaseIterable, Sendable {
  case simplified = "zh-Hans"
  case traditional = "zh-Hant"
  case english = "en"
  case japanese = "ja"
  case korean = "ko"
  case french = "fr"
  case spanish = "es"
  case catalan = "ca"
  case portuguese = "pt-PT"
  case brazilian = "pt-BR"
  case italian = "it"
  case german = "de"
  case russian = "ru"
  case arabic = "ar"
  case swedish = "sv"
  case romanian = "ro"
  case thai = "th"
  case slovak = "sk"
  case dutch = "nl"
  case hungarian = "hu"
  case greek = "el"
  case danish = "da"
  case finnish = "fi"
  case polish = "pl"
  case czech = "cs"
  case turkish = "tr"
  case lithuanian = "lt"
  case latvian = "lv"
  case ukrainian = "uk"
  case bulgarian = "bg"
  case indonesian = "id"
  case malay = "ms"
  case slovenian = "sl"
  case estonian = "et"
  case vietnamese = "vi"
  case persian = "fa"
  case hindi = "hi"
  case telugu = "te"
  case tamil = "ta"
  case urdu = "ur"
  case filipino = "fil"
  case khmer = "km"
  case lao = "lo"
  case bengali = "bn"
  case burmese = "my"
  case norwegian = "nb"
  case serbian = "sr"
  case croatian = "hr"
  case mongolian = "mn"
  case hebrew = "he"
  case georgian = "ka"
  case uyghur = "ug"

  var locale: Locale.Language { Locale.Language(identifier: rawValue) }
  var googleCode: String {
    switch self {
    case .simplified: "zh-CN"
    case .traditional: "zh-TW"
    case .brazilian: "pt"
    case .filipino: "tl"
    case .norwegian: "no"
    case .hebrew: "iw"
    default: rawValue
    }
  }

  var voiceCode: String {
    if self == .arabic { return "ar-001" }
    let expanded = Locale.Language(identifier: locale.maximalIdentifier)
    guard let code = expanded.languageCode, let region = expanded.region else { return rawValue }
    return "\(code.identifier)-\(region.identifier)"
  }

  func name(in language: AppLanguage) -> String {
    Locale(identifier: language.resolved().rawValue).localizedString(forIdentifier: rawValue)
      ?? rawValue
  }

  static func matching(_ identifier: String) -> Self? {
    let language = Locale.Language(identifier: identifier)
    guard let code = language.languageCode?.identifier else { return nil }
    switch code {
    case "zh": return language.script?.identifier == "Hant" ? .traditional : .simplified
    case "pt": return language.region?.identifier == "PT" ? .portuguese : .brazilian
    case "tl": return .filipino
    case "no": return .norwegian
    default: return Self(rawValue: code)
    }
  }

  static func detect(_ text: String, preferences: TranslationPreferences) -> Self {
    guard !text.isEmpty else { return preferences.first }
    let sample = String(text.prefix(500))
    let recognizer = NLLanguageRecognizer()
    recognizer.processString(sample)
    let best = recognizer.languageHypotheses(withMaximum: 1).first
    let detected = best.flatMap { matching($0.key.rawValue) }
    if sample.unicodeScalars.contains(where: { (0x3040...0x30ff).contains($0.value) }) {
      return .japanese
    }
    if sample.unicodeScalars.contains(where: { (0xac00...0xd7a3).contains($0.value) }) {
      return .korean
    }
    if sample.unicodeScalars.contains(where: { $0.properties.isIdeographic }) {
      if detected == .japanese, (best?.value ?? 0) > 0.85 { return .japanese }
      if detected == .traditional,
        let simplified = sample.applyingTransform(.init("Hant-Hans"), reverse: false),
        simplified != sample
      {
        return .traditional
      }
      return .simplified
    }
    if let detected, let best {
      if best.key.rawValue == "pt" {
        return [preferences.first, preferences.second].first {
          $0 == .portuguese || $0 == .brazilian
        } ?? .brazilian
      }
      // Single Latin words are often ambiguous. Prefer the user's usual Latin language.
      if best.value >= 0.5 || detected.locale.script?.identifier != "Latn" { return detected }
    }
    return [preferences.first, preferences.second].first { $0.locale.script?.identifier == "Latn" }
      ?? .english
  }
}

struct TranslationPreferences: Equatable {
  private(set) var first: TranslationLanguage
  private(set) var second: TranslationLanguage
  private static let key = "translationLanguages"

  init(preferred: [String]) {
    let choices = preferred.compactMap(TranslationLanguage.matching)
    let primary = choices.first ?? .english
    first = primary
    second = choices.first { $0 != primary } ?? (primary == .english ? .simplified : .english)
  }

  static func load(from defaults: UserDefaults = .standard) -> Self {
    Self(preferred: defaults.stringArray(forKey: key) ?? Locale.preferredLanguages)
  }

  func save(to defaults: UserDefaults = .standard) {
    defaults.set([first.rawValue, second.rawValue], forKey: Self.key)
  }

  mutating func selectFirst(_ language: TranslationLanguage) {
    if language == second { second = first }
    first = language
  }

  mutating func selectSecond(_ language: TranslationLanguage) {
    if language == first { first = second }
    second = language
  }

  func target(for source: TranslationLanguage) -> TranslationLanguage {
    source == first ? second : first
  }
}
