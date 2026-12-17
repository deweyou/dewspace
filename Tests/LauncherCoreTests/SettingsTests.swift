import Cocoa
import LauncherCore
import Testing

@testable import DewSpace

@MainActor @Test func menuIconRemainsReachableWithoutShortcut() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  #expect(Settings.shouldShowMenuIcon(hasShortcut: true, defaults: defaults))
  defaults.set(false, forKey: Settings.menuIconKey)
  #expect(!Settings.shouldShowMenuIcon(hasShortcut: true, defaults: defaults))
  #expect(Settings.shouldShowMenuIcon(hasShortcut: false, defaults: defaults))
  #expect(!defaults.bool(forKey: Settings.menuIconKey))
}

@MainActor @Test func onlyLoginLaunchSkipsPanel() {
  let event = NSAppleEventDescriptor(
    eventClass: kCoreEventClass, eventID: kAEOpenApplication,
    targetDescriptor: nil, returnID: -1, transactionID: 0)
  #expect(!Settings.isLoginLaunch(nil))
  #expect(!Settings.isLoginLaunch(event))
  event.setParam(
    NSAppleEventDescriptor(enumCode: keyAELaunchedAsLogInItem), forKeyword: keyAEPropData)
  #expect(Settings.isLoginLaunch(event))
}

@Test func languageFollowsSupportedPreferencesUnlessOverridden() {
  #expect(AppLanguage.system.resolved(preferred: ["fr", "zh-Hant", "en"]) == .chinese)
  #expect(AppLanguage.system.resolved(preferred: ["en-GB", "zh-CN"]) == .english)
  #expect(AppLanguage.system.resolved(preferred: ["ja"]) == .english)
  #expect(AppLanguage.chinese.resolved(preferred: ["en"]) == .chinese)
}

@MainActor @Test func displayPreferencesApplyImmediatelyAndPersist() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let display = DisplayPreferences(defaults: defaults)
  #expect(display.language == .system)
  #expect(display.theme.appearance == nil)
  var changes = 0
  display.onChange = { changes += 1 }
  display.language = .english
  display.theme = .dark
  #expect(changes == 2)
  let restored = DisplayPreferences(defaults: defaults)
  #expect(restored.language == .english)
  #expect(restored.theme.appearance?.name == .darkAqua)
  restored.theme = .light
  #expect(restored.theme.appearance?.name == .aqua)
  restored.theme = .system
  #expect(DisplayPreferences(defaults: defaults).theme == .system)
}

@MainActor @Test func settingsCenterUsesVisibleScreenCoordinates() {
  let area = NSRect(x: -713, y: 1329, width: 3360, height: 1890)
  for height in [CGFloat(614), 718] {
    let size = NSSize(width: 432, height: height)
    let frame = NSRect(origin: Settings.centeredOrigin(for: size, in: area), size: size)
    #expect(frame.midX == area.midX)
    #expect(frame.midY == area.midY)
  }
  let small = NSRect(x: 1800, y: -600, width: 1024, height: 580)
  let size = NSSize(width: 432, height: 718)
  let origin = Settings.centeredOrigin(for: size, in: small)
  #expect(origin.y + size.height == small.maxY)
}

@MainActor @Test func settingsPanesKeepToolbarInPlace() throws {
  _ = NSApplication.shared
  let status = NSStatusBar.system.statusItem(withLength: 0)
  defer { NSStatusBar.system.removeStatusItem(status) }
  let window = Settings(
    shortcut: GlobalShortcut {}, preferences: SearchPreferences(), status: status,
    display: DisplayPreferences())
  let tabs = try #require(window.contentViewController as? NSTabViewController)
  let language = AppLanguage.system.resolved()
  let expected = ["General", "Applications", "Commands", "Web Search", "Translation"]
    .map { language.text($0) }
  #expect(tabs.tabViewItems.map(\.label) == expected)
  #expect(tabs.tabStyle == .toolbar)
  window.center()
  let top = window.frame.maxY
  let width = window.frame.width
  let generalHeight = window.frame.height
  tabs.selectedTabViewItemIndex = 1
  let applicationsHeight = window.frame.height
  for index in [2, 3, 4, 0] {
    tabs.selectedTabViewItemIndex = index
    if index == 0 {
      #expect(window.frame.height == generalHeight)
    } else {
      #expect(window.frame.height < applicationsHeight)
    }
    #expect(window.frame.width == width)
    #expect(abs(window.frame.maxY - top) <= 1)
  }
}
