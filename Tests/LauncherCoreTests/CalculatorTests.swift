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

@Test func percentagesAndIntegerOperations() {
  for (input, expected) in [
    ("15%", "0.15"), ("200*15%", "30"), ("200+15%", "230"), ("200-15%", "170"),
    ("200+-15%", "170"), ("200+10%+10%", "242"), ("200+10%*2", "200.2"), ("200/50%", "400"),
    ("17 mod 5", "2"), ("17 MOD 5 * 2", "4"), ("0!", "1"), ("5!", "120"),
    ("(2+3)!", "120"), ("2^3!", "64"), ("-3!", "-6"),
  ] {
    #expect(Calculator.result(for: input) == expected)
  }
}

@Test func scientificAndChineseExpressions() {
  for (input, expected) in [
    ("sqrt(144)", "12"), ("√81", "9"), ("√(9+7)", "4"), ("sqrt(0.01)", "0.1"),
    ("log10(100)", "2"), ("log(1000)", "3"), ("log2(8)", "3"), ("ln(e)", "1"),
    ("sin(30°)", "0.5"), ("cos(60度)", "0.5"), ("tan(45°)", "1"),
    ("sin(pi/2)", "1"), ("sin(π)", "0"), ("cos(0)", "1"),
    ("1.5e3", "1500"), ("1E-3+2e+2", "200.001"), ("1e-10*1e10", "1"),
    ("0.1^128", "0." + String(repeating: "0", count: 127) + "1"),
    ("1e-14/3", "0." + String(repeating: "0", count: 14) + "333333333333333"),
    ("-2e-14/3", "-0." + String(repeating: "0", count: 14) + "666666666666667"),
    ("100乘以3", "300"), ("（8加2）除以5", "2"), ("10减去3乘2", "4"),
    ("17取余5", "2"), ("１００乘以１５％", "15"), ("2的3次方", "8"),
  ] {
    #expect(Calculator.result(for: input) == expected)
  }
  #expect(Calculator.result(for: "π*2")?.hasPrefix("6.28318530717958") == true)
}

@Test func chineseAndEnglishArithmeticAgree() {
  for (chinese, english, expected) in [
    ("100加20", "100 plus 20", "120"),
    ("100减20", "100 minus 20", "80"),
    ("100乘以3", "100 times 3", "300"),
    ("100除以5", "100 divided by 5", "20"),
    ("2的3次方", "2 to the power of 3", "8"),
    ("100的平方根", "square root of 100", "10"),
    ("200的15%", "15% of 200", "30"),
    ("200 的 12.5％", "12.5 percent of 200", "25"),
    ("(80加20)的平方根", "Square Root Of (80 PLUS 20)", "10"),
    ("2加3乘以4", "2 plus 3 multiplied by 4", "14"),
    ("10加200的15%", "10 plus 15% of 200", "40"),
    ("2的-3次方", "2  to the power of  -3", "0.125"),
  ] {
    #expect(Calculator.result(for: chinese) == expected)
    #expect(Calculator.result(for: english) == expected)
  }
}

@Test func incompleteAndNonArithmeticQueriesStaySearchable() {
  for input in [
    "", "42", "-42", "3.14", "Safari", "1Password", "127.0.0.1", "/tr 2+2",
    "1+2abc", "(1+2", "1 2+3", "1..2+3", "2+", "1/0", "1/(2-2)", "2^0.5",
    "e", "pi", "sqrt", "sqrt(-1)", "ln(0)", "log10(-5)", "tan(90°)", "sin()",
    "(-1)!", "1.5!", "999999!", "3!!", "1 mod 0", "2.5 mod 2", "20%%",
    "1e", "1e-", "1e999999", "1e-999999", "1e 3", "100乘以", "2的3", "加班",
    "OnePlus 12", "iPhone 15 Plus", "1 plus", "100 divided", "2 to the power",
    "15% of", "15 of 200", "square root of", "200的15", "100的平方", "200的%",
    "0.1^129", "0.1^200", "1e-127^2", "1e-127*1e-127", "1e-127的1%",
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
  for input in ["2+3", "2+3*4", "sqrt(144)+17 mod 5"] {
    launcher.field.stringValue = input
    launcher.controlTextDidChange(
      Notification(name: NSControl.textDidChangeNotification, object: launcher.field))
  }
  #expect(board.string(forType: .string) == nil)
  _ = launcher.control(
    launcher.field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
  #expect(board.string(forType: .string) == "14")
}
