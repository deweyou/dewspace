import AppKit
import Testing

@testable import DewSpace

@Test func slashFiltersCommandsByPrefix() {
  #expect(SlashCommand.matches("/") == SlashCommand.allCases)
  #expect(SlashCommand.matches("/set") == [.settings])
  #expect(SlashCommand.matches("  /SETTINGS ") == [.settings])
  #expect(SlashCommand.matches("/settings extra") == [])
  #expect(SlashCommand.matches("/unknown") == [])
}

@Test func regularQueriesRemainAppSearches() {
  #expect(SlashCommand.matches("") == nil)
  #expect(SlashCommand.matches("settings") == nil)
  #expect(SlashCommand.matches("a/b") == nil)
}

@Test func commandsRankByCountThenRecencyAfterFiltering() {
  var usage = SlashCommandUsage()
  #expect(usage.matches("/") == SlashCommand.allCases)
  usage.record(.translate)
  usage.record(.translate)
  usage.record(.settings)
  #expect(usage.matches("/") == [.translate, .settings])
  #expect(usage.matches("/s") == [.settings])
  #expect(usage.matches("Safari") == nil)
  usage.record(.settings)
  #expect(usage.matches("/") == [.settings, .translate])
  #expect(usage.matches("/tr") == [.translate])
}

@MainActor @Test func slashUsagePersistsAndCountsOncePerEntry() throws {
  _ = NSApplication.shared
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  func storedOrder() -> [SlashCommand]? {
    SlashCommandUsage(defaults: defaults).matches("/")
  }
  let launcher = Launcher(commandUsage: SlashCommandUsage(defaults: defaults))
  let field = launcher.field
  func edit(_ text: String) {
    field.stringValue = text
    launcher.controlTextDidChange(
      Notification(name: NSControl.textDidChangeNotification, object: field))
  }
  func enter() {
    _ = launcher.control(
      field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
  }
  edit("/tr")
  #expect(storedOrder() == SlashCommand.allCases)
  edit("/tr hello")
  edit("hello again")
  launcher.chooseLanguage(.japanese, for: .translation)
  #expect(storedOrder() == [.translate, .settings])
  launcher.orderOut(nil)
  var opened = false
  launcher.showSettings = { opened = true }
  edit("/settings")
  enter()
  #expect(opened)
  #expect(storedOrder() == [.settings, .translate])
  edit("/translate")
  enter()
  #expect(storedOrder() == [.translate, .settings])
  launcher.orderOut(nil)
  let reopened = Launcher(commandUsage: SlashCommandUsage(defaults: defaults))
  reopened.field.stringValue = "/"
  reopened.controlTextDidChange(
    Notification(name: NSControl.textDidChangeNotification, object: reopened.field))
  _ = reopened.control(
    reopened.field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
  #expect(reopened.field.stringValue.isEmpty)
}
