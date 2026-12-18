import AppKit
import LauncherCore
import Testing

@testable import DewSpace

private let clock = TimeConversion(
  local: TimeZone(identifier: "Asia/Shanghai")!, now: Date(timeIntervalSince1970: 1_704_067_200))

@Test func unixSecondsMillisecondsAndLocalDates() {
  for (input, expected) in [
    ("1704067200", "2024-01-01 08:00:00"),
    ("1704067200123", "2024-01-01 08:00:00.123"),
    ("1704067200000 to UTC", "2024-01-01 00:00:00.000"),
    ("2024-01-01 08:00:00", "1704067200"), ("2024年1月1日 08:00 转毫秒时间戳", "1704067200000"),
    ("2024-01-01T00:00:00.123Z", "1704067200123"),
    ("2024-01-01T08:00:00+08:00", "1704067200"), ("1970/1/1 08:00", "0"),
    ("时间戳", "1704067200"), ("now", "2024-01-01 08:00:00"),
    ("0转日期", "1970-01-01 08:00:00"), ("timestamp -1", "1970-01-01 07:59:59"),
  ] {
    #expect(clock.result(for: input)?.value == expected, "\(input)")
  }
}

@Test func crossZoneDatesAndSeasonalOffsets() {
  for (input, expected) in [
    ("北京时间 2024-01-01 09:00 转纽约时间", "2023-12-31 20:00:00"),
    ("2024-07-01 09:00 Beijing to New York", "2024-06-30 21:00:00"),
    ("2024-01-01 00:00 UTC to Asia/Kolkata", "2024-01-01 05:30:00"),
    ("2024-01-01 10:30 UTC+8 to UTC-05:00", "2023-12-31 21:30:00"),
    ("北京时间10点转纽约时间", "2023-12-31 21:00:00"),
    ("纽约现在几点？", "2023-12-31 19:00:00"),
    ("2024-11-03 01:30 UTC-04:00 to UTC", "2024-11-03 05:30:00"),
    ("10:00 UTC to Tokyo", "2024-01-01 19:00:00"),
    ("纽约时间", "2023-12-31 19:00:00"), ("time in London", "2024-01-01 00:00:00"),
    ("1704067200转东京时间", "2024-01-01 09:00:00"),
  ] {
    #expect(clock.result(for: input)?.value == expected, "\(input)")
  }
  #expect(clock.result(for: "纽约时间")?.detail.contains("UTC-05:00") == true)
}

@Test func calendarArithmeticAndFormatting() {
  for (input, expected) in [
    ("2024-02-28 + 1天", "2024-02-29"), ("2024年3月1日减1天", "2024-02-29"),
    ("2024-01-01 - 1 day", "2023-12-31"), ("今天加30天", "2024-01-31"),
    ("3天后", "2024-01-04"), ("2 days ago", "2023-12-30"),
    ("2024-02-28到2024-03-01相差几天", "2 天"),
    ("2024-03-01 to 2024-02-28", "2 days"), ("今天到今天", "0 天"),
    ("20240209转YYYY/MM/DD", "2024/02/09"),
    ("距离2024-01-10还有多少天", "9 天"),
    ("2024-03-01 - 2024-02-28", "2 days"),
    ("2024/2/9转YYYY-MM-DD", "2024-02-09"), ("2024-02-09转中文日期", "2024年2月9日"),
    ("2024-02-09 to YYYYMMDD", "20240209"),
    ("2024-02-09 15:00 to ISO 8601", "2024-02-09T07:00:00Z"),
  ] {
    #expect(clock.result(for: input)?.value == expected, "\(input)")
  }
}

@Test func rejectInvalidDatesAndUnrelatedSearches() {
  for input in [
    "2024-02-01T", "1 to ms", "1", "123456789", "12345678901", "2023-02-29", "2024-02-30",
    "2024-01-01 24:00",
    "2024-01-01 11:60", "2024-01-01 to unknown", "2024-01-01 10:00 UTC+25 to UTC",
    "2024-03-10 02:30 New York to UTC", "2024-11-03 01:30 New York to UTC",
    "100 km to miles", "2+3", "2天", "Safari", "New York", "2024-01-01 + 99999999999天",
  ] {
    #expect(clock.result(for: input) == nil, "\(input)")
  }
}

@MainActor @Test func launcherCopiesOnlyTimestamp() {
  _ = NSApplication.shared
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  let launcher = Launcher(pasteboard: board)
  defer { launcher.orderOut(nil) }
  launcher.field.stringValue = "2024-01-01T00:00:00Z"
  launcher.controlTextDidChange(
    Notification(name: NSControl.textDidChangeNotification, object: launcher.field))
  _ = launcher.control(
    launcher.field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
  #expect(board.string(forType: .string) == "1704067200")
}

@Test func calendarDatesTakePrecedenceOverSubtraction() {
  #expect(TimeConversion.resemblesDate("2023-02-29"))
  #expect(TimeConversion.resemblesDate("2024/12/31"))
  #expect(!TimeConversion.resemblesDate("128 * 3 + 56"))
  #expect(!TimeConversion.resemblesDate("1024/8"))
}
