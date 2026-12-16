import Foundation
import Testing

@testable import LauncherCore

@Test func historySkipsEmptyAndRepeatedQueries() {
  var history = SearchHistory()
  #expect(history.previous(from: "") == nil)
  history.finish("Google Chrome")
  history.finish("终端")
  history.finish(" google chrome ")
  history.finish(" ")
  #expect(history.previous(from: "z") == nil)
  #expect(history.previous(from: "") == "google chrome")
  #expect(history.previous(from: "google chrome") == "终端")
  #expect(history.previous(from: "终端") == "终端")
  history.stopBrowsing()
  #expect(history.previous(from: "终端") == nil)
}

@MainActor @Test func recallPreservesSpellingAndReadsOldLaunches() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  defaults.set([["query": "zd", "path": "/Terminal.app"]], forKey: "launchChoices")
  let prefs = SearchPreferences(defaults: defaults)
  prefs.recordLaunch(
    Application(url: URL(filePath: "/Google Chrome.app"), name: "Google Chrome"), query: "Google Ch"
  )
  var history = SearchHistory(queries: SearchPreferences(defaults: defaults).launchQueries)
  #expect(history.previous(from: "") == "Google Ch")
  #expect(history.previous(from: "Google Ch") == "zd")
}
