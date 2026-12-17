import AppKit
import Testing

@testable import DewSpace

@MainActor @Test func shortcutSelectionCanBeReplacedOrSubmitted() throws {
  _ = NSApplication.shared
  let launcher = Launcher { _ in
    Issue.record("Opening and editing a selection must not translate it")
    return .failed
  }
  defer { launcher.orderOut(nil) }
  launcher.toggle { " Hello\r\n  World  " }
  let editor = try #require(launcher.field.currentEditor() as? NSTextView)
  #expect(editor.string == "Hello World")
  #expect(editor.selectedRange() == NSRange(location: 0, length: 11))
  editor.insertText("new", replacementRange: editor.selectedRange())
  #expect(editor.string == "new")
  launcher.orderOut(nil)
  launcher.toggle()
  #expect(launcher.field.stringValue.isEmpty)
}

@MainActor @Test func selectionUsesRecommendationsOnlyOnReturn() async throws {
  _ = NSApplication.shared
  var calls: [String] = []
  let launcher = Launcher { query in
    calls.append(query.text)
    return .translated("你好", provider: "Google")
  }
  defer { launcher.orderOut(nil) }
  launcher.toggle { "Hello World" }
  let editor = try #require(launcher.field.currentEditor() as? NSTextView)
  #expect(launcher.translation == .ready)
  #expect(calls.isEmpty)
  _ = launcher.control(
    launcher.field, textView: editor, doCommandBy: #selector(NSResponder.insertNewline(_:)))
  for _ in 0..<50 where launcher.translation == .loading {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(calls == ["Hello World"])
}

@MainActor @Test func dismissedSelectionIsNotStoredInHistory() throws {
  _ = NSApplication.shared
  let launcher = Launcher()
  defer { launcher.orderOut(nil) }
  let privateText = UUID().uuidString
  launcher.toggle { privateText }
  launcher.orderOut(nil)
  launcher.toggle { " \r\n  " }
  let editor = try #require(launcher.field.currentEditor() as? NSTextView)
  #expect(editor.string.isEmpty)
  _ = launcher.control(
    launcher.field, textView: editor, doCommandBy: #selector(NSResponder.moveUp(_:)))
  #expect(editor.string != privateText)
}
