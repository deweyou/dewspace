import Foundation

public enum UnitConversion {
  private enum Kind {
    case length, mass, temperature, area, volume, time, storage, speed
    case bandwidth, angle, pressure, energy, power, frequency, voltage, current, force
  }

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
      aliases = [symbol] + names.components(separatedBy: "|")
    }

    func label(chinese: Bool) -> String {
      if chinese, kind == .time { return aliases.last ?? symbol }
      return symbol
    }
  }

  private static let catalog: [Unit] = [
    Unit(.length, "mm", "cm", 0.001, "millimeter|millimeters|毫米"),
    Unit(.length, "cm", "ft", 0.01, "centimeter|centimeters|厘米|公分"),
    Unit(.length, "m", "ft", 1, "meter|meters|metre|metres|米|公尺"),
    Unit(.length, "km", "mi", 1000, "kilometer|kilometers|kilometre|kilometres|千米|公里"),
    Unit(.length, "in", "cm", 0.0254, "inch|inches|英寸"),
    Unit(.length, "ft", "cm", 0.3048, "foot|feet|英尺"),
    Unit(.length, "yd", "m", 0.9144, "yard|yards|码"),
    Unit(.length, "mi", "km", 1609.344, "mile|miles|英里"),
    Unit(.length, "nm", "μm", 1e-9, "nanometer|nanometers|纳米"),
    Unit(.length, "μm", "mm", 1e-6, "um|µm|micron|microns|micrometer|micrometers|微米"),
    Unit(.length, "dm", "cm", 0.1, "decimeter|decimeters|分米"),
    Unit(.length, "nmi", "km", 1852, "nautical mile|nautical miles|海里"),
    Unit(.length, "市尺", "cm", 1.0 / 3, "尺"),
    Unit(.length, "市寸", "cm", 1.0 / 30, "寸"),
    Unit(.length, "里", "km", 500, "市里"),

    Unit(.mass, "mg", "g", 0.000001, "milligram|milligrams|毫克"),
    Unit(.mass, "g", "kg", 0.001, "gram|grams|克"),
    Unit(.mass, "kg", "lb", 1, "kilogram|kilograms|公斤|千克"),
    Unit(.mass, "斤", "kg", 0.5, "市斤"),
    Unit(.mass, "lb", "kg", 0.45359237, "lbs|pound|pounds|磅|英磅"),
    Unit(.mass, "oz", "g", 0.028349523125, "ounce|ounces|盎司"),
    Unit(.mass, "μg", "mg", 1e-9, "ug|µg|microgram|micrograms|微克"),
    Unit(.mass, "t", "kg", 1000, "tonne|tonnes|metric ton|metric tons|吨|公吨"),
    Unit(.mass, "两", "g", 0.05, "市两"),
    Unit(.mass, "ct", "g", 0.0002, "carat|carats|克拉"),
    Unit(.mass, "st", "kg", 6.35029318, "stone|stones|英石"),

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
    Unit(.area, "mm²", "cm²", 1e-6, "mm2|mm^2|square millimeters|平方毫米"),
    Unit(.area, "dm²", "cm²", 0.01, "dm2|dm^2|square decimeters|平方分米"),
    Unit(.area, "in²", "cm²", 0.00064516, "in2|in^2|sq in|square inch|square inches|平方英寸"),
    Unit(.area, "yd²", "m²", 0.83612736, "yd2|yd^2|sq yd|square yard|square yards|平方码"),
    Unit(.area, "mi²", "km²", 2589988.110336, "mi2|mi^2|sq mi|square mile|square miles|平方英里"),

    Unit(.volume, "mL", "L", 0.001, "milliliter|milliliters|毫升"),
    Unit(.volume, "L", "mL", 1, "liter|liters|litre|litres|升|公升"),
    Unit(.volume, "m³", "L", 1000, "m3|m^3|cubic meter|cubic meters|立方米"),
    Unit(.volume, "US gal", "L", 3.785411784, "gal|gallon|gallons|us gallon|us gallons|加仑|美制加仑"),
    Unit(.volume, "imp gal", "L", 4.54609, "imperial gallon|imperial gallons|英制加仑"),
    Unit(.volume, "μL", "mL", 1e-6, "ul|µl|microliter|microliters|微升"),
    Unit(.volume, "cm³", "mL", 0.001, "cm3|cm^3|cc|cubic centimeter|cubic centimeters|立方厘米"),
    Unit(.volume, "dm³", "L", 1, "dm3|dm^3|cubic decimeter|cubic decimeters|立方分米"),
    Unit(.volume, "ft³", "L", 28.316846592, "ft3|ft^3|cubic foot|cubic feet|立方英尺"),
      // Unqualified kitchen volumes follow the same US customary system as gallons.
    Unit(.volume, "tsp", "mL", 0.00492892159375, "teaspoon|teaspoons|茶匙|小勺"),
    Unit(.volume, "tbsp", "mL", 0.01478676478125, "tablespoon|tablespoons|汤匙|大勺"),
    Unit(.volume, "US cup", "mL", 0.2365882365, "cup|cups|us cups|杯|美制杯"),
    Unit(.volume, "US fl oz", "mL", 0.0295735295625, "fl oz|fluid ounce|fluid ounces|液盎司"),
    Unit(.volume, "US pt", "mL", 0.473176473, "pt|pint|pints|品脱"),
    Unit(.volume, "US qt", "L", 0.946352946, "qt|quart|quarts|夸脱"),

    Unit(.time, "ms", "s", 0.001, "millisecond|milliseconds|毫秒"),
    Unit(.time, "s", "min", 1, "sec|secs|second|seconds|秒钟|秒"),
    Unit(.time, "min", "s", 60, "mins|minute|minutes|分|分钟"),
    Unit(.time, "h", "min", 3600, "hr|hrs|hour|hours|小时"),
    Unit(.time, "day", "h", 86400, "days|日|天"),
    Unit(.time, "wk", "day", 604800, "week|weeks|星期|周"),
    Unit(.time, "μs", "ms", 1e-6, "us|µs|microsecond|microseconds|微秒"),
    Unit(.time, "ns", "μs", 1e-9, "nanosecond|nanoseconds|纳秒"),

    Unit(.storage, "B", "KB", 1, "byte|bytes|字节"),
    Unit(.storage, "KB", "B", 1e3, "kB|kilobyte|kilobytes|千字节"),
    Unit(.storage, "MB", "KB", 1e6, "megabyte|megabytes|兆字节"),
    Unit(.storage, "GB", "MB", 1e9, "gigabyte|gigabytes|吉字节"),
    Unit(.storage, "TB", "GB", 1e12, "terabyte|terabytes|太字节"),
    Unit(.storage, "KiB", "B", 1024, "kibibyte|kibibytes"),
    Unit(.storage, "MiB", "KiB", 1048576, "mebibyte|mebibytes"),
    Unit(.storage, "GiB", "MiB", 1073741824, "gibibyte|gibibytes"),
    Unit(.storage, "TiB", "GiB", 1099511627776, "tebibyte|tebibytes"),
    Unit(.storage, "PB", "TB", 1e15, "petabyte|petabytes|拍字节"),
    Unit(.storage, "PiB", "TiB", 1125899906842624, "pebibyte|pebibytes"),
    Unit(.storage, "bit", "B", 0.125, "b|bits|比特|位"),
    Unit(.storage, "kb", "KB", 125, "Kb|kilobit|kilobits|千比特"),
    Unit(.storage, "Mb", "MB", 125000, "megabit|megabits|兆比特"),
    Unit(.storage, "Gb", "MB", 125000000, "gigabit|gigabits|吉比特"),
    Unit(.storage, "Tb", "GB", 125000000000, "terabit|terabits|太比特"),

    Unit(.speed, "m/s", "km/h", 1, "mps|meters per second|米/秒|米每秒"),
    Unit(.speed, "km/h", "m/s", 1 / 3.6, "kph|kmh|kilometers per hour|公里/小时|千米/小时|公里每小时"),
    Unit(.speed, "mph", "km/h", 0.44704, "mi/h|miles per hour|英里/小时"),
    Unit(.speed, "kn", "km/h", 1.852 / 3.6, "kt|kts|knot|knots|节"),
    Unit(.speed, "ft/s", "m/s", 0.3048, "feet per second|英尺/秒"),
    Unit(.speed, "km/s", "km/h", 1000, "kilometers per second|千米/秒|公里/秒"),

    Unit(.bandwidth, "bps", "B/s", 0.125, "bit/s|bits per second|比特/秒"),
    Unit(.bandwidth, "kbps", "KB/s", 125, "kb/s|kbit/s|千比特/秒"),
    Unit(.bandwidth, "Mbps", "MB/s", 125000, "Mb/s|mbps|mbit/s|兆比特/秒"),
    Unit(.bandwidth, "Gbps", "MB/s", 125000000, "Gb/s|gbps|gbit/s|吉比特/秒"),
    Unit(.bandwidth, "B/s", "bps", 1, "Bps|bytes per second|字节/秒"),
    Unit(.bandwidth, "KB/s", "kbps", 1e3, "KBps|kB/s|千字节/秒"),
    Unit(.bandwidth, "MB/s", "Mbps", 1e6, "MBps|兆字节/秒"),
    Unit(.bandwidth, "GB/s", "Gbps", 1e9, "GBps|吉字节/秒"),
    Unit(.bandwidth, "KiB/s", "KB/s", 1024, "KiBps"),
    Unit(.bandwidth, "MiB/s", "MB/s", 1048576, "MiBps"),
    Unit(.bandwidth, "GiB/s", "GB/s", 1073741824, "GiBps"),

    Unit(.angle, "°", "rad", .pi / 180, "deg|degree|degrees|度"),
    Unit(.angle, "rad", "°", 1, "radian|radians|弧度"),
    Unit(.angle, "turn", "°", 2 * .pi, "turns|revolution|revolutions|圈"),

    Unit(.pressure, "Pa", "kPa", 1, "pascal|pascals|帕|帕斯卡"),
    Unit(.pressure, "hPa", "Pa", 100, "hectopascal|hectopascals|百帕"),
    Unit(.pressure, "kPa", "Pa", 1000, "kilopascal|kilopascals|千帕"),
    Unit(.pressure, "MPa", "bar", 1e6, "megapascal|megapascals|兆帕"),
    Unit(.pressure, "mPa", "Pa", 0.001, "millipascal|millipascals|毫帕"),
    Unit(.pressure, "bar", "kPa", 100000, "bars|巴"),
    Unit(.pressure, "atm", "kPa", 101325, "atmosphere|atmospheres|标准大气压|大气压"),
    Unit(.pressure, "psi", "kPa", 6894.757293168, "磅每平方英寸"),
    Unit(.pressure, "mmHg", "kPa", 133.322387415, "毫米汞柱"),

    Unit(.energy, "J", "kJ", 1, "joule|joules|焦耳|焦"),
    Unit(.energy, "kJ", "kcal", 1000, "kilojoule|kilojoules|千焦"),
    Unit(.energy, "cal", "J", 4.184, "calorie|calories|卡|卡路里"),
    Unit(.energy, "kcal", "kJ", 4184, "Cal|kilocalorie|kilocalories|千卡|大卡"),
    Unit(.energy, "Wh", "J", 3600, "watt hour|watt hours|瓦时"),
    Unit(.energy, "kWh", "kJ", 3600000, "kilowatt hour|kilowatt hours|千瓦时|度电"),

    Unit(.power, "mW", "W", 0.001, "milliwatt|milliwatts|毫瓦"),
    Unit(.power, "W", "kW", 1, "watt|watts|瓦|瓦特"),
    Unit(.power, "kW", "W", 1000, "kilowatt|kilowatts|千瓦"),
    Unit(.power, "MW", "kW", 1e6, "megawatt|megawatts|兆瓦"),
    Unit(.power, "hp", "W", 745.699871582, "horsepower|英制马力"),
    Unit(.power, "PS", "kW", 735.49875, "公制马力|马力"),

    Unit(.frequency, "mHz", "Hz", 0.001, "millihertz|毫赫兹"),
    Unit(.frequency, "Hz", "kHz", 1, "hertz|赫兹"),
    Unit(.frequency, "kHz", "Hz", 1000, "kilohertz|千赫兹"),
    Unit(.frequency, "MHz", "kHz", 1e6, "megahertz|兆赫兹"),
    Unit(.frequency, "GHz", "MHz", 1e9, "gigahertz|吉赫兹"),

    Unit(.voltage, "mV", "V", 0.001, "millivolt|millivolts|毫伏"),
    Unit(.voltage, "V", "mV", 1, "volt|volts|伏|伏特"),
    Unit(.voltage, "kV", "V", 1000, "kilovolt|kilovolts|千伏"),
    Unit(.voltage, "MV", "kV", 1e6, "megavolt|megavolts|兆伏"),
    Unit(.current, "μA", "mA", 1e-6, "uA|µA|microamp|microamps|微安"),
    Unit(.current, "mA", "A", 0.001, "milliamp|milliamps|毫安"),
    Unit(.current, "A", "mA", 1, "amp|amps|ampere|amperes|安|安培"),
    Unit(.current, "MA", "A", 1e6, "megaamp|megaamps|兆安"),
    Unit(.force, "N", "kgf", 1, "newton|newtons|牛顿|牛"),
    Unit(.force, "kN", "N", 1000, "kilonewton|kilonewtons|千牛"),
    Unit(.force, "kgf", "N", 9.80665, "kilogram-force|千克力|公斤力"),
    Unit(.force, "lbf", "N", 4.44822161526, "pound-force|磅力"),
  ]

  // Prefer exact symbols (Mb vs MB, mW vs MW). Fold case only for unambiguous names.
  private static let units: (exact: [String: Unit], folded: [String: Unit]) = {
    var index = [String: Unit]()
    var folded = [String: Unit]()
    var ambiguous = Set<String>()
    for unit in catalog {
      for alias in unit.aliases {
        index[alias] = unit
        let key = alias.lowercased()
        if let previous = folded[key], previous.symbol != unit.symbol { ambiguous.insert(key) }
        folded[key] = unit
      }
    }
    for key in ambiguous { folded.removeValue(forKey: key) }
    return (index, folded)
  }()

  private static func lookup(_ name: String) -> Unit? {
    units.exact[name] ?? units.folded[name.lowercased()]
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
    // Chinese unit names can start with numerals such as 千 in 千米.
    let number = text.prefix { ($0.isASCII && $0.isNumber) || "+-.−".contains($0) }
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
