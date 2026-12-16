import Cocoa
import Testing

@testable import DewSpace

@MainActor @Test func shortcutRecording() throws {
  func key(_ flags: NSEvent.ModifierFlags) throws -> NSEvent {
    try #require(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: flags,
        timestamp: 0, windowNumber: 0, context: nil,
        characters: " ", charactersIgnoringModifiers: " ", isARepeat: false, keyCode: 49))
  }
  let space = try key([])
  let shift = try key(.shift)
  let standard = try key([.command, .shift])
  #expect(Shortcut.recorded(space) == nil)
  #expect(Shortcut.recorded(shift) == nil)
  #expect(Shortcut.recorded(standard) == .standard)
}
