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
