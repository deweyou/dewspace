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

@Test func extendedUnitConversions() {
  for (query, expected) in [
    ("1千米转米", "1000 m"), ("1千克转克", "1000 g"), ("1两", "50 g"),
    ("1 kN", "1000 N"), ("1 kn", "1.852 km/h"), ("1 kB", "1000 B"),
    ("1海里", "1.852 km"), ("1000 nm to μm", "1 μm"), ("1市尺转厘米", "33.33333 cm"),
    ("1吨", "1000 kg"), ("1斤等于多少两", "10 两"), ("1克拉", "0.2 g"),
    ("1平方英寸", "6.4516 cm²"), ("1 square mile to km²", "2.58999 km²"),
    ("1杯转毫升", "236.58824 mL"), ("1 tbsp to tsp", "3 tsp"), ("1 fl oz", "29.57353 mL"),
    ("1立方厘米", "1 mL"), ("1000微秒", "1 毫秒"), ("1 ns to us", "0.001 μs"),
    ("1 PB", "1000 TB"), ("1 PiB", "1024 TiB"), ("1 Gb", "125 MB"), ("8 bit", "1 B"),
    ("1节", "1.852 km/h"), ("1 ft/s", "0.3048 m/s"),
    ("100 Mbps", "12.5 MB/s"), ("10MB/s", "80 Mbps"), ("1Gbps to MB/s", "125 MB/s"),
    ("1 MiB/s to Mbps", "8.38861 Mbps"), ("1 MBps to kbps", "8000 kbps"),
    ("180度转弧度", "3.14159 rad"), ("1 radian to degrees", "57.29578 °"),
    ("1标准大气压", "101.325 kPa"), ("1 bar to psi", "14.50377 psi"),
    ("1 kWh to J", "3600000 J"), ("100大卡", "418.4 kJ"), ("1 Cal to cal", "1000 cal"),
    ("1 mW", "0.001 W"), ("1 MW", "1000 kW"), ("1千瓦", "1000 W"),
    ("1 GHz", "1000 MHz"), ("1 MHz", "1000 kHz"), ("1 mHz", "0.001 Hz"),
    ("1 V to mV", "1000 mV"), ("2安培", "2000 mA"), ("1 kgf", "9.80665 N"),
  ] {
    #expect(UnitConversion.result(for: query) == expected)
  }
}

@Test func invalidConversionsLeaveSearchAlone() {
  for query in [
    "1Password", "3D", "4K", "42", "1+2", "10 km to", "10 km to kg", "2 kg to kg",
    "100 USD", "100 km to unknown", "1 mw", "1 mpa", "10MB/s to MB", "10 Mbps to m/s", "1 Gb to GHz", "1.2.3m", "1 2 kg",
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
