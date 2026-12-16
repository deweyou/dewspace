import Cocoa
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

@Test func settingsLogoIgnoresRapidReentryWithoutExtendingCooldown() {
  var logo = SettingsLogoPlayback()
  let start = ContinuousClock.now
  logo.play(at: start)
  logo.play(at: start + .milliseconds(150))
  logo.play(at: start + .milliseconds(999))
  #expect(logo.trigger == 1)
  logo.play(at: start + .seconds(1))
  logo.play(at: start + .milliseconds(1200))
  #expect(logo.trigger == 2)
}
