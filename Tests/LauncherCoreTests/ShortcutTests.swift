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
  #expect(Shortcut.standard.displayLabel == "⇧ ⌘ Space")
  #expect(Shortcut.standard.label == "⇧⌘Space")
}

@MainActor @Test func numericShortcutsRespectModifiersAndBounds() throws {
  func index(_ key: String, _ flags: NSEvent.ModifierFlags, count: Int = 9) throws -> Int? {
    let event = try #require(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: flags,
        timestamp: 0, windowNumber: 0, context: nil, characters: key,
        charactersIgnoringModifiers: key, isARepeat: false, keyCode: 18))
    return Launcher.shortcutIndex(event, count: count)
  }
  #expect(try index("1", .command) == 0)
  #expect(try index("9", .command) == 8)
  #expect(try index("0", .command) == nil)
  #expect(try index("2", .command, count: 1) == nil)
  #expect(try index("1", [.command, .shift]) == nil)
  #expect(try index("1", []) == nil)
}

@Test func systemShortcutRequiresEnabledExactCombination() {
  let shortcut = Shortcut.standard
  let entry: [String: Any] = [
    "kHISymbolicHotKeyEnabled": true,
    "kHISymbolicHotKeyCode": shortcut.key,
    "kHISymbolicHotKeyModifiers": shortcut.modifiers,
  ]
  #expect(shortcut.matchesEnabledSystemShortcut(in: [entry]))
  for (key, value) in [
    ("kHISymbolicHotKeyEnabled", false as Any),
    ("kHISymbolicHotKeyCode", shortcut.key + 1 as Any),
    ("kHISymbolicHotKeyModifiers", shortcut.modifiers + 1 as Any),
  ] {
    var changed = entry
    changed[key] = value
    #expect(!shortcut.matchesEnabledSystemShortcut(in: [changed]))
  }
  #expect(!shortcut.matchesEnabledSystemShortcut(in: [[:]]))
  #expect(ShortcutIssue.system(shortcut.label).isWarning)
  #expect(!ShortcutIssue.occupied(shortcut.label).isWarning)
  #expect(!ShortcutIssue.unavailable(shortcut.label).isWarning)
}
