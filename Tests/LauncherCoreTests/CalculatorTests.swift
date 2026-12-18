import AppKit
import LauncherCore
import Testing

@testable import DewSpace

@Test func calculationPrecedenceAndDecimals() {
  for (input, expected) in [
    ("128 * 3 + 56", "440"), ("1024/8", "128"), ("1280*0.85", "1088"),
    ("(32+18)*2", "100"), ("2^10", "1024"), ("2^3^2", "512"),
    ("-2^2", "-4"), ("2^-3", "0.125"), ("0.1+0.2", "0.3"),
    ("（.5＋1）× 4 ÷ 2 =", "3"), ("3 * -2", "-6"), ("1/3", "0.333333333333333"),
  ] {
    #expect(Calculator.result(for: input) == expected)
  }
}

@Test func incompleteAndNonArithmeticQueriesStaySearchable() {
  for input in [
    "", "42", "-42", "3.14", "Safari", "1Password", "127.0.0.1", "/tr 2+2",
    "1+2abc", "(1+2", "1 2+3", "1..2+3", "2+", "1/0", "1/(2-2)", "2^0.5",
    "10^999999", String(repeating: "(", count: 5000) + "1+1",
  ] {
    #expect(Calculator.result(for: input) == nil)
  }
}

@MainActor @Test func returnCopiesLatestCalculation() {
  _ = NSApplication.shared
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  let launcher = Launcher(pasteboard: board)
  defer { launcher.orderOut(nil) }
  for input in ["2+3", "2+3*4"] {
    launcher.field.stringValue = input
    launcher.controlTextDidChange(
      Notification(name: NSControl.textDidChangeNotification, object: launcher.field))
  }
  #expect(board.string(forType: .string) == nil)
  _ = launcher.control(
    launcher.field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
  #expect(board.string(forType: .string) == "14")
}
