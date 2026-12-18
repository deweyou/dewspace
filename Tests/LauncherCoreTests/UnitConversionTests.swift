import AppKit
import LauncherCore
import Testing

@testable import DewSpace

@Test func conversionsHaveUsefulDefaults() {
  for (query, expected) in [
    ("175cm", "5.74147 ft"), ("100斤", "50 kg"), ("30摄氏度", "86 °F"),
    ("100平方米", "1076.39104 ft²"), ("1加仑", "3.78541 L"),
    ("2.5小时", "150 分钟"), ("1GB", "1000 MB"), ("100km/h", "27.77778 m/s"),
    ("1 GiB", "1024 MiB"), ("1 lb", "0.45359 kg"), ("-40°F", "-40 °C"),
  ] {
    #expect(UnitConversion.result(for: query) == expected)
  }
}

@Test func explicitTargetsInBothLanguages() {
  for (query, expected) in [
    ("100公里等于多少英里", "62.13712 mi"), ("100 km to miles", "62.13712 mi"),
    ("How many miles in 100 kilometers?", "62.13712 mi"), ("100公里是多少英里？", "62.13712 mi"),
    ("100 公里 等于 多少 英里", "62.13712 mi"), ("100公里有多少英里", "62.13712 mi"),
    ("Convert 100 km to mi", "62.13712 mi"), ("1 B to TB", "1e-12 TB"),
    ("-459.67 °F to K", "0 K"), ("0.01 cm to in", "0.003937 in"),
    ("175cm to ft", "5.74147 ft"), ("６ 英尺换算成厘米", "182.88 cm"),
    ("12 in to ft", "1 ft"), ("1 foot in inches", "12 in"), ("1 m = cm", "100 cm"),
    ("32 fahrenheit to celsius", "0 °C"), ("0°C to K", "273.15 K"),
    ("1 square foot to cm²", "929.0304 cm²"), ("1公斤转斤", "2 斤"),
    ("1 L to ml", "1000 mL"), ("1 imperial gallon to L", "4.54609 L"),
    ("1 day to hours", "24 h"), ("1毫秒等于多少秒", "0.001 秒"),
    ("1 byte to GB", "0.000000001 GB"), ("1 MiB to KB", "1048.576 KB"),
    ("36公里/小时转米/秒", "10 m/s"), ("60 mph to km/h", "96.56064 km/h"),
  ] {
    #expect(UnitConversion.result(for: query) == expected)
  }
}

@Test func invalidConversionsLeaveSearchAlone() {
  for query in [
    "1Password", "3D", "4K", "42", "1+2", "10 km to", "10 km to kg", "2 kg to kg",
    "100 USD", "100 km to unknown", "10MB/s", "10 Mbps", "1 Gb", "1.2.3m", "1 2 kg",
    "1 kilometer walk", "1 g of sugar", "2小时30分钟", "-274°C", "1/2 km", "/tr 1 km",
  ] {
    #expect(UnitConversion.result(for: query) == nil)
  }
}

@MainActor @Test func returnCopiesConvertedQuantityAndUnit() {
  _ = NSApplication.shared
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  let launcher = Launcher(pasteboard: board)
  defer { launcher.orderOut(nil) }
  launcher.field.stringValue = "100公里等于多少英里"
  launcher.controlTextDidChange(
    Notification(name: NSControl.textDidChangeNotification, object: launcher.field))
  _ = launcher.control(
    launcher.field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:)))
  #expect(board.string(forType: .string) == "62.13712 mi")
}
