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

@Test func slashNamesPersistAndResetWithoutChangingUsage() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  var usage = SlashCommandUsage(defaults: defaults)
  usage.record(.translate)
  let original = SlashNames()
  let custom = try original.editing([.settings: [" /S "], .translate: ["FY", " /翻译", "/search"]])
  custom.save(to: defaults)
  let loaded = SlashNames.load(from: defaults)
  #expect(loaded == custom)
  #expect(usage.matches("/", names: loaded) == [.translate, .settings])
  #expect(usage.matches("/s", names: loaded) == [.settings])
  #expect(usage.matches("/settings", names: loaded) == [])
  #expect(usage.matches("/translate", names: loaded) == [])
  #expect(SlashCommand.translationInput("/FY hello", names: loaded) == "hello")
  #expect(SlashCommand.translationInput("/翻译 hello", names: loaded) == "hello")
  #expect(SlashCommand.translationInput("/tr hello", names: loaded) == nil)
  let edited = try loaded.editing(original.fields)
  #expect(SlashCommand.matches("/s", names: edited) == [])
  original.save(to: defaults)
  #expect(SlashNames.load(from: defaults) == original)
  #expect(SlashCommandUsage(defaults: defaults).matches("/") == [.translate, .settings])
}

@Test func deletedNamesDoNotExecuteAsPrefixes() throws {
  let names = try SlashNames().editing([.settings: ["settings"], .translate: ["translate"]])
  #expect(SlashCommand.matches("/setting", names: names) == [])
  #expect(SlashCommand.matches("/TR", names: names) == [])
  #expect(SlashCommand.matches("/tra", names: names) == [.translate])
  #expect(SlashCommand.translationInput("/tr hello", names: names) == nil)
  #expect(SlashCommand.translationInput("/translate hello", names: names) == "hello")
  let reassigned = try names.editing([.settings: ["tr"], .translate: ["translate"]])
  #expect(SlashCommand.matches("/tr", names: reassigned) == [.settings])
}

@Test func invalidSlashNamesAreRejected() {
  for value in [
    [], [" "], ["/"], ["//tr"], ["two words"], ["tr", "/TR"], ["tr,other"], ["/SETTINGS"],
  ] {
    #expect(throws: SlashNames.ValidationError.self) {
      try SlashNames().editing([.settings: ["settings"], .translate: value])
    }
  }
}
