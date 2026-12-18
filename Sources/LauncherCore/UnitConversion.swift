import Foundation

public enum UnitConversion {
  private enum Kind { case length, mass, temperature, area, volume, time, storage, speed }

  private struct Unit: Sendable {
    let kind: Kind
    let symbol: String
    let target: String
    let scale: Double
    let zero: Double
    let aliases: [String]

    // Within each kind, (value - zero) * scale gives the shared base quantity.
    init(
      _ kind: Kind, _ symbol: String, _ target: String, _ scale: Double, _ names: String,
      zero: Double = 0
    ) {
      self.kind = kind
      self.symbol = symbol
      self.target = target
      self.scale = scale
      self.zero = zero
      aliases = [symbol.lowercased()] + names.components(separatedBy: "|")
    }

    func label(chinese: Bool) -> String {
      if chinese, kind == .time { return aliases.last ?? symbol }
      return symbol
    }
  }

  private static let units: [String: Unit] = {
    let catalog: [Unit] = [
      Unit(.length, "mm", "cm", 0.001, "millimeter|millimeters|毫米"),
      Unit(.length, "cm", "ft", 0.01, "centimeter|centimeters|厘米|公分"),
      Unit(.length, "m", "ft", 1, "meter|meters|metre|metres|米|公尺"),
      Unit(.length, "km", "mi", 1000, "kilometer|kilometers|kilometre|kilometres|千米|公里"),
      Unit(.length, "in", "cm", 0.0254, "inch|inches|英寸"),
      Unit(.length, "ft", "cm", 0.3048, "foot|feet|英尺"),
      Unit(.length, "yd", "m", 0.9144, "yard|yards|码"),
      Unit(.length, "mi", "km", 1609.344, "mile|miles|英里"),

      Unit(.mass, "mg", "g", 0.000001, "milligram|milligrams|毫克"),
      Unit(.mass, "g", "kg", 0.001, "gram|grams|克"),
      Unit(.mass, "kg", "lb", 1, "kilogram|kilograms|公斤|千克"),
      Unit(.mass, "斤", "kg", 0.5, "市斤"),
      Unit(.mass, "lb", "kg", 0.45359237, "lbs|pound|pounds|磅|英磅"),
      Unit(.mass, "oz", "g", 0.028349523125, "ounce|ounces|盎司"),

      Unit(.temperature, "°C", "°F", 1, "c|celsius|摄氏度|℃"),
      Unit(.temperature, "°F", "°C", 5.0 / 9, "f|fahrenheit|华氏度|℉", zero: 32),
      Unit(.temperature, "K", "°C", 1, "kelvin|开尔文", zero: 273.15),

      Unit(.area, "cm²", "m²", 0.0001, "cm2|cm^2|square centimeters|平方厘米"),
      Unit(.area, "m²", "ft²", 1, "m2|m^2|sqm|sq m|square meter|square meters|平方米|平米|㎡"),
      Unit(.area, "km²", "m²", 1e6, "km2|km^2|square kilometer|square kilometers|平方公里|平方千米"),
      Unit(.area, "ft²", "m²", 0.09290304, "ft2|ft^2|sqft|sq ft|square foot|square feet|平方英尺"),
      Unit(.area, "ha", "m²", 10000, "hectare|hectares|公顷"),
      Unit(.area, "亩", "m²", 10000.0 / 15, "市亩"),
      Unit(.area, "ac", "m²", 4046.8564224, "acre|acres|英亩"),

      Unit(.volume, "mL", "L", 0.001, "milliliter|milliliters|毫升"),
      Unit(.volume, "L", "mL", 1, "liter|liters|litre|litres|升|公升"),
      Unit(.volume, "m³", "L", 1000, "m3|m^3|cubic meter|cubic meters|立方米"),
      Unit(.volume, "US gal", "L", 3.785411784, "gal|gallon|gallons|us gallon|us gallons|加仑|美制加仑"),
      Unit(.volume, "imp gal", "L", 4.54609, "imperial gallon|imperial gallons|英制加仑"),

      Unit(.time, "ms", "s", 0.001, "millisecond|milliseconds|毫秒"),
      Unit(.time, "s", "min", 1, "sec|secs|second|seconds|秒钟|秒"),
      Unit(.time, "min", "s", 60, "mins|minute|minutes|分|分钟"),
      Unit(.time, "h", "min", 3600, "hr|hrs|hour|hours|小时"),
      Unit(.time, "day", "h", 86400, "days|日|天"),
      Unit(.time, "wk", "day", 604800, "week|weeks|星期|周"),

      Unit(.storage, "B", "KB", 1, "byte|bytes|字节"),
      Unit(.storage, "KB", "B", 1e3, "kilobyte|kilobytes|千字节"),
      Unit(.storage, "MB", "KB", 1e6, "megabyte|megabytes|兆字节"),
      Unit(.storage, "GB", "MB", 1e9, "gigabyte|gigabytes|吉字节"),
      Unit(.storage, "TB", "GB", 1e12, "terabyte|terabytes|太字节"),
      Unit(.storage, "KiB", "B", 1024, "kibibyte|kibibytes"),
      Unit(.storage, "MiB", "KiB", 1048576, "mebibyte|mebibytes"),
      Unit(.storage, "GiB", "MiB", 1073741824, "gibibyte|gibibytes"),
      Unit(.storage, "TiB", "GiB", 1099511627776, "tebibyte|tebibytes"),

      Unit(.speed, "m/s", "km/h", 1, "mps|meters per second|米/秒|米每秒"),
      Unit(.speed, "km/h", "m/s", 1 / 3.6, "kph|kmh|kilometers per hour|公里/小时|千米/小时|公里每小时"),
      Unit(.speed, "mph", "km/h", 0.44704, "mi/h|miles per hour|英里/小时"),
    ]
    var index = [String: Unit]()
    for unit in catalog {
      for alias in unit.aliases { index[alias] = unit }
    }
    return index
  }()

