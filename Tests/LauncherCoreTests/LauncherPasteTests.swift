import AppKit
import Testing

@testable import DewSpace

@MainActor @Test func launcherPastesMultilineTextAsOneLine() throws {
  _ = NSApplication.shared
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  let launcher = Launcher(pasteboard: board) { _ in
    Issue.record("Pasting must not submit a translation")
    return .failed
  }
  let field = launcher.field
  field.selectText(nil)
  let editor = try #require(field.currentEditor() as? NSTextView)
  func paste(_ text: String) {
    board.clearContents()
    board.setString(text, forType: .string)
    #expect(editor.readSelection(from: board))
    #expect(board.string(forType: .string) == text)
  }
  let longLine = String(repeating: "word ", count: 80) + "end"
  func checkLongPaste() throws {
    editor.selectAll(nil)
    paste(String(repeating: "word ", count: 80) + "\nend")
    let layout = try #require(editor.layoutManager)
    let container = try #require(editor.textContainer)
    layout.ensureLayout(for: container)
    #expect(editor.string == longLine)
    #expect(layout.usedRect(for: container).height <= field.bounds.height)
    #expect(layout.usedRect(for: container).width > field.bounds.width)
  }
  try checkLongPaste()
  editor.selectAll(nil)
  paste("Visual\r\nStudio\n  Code\n")
  #expect(editor.string == "Visual Studio Code")
  editor.selectAll(nil)
  paste("/tr Hello\nworld")
  #expect(editor.string == "Hello world")
  #expect(launcher.translationQuery.text == "Hello world")
  #expect(launcher.translation == .ready)
  editor.setSelectedRange(NSRange(location: 6, length: 5))
  paste("new\u{2028}🌍\u{2029}\n\tfriend")
  #expect(editor.string == "Hello new 🌍 friend")
  #expect(editor.selectedRange().location == editor.string.utf16.count)
  editor.selectAll(nil)
  paste("\r\n")
  #expect(editor.string == "Hello new 🌍 friend")
  try checkLongPaste()
  #expect(launcher.translationQuery.text == longLine)
  #expect(launcher.translation == .ready)
}

@MainActor @Test(arguments: ["/tr hello", "/translate hello"])
func inlineTranslationSubmitsOnceOnReturn(_ command: String) async throws {
  _ = NSApplication.shared
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  for paste in [false, true] {
    var requests: [String] = []
    let launcher = Launcher(pasteboard: board) { query in
      requests.append(query.text)
      return .translated("你好", provider: "Google")
    }
    launcher.field.selectText(nil)
    let editor = try #require(launcher.field.currentEditor() as? NSTextView)
    if paste {
      board.clearContents()
      board.setString(command, forType: .string)
      #expect(editor.readSelection(from: board))
    } else {
      for character in command {
        editor.insertText(String(character), replacementRange: editor.selectedRange())
      }
    }
    #expect(editor.string == "hello")
    #expect(launcher.translation == .ready)
    #expect(requests.isEmpty)
    editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
    for _ in 0..<50 where launcher.translation == .loading {
      try await Task.sleep(for: .milliseconds(5))
    }
    #expect(requests == ["hello"])
    #expect(launcher.translation.output == "你好")
  }
}
