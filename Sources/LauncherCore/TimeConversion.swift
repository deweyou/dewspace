import Foundation

public struct TimeConversion: Sendable {
  public struct Output: Sendable {
    public let value: String
    public let detail: String
  }

  private let local: TimeZone
  private let now: Date

  public init(local: TimeZone = .current, now: Date = Date()) {
    self.local = local
    self.now = now
  }

  private static let zones: [String: String] = {
    var names: [String: String] = [:]
    for id in TimeZone.knownTimeZoneIdentifiers {
      names[id.lowercased()] = id
      if let city = id.split(separator: "/").last {
        names[city.lowercased().replacingOccurrences(of: "_", with: " ")] = id
      }
    }
    for (id, aliases) in [
      ("Asia/Shanghai", ["北京", "上海", "中国", "beijing", "china"]),
      ("Asia/Hong_Kong", ["香港"]), ("Asia/Taipei", ["台北"]),
      ("Asia/Tokyo", ["东京", "日本", "jst"]), ("Asia/Seoul", ["首尔", "韩国"]),
      ("Asia/Singapore", ["新加坡"]), ("Asia/Bangkok", ["曼谷"]),
      ("Asia/Kolkata", ["印度", "新德里", "delhi", "india"]),
      ("Asia/Dubai", ["迪拜"]), ("Europe/London", ["伦敦", "英国", "uk"]),
      ("Europe/Paris", ["巴黎"]), ("Europe/Berlin", ["柏林"]),
      ("Europe/Moscow", ["莫斯科"]), ("Australia/Sydney", ["悉尼"]),
      ("Pacific/Auckland", ["奥克兰"]), ("America/Toronto", ["多伦多"]),
      ("America/Vancouver", ["温哥华"]), ("America/Chicago", ["芝加哥"]),
      ("America/New_York", ["纽约", "美东", "nyc", "et", "new york"]),
      ("America/Los_Angeles", ["洛杉矶", "美西", "旧金山", "西雅图", "la", "pt", "san francisco", "seattle"]),
    ] {
      names[id.lowercased()] = id
      for name in aliases { names[name] = id }
    }
    return names
  }()

  private func zone(_ raw: String) -> TimeZone? {
    var name = raw.trimmingCharacters(in: .whitespaces)
    for suffix in ["时间", "时区", " time"] where name.hasSuffix(suffix) {
      name.removeLast(suffix.count)
      name = name.trimmingCharacters(in: .whitespaces)
    }
    if ["local", "本地", "当地"].contains(name) { return local }
    if ["utc", "gmt", "z"].contains(name) { return .gmt }
    if let offset = name.wholeMatch(of: #/(?:utc|gmt)?([+-])([0-9]{1,2})(?::?([0-9]{2}))?/#),
      let hours = Int(offset.2), let minutes = Int(offset.3 ?? "0"),
      minutes < 60, hours * 60 + minutes <= 14 * 60
    {
      return TimeZone(secondsFromGMT: (offset.1 == "-" ? -1 : 1) * (hours * 60 + minutes) * 60)
    }
    guard let id = Self.zones[name] else { return nil }
    return TimeZone(identifier: id)
  }

  private func calendar(_ zone: TimeZone) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    return calendar
  }

  private struct Moment {
    let date: Date
    let zone: TimeZone
    let milliseconds: Bool
  }