  private static func lookup(_ name: String) -> Unit? {
    guard let unit = units[name.lowercased()] else { return nil }
    // A lowercase b in an abbreviated storage unit denotes bits.
    if unit.kind == .storage, name.count <= 3, name.hasSuffix("b") { return nil }
    return unit
  }

  public static func result(for query: String) -> String? {
    guard query.utf8.count <= 512 else { return nil }
    var text = query.folding(options: .widthInsensitive, locale: nil)
      .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    if text.last == "?" { text.removeLast() }
    if text.lowercased().hasPrefix("convert ") {
      text.removeFirst("convert ".count)
    } else if text.lowercased().hasPrefix("how many ") {
      text = text.replacingOccurrences(
        of: #"(?i)^how many (.+?) (?:are )?in (.+)$"#, with: "$2 to $1", options: .regularExpression)
    }
    guard let first = text.first, first.isNumber || "+-.−".contains(first) else { return nil }
    let number = text.prefix { $0.isNumber || "+-.−".contains($0) }
    guard let value = Double(number.replacingOccurrences(of: "−", with: "-")), value.isFinite
    else { return nil }
    let remainder = text.dropFirst(number.count).trimmingCharacters(in: .whitespaces)
    guard !remainder.isEmpty else { return nil }
    let parts = remainder.replacingOccurrences(
      of: #"(?i) (?:to|in|into) |(?:等于|是|有) ?多少|等于|换算成|转换成|换成|转为|转|多少|=|→"#,
      with: "=", options: .regularExpression
    ).components(separatedBy: "=").map { $0.trimmingCharacters(in: .whitespaces) }
    guard let source = lookup(parts[0]), parts.count <= 2 else { return nil }
    // Avoid treating display resolutions like 4K as temperatures.
    if parts.count == 1, parts[0].lowercased() == "k" { return nil }
    guard let target = lookup(parts.count == 2 ? parts[1] : source.target),
      target.kind == source.kind, target.symbol != source.symbol else { return nil }

    let base = (value - source.zero) * source.scale
    guard source.kind != .temperature || base >= -273.15 - 1e-10 else { return nil }
    var result = base / target.scale + target.zero
    guard result.isFinite else { return nil }
    if source.kind == .temperature, abs(result) < 1e-12 { result = 0 }
    let chinese = remainder.range(of: #"\p{Han}"#, options: .regularExpression) != nil
    return format(result) + " " + target.label(chinese: chinese)
  }

  private static func format(_ value: Double) -> String {
    if value == 0 { return "0" }
    if abs(value) >= 1e15 || abs(value) < 1e-11 { return String(format: "%.12g", value) }
    let formatter = NumberFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.numberStyle = .decimal
    formatter.usesGroupingSeparator = false
    formatter.maximumFractionDigits = max(5, 4 - Int(floor(log10(abs(value)))))
    return formatter.string(from: NSNumber(value: value)) ?? String(value)
  }
}
