import Foundation

public enum Calculator {
  public static func result(for query: String) -> String? {
    // Keep parsing and recursion bounded while typing or pasting into the launcher.
    guard query.utf8.count <= 512, query.contains(where: \.isNumber) else { return nil }
    let input = query.folding(options: .widthInsensitive, locale: nil)
      .replacingOccurrences(of: "×", with: "*")
      .replacingOccurrences(of: "÷", with: "/")
      .replacingOccurrences(of: "−", with: "-")
    var parser = Parser(input: input[...])
    guard var value = parser.expression(), parser.hasOperation else { return nil }
    _ = parser.take("=")
    guard parser.input.isEmpty else { return nil }

    var rounded = Decimal()
    NSDecimalRound(&rounded, &value, 15, .plain)
    return rounded == 0 && value != 0 ? value.description : rounded.description
  }

  private struct Parser {
    var input: Substring
    var hasOperation = false

    mutating func take(_ character: Character) -> Bool {
      input = input.drop(while: \.isWhitespace)
      guard input.first == character else { return false }
      input.removeFirst()
      return true
    }

    mutating func expression(minimumPrecedence: Int = 0, depth: Int = 0) -> Decimal? {
      guard depth < 64 else { return nil }
      var left: Decimal
      if take("-") {
        guard let value = expression(minimumPrecedence: 3, depth: depth + 1) else { return nil }
        left = -value
      } else if take("(") {
        guard let value = expression(depth: depth + 1), take(")") else { return nil }
        left = value
      } else {
        let literal = input.prefix { $0.isASCII && ($0.isNumber || $0 == ".") }
        guard literal.contains(where: \.isNumber), literal.count <= 38,
          literal.filter({ $0 == "." }).count <= 1,
          let value = Decimal(string: String(literal), locale: Locale(identifier: "en_US_POSIX"))
        else { return nil }
        input = input.dropFirst(literal.count)
        left = value
      }

      while true {
        input = input.drop(while: \.isWhitespace)
        guard let op = input.first else { return left }
        let precedence: Int
        switch op {
        case "+", "-": precedence = 1
        case "*", "/": precedence = 2
        case "^": precedence = 3
        default: return left
        }
        guard precedence >= minimumPrecedence else { return left }
        input.removeFirst()
        hasOperation = true
        // Powers associate to the right, other operators to the left.
        guard let right = expression(
          minimumPrecedence: op == "^" ? precedence : precedence + 1, depth: depth + 1)
        else { return nil }
        switch op {
        case "+": left += right
        case "-": left -= right
        case "*": left *= right
        case "/":
          guard right != 0 else { return nil }
          left /= right
        case "^":
          guard abs(right) <= 1024 else { return nil }
          let exponent = NSDecimalNumber(decimal: right).intValue
          guard Decimal(exponent) == right, left != 0 || exponent > 0 else { return nil }
          let power = pow(left, abs(exponent))
          guard !power.isNaN, power != 0 || left == 0 else { return nil }
          left = exponent < 0 ? 1 / power : power
        default: return nil
        }
        guard !left.isNaN else { return nil }
      }
    }
  }
}