  // A complete date-shaped input must not fall through to subtraction or division.
  public static func resemblesDate(_ query: String) -> Bool {
    query.firstMatch(of: #/^\s*[0-9]{4}[-/][0-9]{1,2}[-/][0-9]{1,2}(?![0-9])/#) != nil
  }

  public func result(for query: String) -> Output? {
    guard query.utf8.count <= 256 else { return nil }
    var text = query.folding(options: .widthInsensitive, locale: nil).lowercased()
      .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    if text.hasSuffix("?") { text.removeLast() }
    guard !text.isEmpty else { return nil }
    if ["timestamp", "unix", "时间戳", "当前时间戳", "毫秒时间戳", "当前毫秒时间戳"].contains(text) {
      return timestamp(now, milliseconds: text.contains("毫秒"))
    }
    if let match = text.wholeMatch(of: #/(.+?)(?:现在)?几点/#),
      let target = zone(String(match.1))
    {
      return display(now, in: target)
    }
    if text.hasPrefix("time in ") || text.hasSuffix("时间") || text.hasSuffix(" time") {
      let name = text.hasPrefix("time in ") ? String(text.dropFirst(8)) : text
      if let target = zone(name) { return display(now, in: target) }
    }
    if let relative = relativeDay(text) { return dayOutput(relative) }
    guard
      text.contains(where: \.isNumber) || text.hasPrefix("now") || text.hasPrefix("当前时间")
        || text.hasPrefix("今天") || text.hasPrefix("today") || text.hasPrefix("明天")
        || text.hasPrefix("昨天") || text.hasPrefix("tomorrow") || text.hasPrefix("yesterday")
    else { return nil }

    if let match = text.wholeMatch(of: #/距离(.+?)还有(?:多少|几)天/#) {
      text = "今天到" + match.1
    }
    if let calculation = dateArithmetic(text) { return calculation }
    var source = text
    var target = ""
    if let separator = text.firstMatch(of: #/ to | in |转换成|换算成|转为|转|到|→/#) {
      source = text[..<separator.range.lowerBound].trimmingCharacters(in: .whitespaces)
      target = text[separator.range.upperBound...].trimmingCharacters(in: .whitespaces)
      guard !target.isEmpty else { return nil }
    }
    if source == "now" || source == "当前时间" {
      return convert(
        Moment(date: now, zone: local, milliseconds: false), to: target, defaultDate: true)
    }
    if !target.isEmpty, let compact = source.wholeMatch(of: #/([0-9]{4})([0-9]{2})([0-9]{2})/#) {
      source = "\(compact.1)-\(compact.2)-\(compact.3)"
    }
    if let match = source.wholeMatch(of: #/(timestamp |unix |时间戳 ?)?(-?[0-9]{1,13})/#),
      let number = Int64(match.2)
    {
      let digits = match.2.first == "-" ? match.2.count - 1 : match.2.count
      let explicit = match.1 != nil || ["日期", "时间", "date", "datetime"].contains(target)
      guard digits == 10 || digits == 13 || explicit else { return nil }
      let ms = digits == 13
      guard ms || digits <= 10 else { return nil }
      let date = Date(timeIntervalSince1970: Double(number) / (ms ? 1000 : 1))
      return convert(
        Moment(date: date, zone: local, milliseconds: ms), to: target, defaultDate: true)
    }
    if let hour = source.wholeMatch(of: #/(.*?)([0-9]{1,2})点(?:([0-9]{1,2})分)?(.*)/#) {
      let minutes = Int(hour.3 ?? "0") ?? 0
      source = "\(hour.1)\(hour.2):" + String(format: "%02d", minutes) + hour.4
    }
    guard let moment = parseMoment(source) else { return nil }
    return convert(moment, to: target, defaultDate: false)
  }

  private func convert(_ moment: Moment, to target: String, defaultDate: Bool) -> Output? {
    let date = moment.date
    let zone = moment.zone
    switch target {
    case "":
      return defaultDate
        ? display(date, in: zone, milliseconds: moment.milliseconds)
        : timestamp(date, milliseconds: moment.milliseconds)
    case "unix", "timestamp", "seconds", "时间戳", "秒级时间戳", "秒":
      return timestamp(date, milliseconds: false)
    case "ms", "milliseconds", "毫秒", "毫秒时间戳", "毫秒级时间戳":
      return timestamp(date, milliseconds: true)
    case "日期", "时间", "date", "datetime":
      return display(date, in: zone, milliseconds: moment.milliseconds)
    case "iso", "iso8601", "iso 8601":
      let style = Date.ISO8601FormatStyle(includingFractionalSeconds: moment.milliseconds)
      return Output(value: date.formatted(style), detail: "ISO 8601 · UTC")
    case "yyyy-mm-dd", "yyyy/mm/dd", "mm/dd/yyyy", "dd/mm/yyyy", "yyyymmdd", "yyyy年mm月dd日", "中文日期":
      let format =
        target == "中文日期" ? "yyyy年M月d日" : target.replacingOccurrences(of: "mm", with: "MM")
      return dayOutput(date, in: zone, format: format)
    default:
      guard let destination = self.zone(target) else { return nil }
      return display(date, in: destination, milliseconds: moment.milliseconds)
    }
  }

  private func parseMoment(_ text: String) -> Moment? {
    if let day = relativeDay(text) { return Moment(date: day, zone: local, milliseconds: false) }
    var rest = text[...]
    var day: DateComponents?
    var prefix = ""
    if let match = text.firstMatch(of: #/[0-9]{4}[-/年][0-9]{1,2}[-/月][0-9]{1,2}日?/#) {
      guard let components = dayComponents(String(match.0)) else { return nil }
      day = components
      prefix = text[..<match.range.lowerBound].trimmingCharacters(in: .whitespaces)
      rest = text[match.range.upperBound...]
      if rest.first == "t" && rest.dropFirst().first?.isNumber == true { rest.removeFirst() }
    }

    var hour = 0
    var minute = 0
    var second = 0
    var ms = 0
    var hasFraction = false
    if let time = rest.firstMatch(
      of: #/([0-9]{1,2}):([0-9]{2})(?::([0-9]{2})(?:\.([0-9]{1,3}))?)?/#)
    {
      let before = rest[..<time.range.lowerBound].trimmingCharacters(in: .whitespaces)
      guard prefix.isEmpty || before.isEmpty else { return nil }
      if !before.isEmpty { prefix = before }
      hour = Int(time.1) ?? 0
      minute = Int(time.2) ?? 0
      second = Int(time.3 ?? "0") ?? 0
      if let fraction = time.4 {
        hasFraction = true
        ms = Int((String(fraction) + "00").prefix(3)) ?? 0
      }
      rest = rest[time.range.upperBound...]
    } else if day == nil {
      return nil
    }
    let suffix = rest.trimmingCharacters(in: .whitespaces)
    guard prefix.isEmpty || suffix.isEmpty else { return nil }
    let name = prefix.isEmpty ? suffix : prefix
    guard let source = name.isEmpty ? local : zone(name) else { return nil }
    let cal = calendar(source)
    var components = day ?? cal.dateComponents([.year, .month, .day], from: now)
    components.hour = hour
    components.minute = minute
    components.second = second
    guard let date = checkedDate(components, in: cal) else { return nil }
    return Moment(
      date: date.addingTimeInterval(Double(ms) / 1000), zone: source, milliseconds: hasFraction)
  }

  private func checkedDate(_ components: DateComponents, in calendar: Calendar) -> Date? {
    let fields: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
    guard let date = calendar.date(from: components),
      calendar.dateComponents(fields, from: date) == components
    else { return nil }
    // An offset change can give the same wall time two distinct instants.
    let zone = calendar.timeZone
    for delta in [-86400.0, 86400.0] {
      let shift =
        zone.secondsFromGMT(for: date) - zone.secondsFromGMT(for: date.addingTimeInterval(delta))
      if shift != 0,
        calendar.dateComponents(fields, from: date.addingTimeInterval(Double(shift))) == components
      {
        return nil
      }
    }
    return date
  }

  private func dayComponents(_ text: String) -> DateComponents? {
    let normalized = text.replacingOccurrences(of: #"年|月"#, with: "-", options: .regularExpression)
      .replacingOccurrences(of: "日", with: "")
    guard let match = normalized.wholeMatch(of: #/([0-9]{4})([-/])([0-9]{1,2})\2([0-9]{1,2})/#),
      let year = Int(match.1), year > 0, let month = Int(match.3), let day = Int(match.4)
    else { return nil }
    return DateComponents(year: year, month: month, day: day, hour: 0, minute: 0, second: 0)
  }

  private func relativeDay(_ text: String) -> Date? {
    let offset: Int
    switch text {
    case "今天", "today": offset = 0
    case "明天", "tomorrow": offset = 1
    case "昨天", "yesterday": offset = -1
    default: return nil
    }
    let cal = calendar(local)
    return cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now))
  }

  private func day(_ text: String) -> Date? {
    if let relative = relativeDay(text) { return relative }
    guard let parts = dayComponents(text) else { return nil }
    return checkedDate(parts, in: calendar(local))
  }

  private func dateArithmetic(_ text: String) -> Output? {
    let cal = calendar(local)
    if let match = text.wholeMatch(
      of: #/(今天|明天|昨天|today|tomorrow|yesterday|[0-9年月日/-]+) *(加|减|\+|-) *([0-9]{1,6}) *(?:天|days?)/#
    ),
      let start = day(String(match.1)), let count = Int(match.3),
      let result = cal.date(
        byAdding: .day, value: ["减", "-"].contains(match.2) ? -count : count, to: start)
    {
      return dayOutput(result)
    }
    if let match = text.wholeMatch(of: #/([0-9]{1,6}) *(天前|天后|days? ago|days? later)/#),
      let count = Int(match.1),
      let result = cal.date(
        byAdding: .day, value: match.2.hasSuffix("前") || match.2.hasSuffix("ago") ? -count : count,
        to: now)
    {
      return dayOutput(result)
    }
    if let match = text.wholeMatch(of: #/(.+?) *(到|至| to | - ) *(.+?)(?:相差几天|相差多少天|有多少天|多少天)?/#),
      let start = day(String(match.1)), let end = day(String(match.3)),
      let days = cal.dateComponents([.day], from: start, to: end).day
    {
      let chinese = text.range(of: #"\p{Han}"#, options: .regularExpression) != nil
      let unit = chinese ? "天" : abs(days) == 1 ? "day" : "days"
      return Output(
        value: "\(abs(days)) \(unit)",
        detail: "\(format(start, local, "yyyy-MM-dd")) → \(format(end, local, "yyyy-MM-dd"))")
    }
    return nil
  }

  private func timestamp(_ date: Date, milliseconds: Bool) -> Output {
    let value =
      milliseconds
      ? (date.timeIntervalSince1970 * 1000).rounded() : floor(date.timeIntervalSince1970)
    return Output(value: String(Int64(value)), detail: milliseconds ? "Unix · ms" : "Unix · s")
  }

  private func format(_ date: Date, _ zone: TimeZone, _ pattern: String) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = calendar(zone)
    formatter.timeZone = zone
    formatter.dateFormat = pattern
    return formatter.string(from: date)
  }

  private func dayOutput(
    _ date: Date, in zone: TimeZone? = nil, format pattern: String = "yyyy-MM-dd"
  ) -> Output {
    let zone = zone ?? local
    return Output(value: format(date, zone, pattern), detail: zone.identifier)
  }

  private func display(_ date: Date, in zone: TimeZone, milliseconds: Bool = false) -> Output {
    let pattern = milliseconds ? "yyyy-MM-dd HH:mm:ss.SSS" : "yyyy-MM-dd HH:mm:ss"
    let offset = format(date, zone, "xxx")
    let detail =
      zone.identifier.hasPrefix("GMT") ? "UTC" + offset : "\(zone.identifier) · UTC\(offset)"
    return Output(value: format(date, zone, pattern), detail: detail)
  }
}
