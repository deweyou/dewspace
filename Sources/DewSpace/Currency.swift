import Foundation

enum Currency {
  static let key = "homeCurrency"
  static let common = ["USD", "CNY", "EUR", "JPY", "HKD", "TWD", "GBP", "KRW", "SGD", "AUD", "CAD"]
  // Exclude withdrawn currencies still listed by some versions of macOS.
  static let codes = Set(Locale.commonISOCurrencyCodes)
    .subtracting(["BGN", "CUC", "HRK", "SLL", "VEF"]).union(["CNH", "SLE", "XCG", "ZWG"])

  static func home(locale: Locale = .current, override: String) -> String {
    if codes.contains(override) { return override }
    if let regional = locale.currency?.identifier, codes.contains(regional) { return regional }
    return "USD"
  }

  private static let names: [String: String] = {
    var names = [String: String]()
    for code in codes {
      for language in ["zh_CN", "en_US"] {
        if let name = Locale(identifier: language).localizedString(forCurrencyCode: code) {
          names[name.lowercased()] = code
          if language == "en_US" { names[name.lowercased() + "s"] = code }
        }
      }
    }
    for (code, aliases) in [
      ("USD", ["$", "us$", "美元", "美金", "美刀", "刀", "dollar", "dollars"]),
      ("CNY", ["¥", "￥", "rmb", "元", "块", "人民币", "yuan", "renminbi"]),
      ("CNH", ["离岸人民币"]), ("EUR", ["€", "欧", "欧元", "euro", "euros"]),
      ("GBP", ["£", "英镑", "pound", "pounds"]), ("JPY", ["日元", "日币", "日圆", "yen", "jp¥"]),
      ("HKD", ["hk$", "港币", "港元"]), ("TWD", ["nt$", "台币", "新台币"]),
      ("MOP", ["澳门币", "澳门元"]), ("KRW", ["₩", "韩元", "韩币", "won"]),
      ("CAD", ["加元", "加币", "ca$"]), ("AUD", ["澳元", "澳币", "a$"]),
      ("SGD", ["新币", "新加坡元", "新元", "s$"]), ("INR", ["₹", "卢比"]),
      ("THB", ["฿", "泰铢"]), ("CHF", ["瑞郎"]), ("NZD", ["纽币", "新西兰元"]),
    ] {
      for alias in aliases { names[alias] = code }
    }
    return names
  }()

  static func code(_ raw: String) -> String? {
    let name = raw.trimmingCharacters(in: .whitespaces)
    if codes.contains(name.uppercased()) { return name.uppercased() }
    return names[name.lowercased()]
  }
}

struct CurrencyQuery: Equatable, Sendable {
  let amount: Decimal
  let from: String
  let to: String
  var isPair = false

  static func parse(_ query: String, home: String) -> Self? {
    guard query.utf8.count <= 160 else { return nil }
    let text = query.folding(options: .widthInsensitive, locale: nil).lowercased()
      .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    if let pair = text.wholeMatch(of: #/([a-z]{3}) */ *([a-z]{3})/#),
      let from = Currency.code(String(pair.1)), let to = Currency.code(String(pair.2)), from != to
    {
      return Self(amount: 1, from: from, to: to, isPair: true)
    }
    guard text.contains(where: \.isNumber) else { return nil }
    var source = text
    var target: String?
    if let separator = text.firstMatch(of: #/ to | in |等于多少|是多少|兑换成|换算成|转换成|换成|兑换|等于|转为|转|兑|→|=/#) {
      source = text[..<separator.range.lowerBound].trimmingCharacters(in: .whitespaces)
      guard let code = Currency.code(String(text[separator.range.upperBound...])) else {
        return nil
      }
      target = code
    }
    guard let number = source.firstMatch(of: #/[0-9.,]+/#),
      number.0.wholeMatch(of: #/(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+)(?:\.[0-9]+)?/#) != nil,
      number.0.count <= 30,
      let amount = Decimal(
        string: number.0.replacingOccurrences(of: ",", with: ""),
        locale: Locale(identifier: "en_US_POSIX"))
    else { return nil }
    let prefix = source[..<number.range.lowerBound]
    let suffix = source[number.range.upperBound...]
    guard prefix.isEmpty != suffix.isEmpty,
      let from = Currency.code(String(prefix.isEmpty ? suffix : prefix))
    else { return nil }
    let to = target ?? (from == home ? (home == "USD" ? "CNY" : "USD") : home)
    guard from != to else { return nil }
    return Self(amount: amount, from: from, to: to)
  }
}
