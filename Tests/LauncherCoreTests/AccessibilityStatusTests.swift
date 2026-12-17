import AppKit
import Testing

@testable import DewSpace

@MainActor @Test func accessibilityStatusChecksOnlyWhileVisible() async throws {
  var checks = 0
  var allowed = false
  let status = AccessibilityStatus {
    checks += 1
    return allowed
  }
  #expect(checks == 0)
  status.setVisible(true)
  #expect(checks == 1)
  #expect(!status.authorized)
  allowed = true
  for _ in 0..<30 where !status.authorized {
    try await Task.sleep(for: .milliseconds(100))
  }
  #expect(status.authorized)
  status.setVisible(false)
  let paused = checks
  allowed = false
  try await Task.sleep(for: .milliseconds(1150))
  #expect(checks == paused)
  status.setVisible(true)
  #expect(!status.authorized)
  status.setVisible(false)
}
