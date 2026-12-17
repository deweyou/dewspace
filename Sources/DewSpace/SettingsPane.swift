import Foundation

enum SettingsPane: CaseIterable, Hashable {
  case general, appearance, permissions
  case applications, commands, webSearch, translation
  case about

  enum Group: CaseIterable {
    case basics, features, information
  }

  var group: Group {
    switch self {
    case .general, .appearance, .permissions: .basics
    case .applications, .commands, .webSearch, .translation: .features
    case .about: .information
    }
  }

  var label: String {
    switch self {
    case .general: "General"
    case .appearance: "Appearance"
    case .permissions: "Permissions"
    case .applications: "Applications"
    case .commands: "Commands"
    case .webSearch: "Web Search"
    case .translation: "Translation"
    case .about: "About"
    }
  }

  var symbol: String {
    switch self {
    case .general: "gearshape"
    case .appearance: "circle.lefthalf.filled"
    case .permissions: "hand.raised"
    case .applications: "square.grid.2x2"
    case .commands: "command"
    case .webSearch: "globe"
    case .translation: "translate"
    case .about: "info.circle"
    }
  }

  private var terms: [String] {
    switch self {
    case .general: ["Launcher shortcut", "Launch at login", "Show menu bar icon"]
    case .appearance: ["Interface language", "Light", "Dark", "System"]
    case .permissions: ["Allow Accessibility…", "Use selected text on shortcut"]
    case .applications: ["Search apps or aliases", "Add app", "Imported apps", "Display name"]
    case .commands: ["Slash Commands", "Search actions or aliases", "/"]
    case .webSearch: ["Browser", "Search engine"] + SearchEngine.allCases.map(\.rawValue)
    case .translation:
      [
        "Preferred languages", "First language", "Second language",
        "Apple Offline Translation", "Manage languages ↗",
      ]
    case .about: ["Setup Guide", "Release Notes", "Check for Updates…", "Version"]
    }
  }

  static func matching(_ query: String, language: AppLanguage) -> [Self] {
    let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !term.isEmpty else { return allCases }
    return allCases.filter { pane in
      ([pane.label] + pane.terms).contains {
        $0.localizedCaseInsensitiveContains(term)
          || language.text($0).localizedCaseInsensitiveContains(term)
      }
    }
  }
}
