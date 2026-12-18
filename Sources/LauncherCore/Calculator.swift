import Foundation

public enum Calculator {
  private static let symbols = [
    ("×", "*"), ("÷", "/"), ("−", "-"), ("乘以", "*"), ("除以", "/"),
    ("加上", "+"), ("减去", "-"), ("加", "+"), ("减", "-"), ("乘", "*"),
    ("除", "/"), ("取余", "mod"), ("度", "°"), ("阶乘", "!"), ("圆周率", "π"),
  ]

  private static let englishOperators = [
    ("plus", "+"), ("minus", "-"), ("times", "*"), ("multiplied by", "*"),
    ("divided by", "/"), ("to the power of", "^"), ("square root of", "√"),
    ("percent", "%"),
  ]

  public static func result(for query: String) -> String? {
    // Keep parsing and recursion bounded while typing or pasting into the launcher.
    guard query.utf8.count <= 512 else { return nil }
    var input = query.folding(options: .widthInsensitive, locale: nil).lowercased()
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard input.contains(where: \.isNumber) || input.contains("π") || input.contains("圆周率")
      || input.contains("(") || input.contains(where: { "+-*/^".contains($0) })
    else { return nil }
    for (word, symbol) in symbols where input.contains(word) {
      input = input.replacingOccurrences(of: word, with: symbol)
    }
    if input.contains(where: \.isWhitespace) {
      input = input.split(whereSeparator: \.isWhitespace).joined(separator: " ")
      for (phrase, symbol) in englishOperators where input.contains(phrase) {
        input = input.replacingOccurrences(
          of: #"\b"# + phrase + #"\b"#, with: symbol, options: .regularExpression)
      }
    }
    if input.contains("次方") {
      input = input.replacingOccurrences(
        of: #"的\s*(-?[0-9]+)\s*次方"#, with: "^$1", options: .regularExpression)
    }
    var parser = Parser(input: input[...])
    guard var value = parser.expression(), parser.hasOperation, !value.isNaN else { return nil }
    _ = parser.take("=")
    guard parser.input.isEmpty else { return nil }

    // Leading fractional zeros should not consume the 15-digit precision budget.
    let magnitude = value.magnitude.description
    let zeros = magnitude.hasPrefix("0.") ? magnitude.dropFirst(2).prefix { $0 == "0" }.count : 0
    let scale = 15 + zeros
    guard value.exponent < -scale else { return value.description }
    var rounded = Decimal()
    NSDecimalRound(&rounded, &value, scale, .plain)
    return rounded.description
  }

  private struct Parser {
    var input: Substring
    var hasOperation = false

    mutating func take(_ token: String) -> Bool {
      input = input.drop(while: \.isWhitespace)
      guard input.hasPrefix(token) else { return false }
      input = input.dropFirst(token.count)
      return true
    }

    mutating func number() -> Decimal? {
      let literal = input.prefix { $0.isASCII && ($0.isNumber || $0 == ".") }
      guard literal.contains(where: \.isNumber), literal.count <= 38,
        literal.filter({ $0 == "." }).count <= 1,
        let value = Decimal(string: String(literal), locale: Locale(identifier: "en_US_POSIX"))
      else { return nil }
      input = input.dropFirst(literal.count)
      guard input.first == "e" else { return value }
      input.removeFirst()
      let negative = input.first == "-"
      if negative || input.first == "+" { input.removeFirst() }
      let digits = input.prefix { $0.isASCII && $0.isNumber }
      guard let exponent = Int(digits), exponent <= 127 else { return nil }
      input = input.dropFirst(digits.count)
      hasOperation = true
      var significand = value
      var scaled = Decimal()
      let status = NSDecimalMultiplyByPowerOf10(
        &scaled, &significand, Int16(negative ? -exponent : exponent), .plain)
      return status == .noError ? scaled : nil
    }

    mutating func primary(depth: Int, percentageBase: Decimal? = nil) -> Decimal? {
      if take("-") {
        guard let value = expression(
          minimumPrecedence: 3, depth: depth + 1, percentageBase: percentageBase)
        else { return nil }
        return -value
      }
      if take("(") {
        guard let value = expression(depth: depth + 1), take(")") else { return nil }
        return value
      }
      if take("π") {
        hasOperation = true
        return .pi
      }
      if take("pi") { return .pi }
      if take("e") { return Decimal(string: "2.7182818284590452353602874713526625") }
      if take("√") {
        hasOperation = true
        guard depth < 63, let argument = primary(depth: depth + 1) else { return nil }
        return evaluate("sqrt", argument)
      }
      if input.first?.isLetter == true {
        let name = input.prefix { $0.isLetter || $0.isNumber }
        input = input.dropFirst(name.count)
        guard take("("), let argument = expression(depth: depth + 1), take(")") else { return nil }
        hasOperation = true
        return evaluate(String(name), argument)
      }
      return number()
    }

    func evaluate(_ name: String, _ argument: Decimal) -> Decimal? {
      guard let x = Double(argument.description), x.isFinite else { return nil }
      let result: Double
      switch name {
      case "sqrt" where x >= 0: result = sqrt(x)
      case "ln" where x > 0: result = log(x)
      case "log2" where x > 0: result = log2(x)
      case "log", "log10": result = log10(x)
      case "sin": result = sin(x)
      case "cos": result = cos(x)
      case "tan" where abs(cos(x)) > 1e-15: result = tan(x)
      default: return nil
      }
      guard result.isFinite else { return nil }
      // Suppress floating-point residue at multiples of π/2.
      if ["sin", "cos", "tan"].contains(name), abs(x) > 1, abs(result) < 1e-15 { return 0 }
      return Decimal(string: String(format: "%.15g", result))
    }

    // Foundation can wrap the exponent before reporting Decimal underflow.
    private func product(_ lhs: Decimal, _ rhs: Decimal) -> Decimal? {
      guard !lhs.isNaN, !rhs.isNaN else { return nil }
      if lhs == 0 || rhs == 0 { return 0 }
      guard lhs.exponent + rhs.exponent >= -128 else { return nil }
      let result = lhs * rhs
      return result.isNaN ? nil : result
    }

    private func power(_ base: Decimal, _ exponent: Int) -> Decimal? {
      if exponent == 0 { return 1 }
      if exponent == 1 { return base }
      guard let half = power(base, exponent / 2), let square = product(half, half) else {
        return nil
      }
      return exponent.isMultiple(of: 2) ? square : product(square, base)
    }

    mutating func expression(
      minimumPrecedence: Int = 0, depth: Int = 0, percentageBase: Decimal? = nil
    ) -> Decimal? {
      guard depth < 64, var left = primary(depth: depth, percentageBase: percentageBase)
      else { return nil }
      if take("的") {
        if take("平方根") {
          guard let root = evaluate("sqrt", left) else { return nil }
          left = root
        } else {
          guard let percent = number(), take("%") else { return nil }
          guard let amount = product(left, percent / 100) else { return nil }
          left = amount
        }
        hasOperation = true
      }
      if take("!") {
        guard left >= 0, left <= 34, let n = Int(left.description) else { return nil }
        left = (1..<(n + 1)).reduce(Decimal(1)) { $0 * Decimal($1) }
        hasOperation = true
      }
      if take("°") {
        guard let radians = product(left / 180, .pi) else { return nil }
        left = radians
        hasOperation = true
      } else if take("%") {
        left /= 100
        hasOperation = true
        input = input.drop(while: \.isWhitespace)
        if take("of") {
          guard let base = expression(minimumPrecedence: 3, depth: depth + 1) else { return nil }
          guard let amount = product(left, base) else { return nil }
          left = amount
        } else if let percentageBase, input.first.map({ "+-)=".contains($0) }) ?? true {
          // A standalone percentage following + or - is relative to the previous value.
          guard let amount = product(left, percentageBase) else { return nil }
          left = amount
        }
      }

      while true {
        input = input.drop(while: \.isWhitespace)
        guard let first = input.first else { return left }
        let op = input.hasPrefix("mod") ? "mod" : String(first)
        let precedence: Int
        switch op {
        case "+", "-": precedence = 1
        case "*", "/", "mod": precedence = 2
        case "^": precedence = 3
        default: return left
        }
        guard precedence >= minimumPrecedence else { return left }
        input = input.dropFirst(op.count)
        hasOperation = true
        // Powers associate to the right, other operators to the left.
        guard let right = expression(
          minimumPrecedence: op == "^" ? precedence : precedence + 1, depth: depth + 1,
          percentageBase: precedence == 1 ? left : nil)
        else { return nil }
        switch op {
        case "+": left += right
        case "-": left -= right
        case "*":
          guard let result = product(left, right) else { return nil }
          left = result
        case "/":
          guard right != 0 else { return nil }
          left /= right
        case "mod":
          guard let a = Int(left.description), let b = Int(right.description), b != 0 else { return nil }
          left = b == -1 ? 0 : Decimal(a % b)
        case "^":
          guard abs(right) <= 1024 else { return nil }
          let exponent = NSDecimalNumber(decimal: right).intValue
          guard Decimal(exponent) == right, left != 0 || exponent > 0 else { return nil }
          guard let result = power(left, abs(exponent)) else { return nil }
          left = exponent < 0 ? 1 / result : result
        default: return nil
        }
        guard !left.isNaN else { return nil }
      }
    }
  }
}
