import AppKit
import Testing

@testable import DewSpace

@Test func currencyInputsAndRegionalDefaults() {
  #expect(Currency.home(locale: Locale(identifier: "zh_CN"), override: "") == "CNY")
  #expect(Currency.home(locale: Locale(identifier: "en_GB"), override: "") == "GBP")
  #expect(Currency.home(locale: Locale(identifier: "en_GB"), override: "JPY") == "JPY")
  #expect(Currency.home(locale: Locale(identifier: "en_US"), override: "invalid") == "USD")
  #expect(CurrencyQuery.parse("100 USD", home: "USD")?.to == "CNY")
  #expect(CurrencyQuery.parse("100 EUR", home: "EUR")?.to == "USD")
  #expect(CurrencyQuery.parse("100美元", home: "JPY")?.to == "JPY")
  #expect(SettingsPane.matching("exchange rates", language: .english) == [.general])
  for text in ["100美元", "100刀", "$100", "100 USD to CNY", "USD 100", "100 dollars in RMB"] {
    #expect(
      CurrencyQuery.parse(text, home: "CNY") == CurrencyQuery(amount: 100, from: "USD", to: "CNY"))
  }
  for (text, from, to) in [
    ("100欧元等于多少人民币", "EUR", "CNY"), ("100人民币转日元", "CNY", "JPY"),
    ("￥100", "CNY", "USD"), ("100港币", "HKD", "CNY"), ("100元", "CNY", "USD"),
    ("100日元", "JPY", "CNY"),
    ("€100", "EUR", "CNY"), ("US$100", "USD", "CNY"), ("100新台币", "TWD", "CNY"),
  ] {
    #expect(
      CurrencyQuery.parse(text, home: "CNY") == CurrencyQuery(amount: 100, from: from, to: to))
  }
  #expect(
    CurrencyQuery.parse("USD/CNY", home: "JPY")
      == CurrencyQuery(amount: 1, from: "USD", to: "CNY", isPair: true))
  #expect(CurrencyQuery.parse("1,234.50 USD", home: "EUR")?.amount == 1234.5)
  for text in [
    "USD", "100", "100 km", "1GB", "1+2", "1Password", "100 USD to", "1,2 USD", "USD/USD",
    "100 USD today", "100 BTC",
  ] {
    #expect(CurrencyQuery.parse(text, home: "CNY") == nil)
  }
}

private let fixture = Data(
  """
  [{"date":"2026-12-17","base":"USD","quote":"CNY","rate":7},
   {"date":"2026-12-18","base":"USD","quote":"EUR","rate":0.8},
   {"date":"2026-12-18","base":"USD","quote":"JPY","rate":150}]
  """.utf8)

@MainActor @Test func ratesPersistRefreshAndSurviveNetworkFailure() async throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  var calls = 0
  let store = ExchangeRates(defaults: defaults) {
    calls += 1
    return fixture
  }
  let query = CurrencyQuery(amount: 100, from: "EUR", to: "CNY")
  let now = Date()
  #expect(store.quote(query) == nil)
  async let first: Void = store.refresh(now: now)
  async let second: Void = store.refresh(now: now)
  _ = await (first, second)
  #expect(calls == 1)
  #expect(store.quote(query)?.value == "875.00 CNY")
  #expect(
    store.quote(CurrencyQuery(amount: 1, from: "CNY", to: "USD", isPair: true))?.value
      == "0.142857 USD")
  #expect(store.quote(query)?.date == "2026-12-17")
  #expect(store.quote(CurrencyQuery(amount: 1, from: "USD", to: "JPY"))?.value == "150 JPY")
  let reopened = ExchangeRates(defaults: defaults) {
    calls += 1
    throw URLError(.notConnectedToInternet)
  }
  await reopened.refresh(now: now.addingTimeInterval(21599))
  #expect(calls == 1)
  await reopened.refresh(now: now.addingTimeInterval(21601))
  #expect(calls == 2)
  #expect(reopened.quote(query)?.value == "875.00 CNY")
  #expect(reopened.failed)
}

@MainActor @Test func invalidResponseDoesNotReplaceSavedRates() async throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  var data = fixture
  let store = ExchangeRates(defaults: defaults) { data }
  let query = CurrencyQuery(amount: 100, from: "USD", to: "CNY")
  await store.refresh()
  for invalid in [
    "[]", "not json",
    String(decoding: fixture, as: UTF8.self).replacingOccurrences(of: "0.8", with: "-1"),
  ] {
    data = Data(invalid.utf8)
    await store.refresh(force: true)
    #expect(store.failed)
    #expect(store.quote(query)?.value == "700.00 CNY")
  }
}

@MainActor @Test func launcherUsesLatestAmountAfterFirstFetch() async throws {
  _ = NSApplication.shared
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  let store = ExchangeRates(defaults: defaults) { fixture }
  let launcher = Launcher(pasteboard: board, rates: store)
  defer { launcher.orderOut(nil) }
  func enter() {
    _ = launcher.control(
      launcher.field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
  }
  for input in ["1 USD to CNY", "123 USD to CNY"] {
    launcher.field.stringValue = input
    launcher.controlTextDidChange(
      Notification(name: NSControl.textDidChangeNotification, object: launcher.field))
  }
  enter()
  #expect(board.string(forType: .string) == nil)
  await launcher.rateTask?.value
  enter()
  #expect(board.string(forType: .string) == "861.00 CNY")
}

@MainActor @Test func returnRetriesFailedFirstDownload() async throws {
  _ = NSApplication.shared
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  var attempts = 0
  let store = ExchangeRates(defaults: defaults) {
    attempts += 1
    if attempts == 1 { throw URLError(.notConnectedToInternet) }
    return fixture
  }
  let launcher = Launcher(pasteboard: board, rates: store)
  defer { launcher.orderOut(nil) }
  launcher.field.stringValue = "100欧元等于多少人民币"
  launcher.controlTextDidChange(
    Notification(name: NSControl.textDidChangeNotification, object: launcher.field))
  func enter() {
    _ = launcher.control(
      launcher.field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
  }
  await launcher.rateTask?.value
  #expect(store.failed)
  enter()
  #expect(board.string(forType: .string) == nil)
  await launcher.rateTask?.value
  #expect(attempts == 2)
  enter()
  #expect(board.string(forType: .string) == "875.00 CNY")
}
