import Foundation

public struct SearchHistory {
  private var queries: [String] = []
  private var position: Int?

  public init(queries: [String] = []) {
    for query in queries.reversed() { finish(query) }
  }

  public mutating func finish(_ query: String) {
    position = nil
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    let key = SearchKey.normalize(trimmed)
    queries.removeAll { SearchKey.normalize($0) == key }
    queries.insert(trimmed, at: 0)
    if queries.count > 20 { queries.removeLast() }
  }

  public var preview: String? { position.map { queries[$0] } }

  public mutating func previous(from input: String) -> String? {
    if let position {
      guard input == queries[position] else { return nil }
      self.position = min(position + 1, queries.count - 1)
    } else {
      guard input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !queries.isEmpty else {
        return nil
      }
      position = 0
    }
    return preview
  }

  public mutating func next() -> String? {
    guard let position else { return nil }
    self.position = position > 0 ? position - 1 : nil
    return preview ?? ""
  }

  public mutating func stopBrowsing() { position = nil }
}
