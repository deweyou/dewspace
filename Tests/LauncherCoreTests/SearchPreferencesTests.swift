import Foundation
import Testing

@testable import LauncherCore

@MainActor @Test func aliasesAndLearningSurviveRestart() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let prefs = SearchPreferences(defaults: defaults)
  let apps = ["Calculator", "Google Chrome", "Camera"].map {
    Application(url: URL(filePath: "/\($0).app"), name: $0)
  }
  let chrome = apps[1]
  prefs.setAlias(" 浏览器 ", for: chrome)
  #expect(prefs.alias(for: chrome) == "浏览器")
  #expect(prefs.search("llq", in: apps).first?.id == chrome.id)
  prefs.recordLaunch(chrome, query: "C")
  #expect(prefs.search("c", in: apps).first?.name == "Calculator")
  prefs.recordLaunch(chrome, query: " c ")
  let restored = SearchPreferences(defaults: defaults)
  #expect(restored.search("c", in: apps).first?.name == "Google Chrome")
  #expect(restored.search("ca", in: apps).first?.name == "Calculator")
  #expect(restored.search("浏览器", in: apps).first?.id == chrome.id)
  restored.setAlias("c", for: apps[2])
  #expect(restored.search("c", in: apps).first?.name == "Camera")
  restored.setAlias("", for: chrome)
  #expect(restored.search("浏览器", in: apps).isEmpty)
  #expect(restored.search("c", in: [apps[0]]).first?.name == "Calculator")
}

@MainActor @Test func usageOnlyBreaksTiesAndLearnedShortcutsSurviveFiltering() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let prefs = SearchPreferences(defaults: defaults)
  let apps = ["Calendar", "Camera", "Music", "Google Chrome"].map {
    Application(url: URL(filePath: "/\($0).app"), name: $0)
  }
  prefs.recordLaunch(apps[1], query: "cam")
  #expect(prefs.search("ca", in: apps).first?.name == "Camera")
  #expect(prefs.search("chr", in: apps).first?.name == "Google Chrome")
  prefs.recordLaunch(apps[2], query: "c")
  prefs.recordLaunch(apps[2], query: "c")
  #expect(prefs.search("c", in: apps).first?.name == "Music")
  #expect(prefs.search("ca", in: apps).first?.name == "Camera")
}

@MainActor @Test func onlyFirstLegacyAliasIsActiveUntilReplaced() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let app = Application(url: URL(filePath: "/Example.app"), name: "Example")
  let legacy = [app.url.path: ["primary", "secondary"]]
  defaults.set(legacy, forKey: "applicationAliases")
  let prefs = SearchPreferences(defaults: defaults)
  #expect(prefs.alias(for: app) == "primary")
  #expect(prefs.search("primary", in: [app]).first?.id == app.id)
  #expect(prefs.search("secondary", in: [app]).isEmpty)
  #expect(defaults.dictionary(forKey: "applicationAliases") as? [String: [String]] == legacy)
  prefs.setAlias(" A,B ", for: app)
  let restored = SearchPreferences(defaults: defaults)
  #expect(restored.alias(for: app) == "A,B")
  #expect(restored.search("a,b", in: [app]).first?.id == app.id)
  restored.setAlias("", for: app)
  #expect(restored.alias(for: app) == nil)
}

@MainActor @Test func sameNamedAppsKeepSeparateAliases() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let prefs = SearchPreferences(defaults: defaults)
  let installed = Application(url: URL(filePath: "/Applications/Example.app"), name: "Example")
  let imported = Application(url: URL(filePath: "/Tools/Example.app"), name: "Example")
  let apps = [installed, imported]
  prefs.setAlias("stable", for: installed)
  prefs.setAlias("preview", for: imported)
  #expect(Set(prefs.search("Example", in: apps).map(\.id)) == Set(apps.map(\.id)))
  #expect(prefs.search("preview", in: apps).map(\.id) == [imported.id])
  prefs.setAlias("", for: imported)
  #expect(prefs.search("stable", in: apps).map(\.id) == [installed.id])
}

@MainActor @Test func displayNamesOnlyApplyToManualImports() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let prefs = SearchPreferences(defaults: defaults)
  let url = URL(filePath: "/System/Applications/Utilities/Terminal.app")
  let app = try #require(Application.scan([], extraURLs: [url]).first)
  prefs.setDisplayName("Work Shell", for: app)
  #expect(prefs.displayName(for: app) == app.name)
  _ = try #require(prefs.addApplication(at: url))
  prefs.setDisplayName(" Work Shell ", for: app)
  prefs.setAlias("devtools", for: app)
  let restored = SearchPreferences(defaults: defaults)
  #expect(restored.displayName(for: app) == "Work Shell")
  for term in [app.name, "Terminal", "Work Shell", "devtools"] {
    #expect(restored.search(term, in: [app]).first?.id == app.id)
  }
  restored.setDisplayName(" ", for: app)
  #expect(restored.displayName(for: app) == app.name)
  #expect(restored.search("Work Shell", in: [app]).isEmpty)
  #expect(restored.search("devtools", in: [app]).first?.id == app.id)
  restored.setDisplayName("Custom", for: app)
  restored.removeImport(at: url)
  #expect(SearchPreferences(defaults: defaults).displayName(for: app) == app.name)
}
