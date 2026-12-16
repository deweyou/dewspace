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
