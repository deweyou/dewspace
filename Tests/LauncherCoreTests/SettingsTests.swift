import Cocoa
@testable import LauncherCore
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

@Test func sidebarGroupsAndSearchCoverSettings() {
  let panes = SettingsPane.allCases
  #expect(panes.filter { $0.group == .basics } == [.general, .permissions])
  #expect(
    panes.filter { $0.group == .features } == [.applications, .commands, .webSearch, .translation])
  #expect(panes.filter { $0.group == .information } == [.about])
  for query in ["appearance", "interface language", "light", "dark"] {
    #expect(SettingsPane.matching(query, language: .english) == [.general])
  }
  #expect(SettingsPane.matching("  ", language: .english) == panes)
  #expect(SettingsPane.matching(" browser ", language: .chinese) == [.webSearch])
  #expect(SettingsPane.matching("aliases", language: .english) == [.applications, .commands])
  #expect(SettingsPane.matching("accessibility", language: .english) == [.permissions])
  #expect(SettingsPane.matching("updates", language: .english) == [.about])
  #expect(SettingsPane.matching("not-a-setting", language: .english).isEmpty)
}

@MainActor @Test func settingsStartInGeneralAndCanResize() {
  _ = NSApplication.shared
  let status = NSStatusBar.system.statusItem(withLength: 0)
  defer { NSStatusBar.system.removeStatusItem(status) }
  let window = Settings(
    shortcut: GlobalShortcut {}, preferences: SearchPreferences(), status: status,
    display: DisplayPreferences())
  #expect(window.selectedPane == .general)
  #expect(window.styleMask.contains(.resizable))
  #expect(window.frame.width > window.contentMinSize.width)
  #expect(window.frame.height > window.contentMinSize.height)
  let size = window.frame.size
  let app = Application(url: URL(fileURLWithPath: "/Applications/Example.app"), name: "Example")
  defer { window.close() }
  window.show(apps: [app], selected: app, on: nil)
  #expect(window.selectedPane == .applications)
  #expect(window.frame.size == size)
}
