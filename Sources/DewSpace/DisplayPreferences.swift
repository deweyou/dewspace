import AppKit
import Observation

enum AppLanguage: String {
  case system, chinese = "zh-Hans", english = "en"

  func resolved(preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
    guard self == .system else { return self }
    for identifier in preferred {
      switch Locale.Language(identifier: identifier).languageCode {
      case "zh": return .chinese
      case "en": return .english
      default: continue
      }
    }
    return .english
  }

  func text(_ key: String, bundle: Bundle = .main) -> String {
    bundle.localizedString(
      forKey: key, value: nil, table: nil,
      localizations: [Locale.Language(identifier: resolved().rawValue)])
  }
}

enum AppTheme: String {
  case system, light, dark

  var appearance: NSAppearance? {
    switch self {
    case .system: nil
    case .light: NSAppearance(named: .aqua)
    case .dark: NSAppearance(named: .darkAqua)
    }
  }
}

@MainActor @Observable final class DisplayPreferences {
  private let defaults: UserDefaults
  var onChange: (() -> Void)?

  var language: AppLanguage {
    didSet {
      defaults.set(language.rawValue, forKey: "appLanguage")
      onChange?()
    }
  }

  var theme: AppTheme {
    didSet {
      defaults.set(theme.rawValue, forKey: "appTheme")
      onChange?()
    }
  }

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    language = AppLanguage(rawValue: defaults.string(forKey: "appLanguage") ?? "") ?? .system
    theme = AppTheme(rawValue: defaults.string(forKey: "appTheme") ?? "") ?? .system
  }
}
