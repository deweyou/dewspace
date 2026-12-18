import Foundation

@MainActor final class ExchangeRates {
  struct Quote {
    let value: String
    let rate: String
    let date: String
  }

  private struct Rate: Codable {
    let base: String
    let quote: String
    let date: String
    let rate: Decimal
  }

  private struct Snapshot: Codable {
    let fetched: Date
    let rates: [String: Rate]
  }

  private static let key = "frankfurterUSDRates.v1"
  private let defaults: UserDefaults
  private let load: () async throws -> Data
  private var snapshot: Snapshot?
  private var pending: Task<Void, Never>?
  private var lastFailure: Date?
  var failed: Bool { lastFailure != nil }

  init(
    defaults: UserDefaults = .standard,
    load: @escaping () async throws -> Data = {
      // The only request is a fixed public table. The query and user preferences stay local.
      let url = URL(string: "https://api.frankfurter.dev/v2/rates?base=USD")!
      let request = URLRequest(
        url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
      let (data, response) = try await URLSession.shared.data(for: request)
      guard (response as? HTTPURLResponse)?.statusCode == 200 else {
        throw URLError(.badServerResponse)
      }
      return data
    }
  ) {
    self.defaults = defaults
    self.load = load
    if let data = defaults.data(forKey: Self.key) {
      snapshot = try? JSONDecoder().decode(Snapshot.self, from: data)
    }
  }

  func needsRefresh(now: Date = Date()) -> Bool {
    if let lastFailure, (0..<60).contains(now.timeIntervalSince(lastFailure)) { return false }
    guard let snapshot else { return true }
    return !(0..<21600).contains(now.timeIntervalSince(snapshot.fetched))
  }

  func refresh(now: Date = Date(), force: Bool = false) async {
    if let pending { return await pending.value }
    guard force || needsRefresh(now: now) else { return }
    let task = Task {
      defer { pending = nil }
      do {
        let rows = try JSONDecoder().decode([Rate].self, from: await load())
        var rates = [String: Rate]()
        for row in rows where Currency.codes.contains(row.quote) {
          guard row.base == "USD", row.rate > 0,
            row.date.wholeMatch(of: #/[0-9]{4}-[0-9]{2}-[0-9]{2}/#) != nil,
            rates[row.quote] == nil
          else { throw URLError(.cannotParseResponse) }
          rates[row.quote] = row
        }
        guard rates["CNY"] != nil, rates["EUR"] != nil else { throw URLError(.cannotParseResponse) }
        // A partial response must not evict previously available currencies.
        if let snapshot {
          for (code, previous) in snapshot.rates where rates[code] == nil {
            rates[code] = previous
          }
        }
        let updated = Snapshot(fetched: now, rates: rates)
        defaults.set(try JSONEncoder().encode(updated), forKey: Self.key)
        snapshot = updated
        lastFailure = nil
      } catch {
        lastFailure = now
      }
    }
    pending = task
    await task.value
  }

  func quote(_ query: CurrencyQuery) -> Quote? {
    guard let rates = snapshot?.rates else { return nil }
    let source = rates[query.from]
    let target = rates[query.to]
    guard source != nil || query.from == "USD", target != nil || query.to == "USD",
      let date = [source?.date, target?.date].compactMap({ $0 }).min()
    else { return nil }
    let rate = (target?.rate ?? 1) / (source?.rate ?? 1)
    let converted = query.amount * rate
    let locale = Locale(identifier: "en_US")
    let formatted = converted.formatted(
      .currency(code: query.to).locale(locale).presentation(.isoCode).grouping(.never))
    var amount = String(formatted.drop(while: { !$0.isNumber }))
    if converted > 0 && Decimal(string: amount) == 0 {
      amount = converted.formatted(
        .number.locale(locale).grouping(.never).precision(.significantDigits(1...4)))
    }
    let ratio = rate.formatted(
      .number.locale(locale).grouping(.never).precision(.significantDigits(1...6)))
    if query.isPair { amount = ratio }
    return Quote(
      value: "\(amount) \(query.to)", rate: "1 \(query.from) = \(ratio) \(query.to)", date: date)
  }
}
