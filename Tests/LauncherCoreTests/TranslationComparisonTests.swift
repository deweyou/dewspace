import AppKit
import Testing

@testable import DewSpace

@MainActor @Test func comparisonPreservesResultAndReturnsToCompactInput() async throws {
  _ = NSApplication.shared
  var calls = 0
  let launcher = Launcher { _ in
    calls += 1
    return .translated("こんにちは", provider: "Google")
  }
  let field = launcher.field
  field.stringValue = "/tr Hello"
  launcher.controlTextDidChange(
    Notification(name: NSControl.textDidChangeNotification, object: field))
  launcher.chooseLanguage(.japanese, for: .translation)
  let query = launcher.translationQuery
  _ = launcher.control(
    field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
  launcher.toggleComparison()
  #expect(launcher.comparing)
  for _ in 0..<50 where launcher.translation == .loading {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(launcher.translation.output == "こんにちは")
  launcher.toggleComparison()
  #expect(!launcher.comparing)
  #expect(field.stringValue == "Hello")
  #expect(launcher.translationQuery == query)
  #expect(launcher.translation.output == "こんにちは")
  #expect(calls == 1)
  launcher.toggleComparison()
  launcher.orderOut(nil)
  #expect(!launcher.comparing)
  #expect(launcher.translation == .ready)
}

@MainActor @Test func comparisonEditingInvalidatesResultAndReturnsEditedText() throws {
  _ = NSApplication.shared
  let launcher = Launcher { _ in
    Issue.record("Mode changes and edits must not submit a translation")
    return .failed
  }
  let field = launcher.field
  field.stringValue = "/tr Hello"
  launcher.controlTextDidChange(
    Notification(name: NSControl.textDidChangeNotification, object: field))
  let compact = launcher.frame
  launcher.toggleComparison()
  #expect(launcher.frame.minX == compact.minX)
  #expect(launcher.frame.maxX == compact.maxX)
  #expect(launcher.frame.maxY == compact.maxY)
  #expect(launcher.frame.height == 240)
  let editor = try #require(launcher.firstResponder as? NSTextView)
  #expect(editor.string == "Hello")
  let updated = String(repeating: "This is a long sentence. ", count: 60) + "Done."
  editor.insertText(updated, replacementRange: NSRange(location: 0, length: 5))
  launcher.contentView?.layoutSubtreeIfNeeded()
  editor.scrollToEndOfDocument(nil)
  #expect(editor.visibleRect.minY > 0)
  #expect(launcher.frame.width == compact.width)
  #expect(launcher.translationQuery.text == updated)
  #expect(launcher.translation == .ready)
  #expect(launcher.comparing)
  #expect(launcher.textView(editor, doCommandBy: #selector(NSResponder.cancelOperation(_:))))
  #expect(!launcher.comparing)
  #expect(field.stringValue == updated)
}
