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
  prefs.setAliases([" 浏览器", "网页", " 浏览器 "], for: chrome)
  #expect(prefs.aliases(for: chrome) == ["浏览器", "网页"])
  #expect(prefs.search("llq", in: apps).first?.id == chrome.id)
  prefs.recordLaunch(chrome, query: "C")
  #expect(prefs.search("c", in: apps).first?.name == "Calculator")
  prefs.recordLaunch(chrome, query: " c ")
  let restored = SearchPreferences(defaults: defaults)
  #expect(restored.search("c", in: apps).first?.name == "Google Chrome")
  #expect(restored.search("ca", in: apps).first?.name == "Calculator")
  #expect(restored.search("浏览器", in: apps).first?.id == chrome.id)
  restored.setAliases(["c"], for: apps[2])
  #expect(restored.search("c", in: apps).first?.name == "Camera")
  restored.setAliases([], for: chrome)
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

@MainActor @Test func aliasRowsTreatCommasAsPartOfTheName() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let app = Application(url: URL(filePath: "/Example.app"), name: "Example")
  let prefs = SearchPreferences(defaults: defaults)
  prefs.setAliases([" A,B ", "中文，别名", "a,b", ""], for: app)
  let restored = SearchPreferences(defaults: defaults)
  #expect(restored.aliases(for: app) == ["A,B", "中文，别名"])
  #expect(restored.search("a,b", in: [app]).first?.id == app.id)
  restored.setAliases([], for: app)
  #expect(restored.aliases(for: app).isEmpty)
}

@MainActor @Test func sameNamedAppsKeepSeparateAliases() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let prefs = SearchPreferences(defaults: defaults)
  let installed = Application(url: URL(filePath: "/Applications/Example.app"), name: "Example")
  let imported = Application(url: URL(filePath: "/Tools/Example.app"), name: "Example")
  let apps = [installed, imported]
  prefs.setAliases(["stable"], for: installed)
  prefs.setAliases(["preview"], for: imported)
  #expect(Set(prefs.search("Example", in: apps).map(\.id)) == Set(apps.map(\.id)))
  #expect(prefs.search("preview", in: apps).map(\.id) == [imported.id])
  prefs.setAliases([], for: imported)
  #expect(prefs.search("stable", in: apps).map(\.id) == [installed.id])
}
