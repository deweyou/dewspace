import Foundation
import Testing

@testable import DewSpace

@Test func welcomeSurvivesBackgroundShortcutRegistrationUntilShown() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  #expect(Onboarding.pending(defaults: defaults, authorized: []) == .welcome)
  defaults.set(Data(), forKey: "shortcut")
  #expect(Onboarding.pending(defaults: defaults, authorized: []) == .welcome)
  Onboarding.markPresented(defaults: defaults)
  #expect(Onboarding.pending(defaults: defaults, authorized: []) == nil)
}

@Test func existingUsersKeepTheirShortcutAndSkipWelcome() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let shortcut = try JSONEncoder().encode(Shortcut.standard)
  defaults.set(shortcut, forKey: "shortcut")
  #expect(Onboarding.pending(defaults: defaults, authorized: []) == nil)
  #expect(defaults.data(forKey: "shortcut") == shortcut)
}

@Test func updateOnlyIntroducesUnseenPermissionsOnce() throws {
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  defaults.set(["previousPermission"], forKey: "presentedSetupPermissions")
  #expect(Onboarding.pending(defaults: defaults, authorized: [.accessibility]) == nil)
  #expect(Onboarding.pending(defaults: defaults, authorized: []) == .permissions([.accessibility]))
  Onboarding.markPresented(defaults: defaults)
  #expect(Onboarding.pending(defaults: defaults, authorized: []) == nil)
}
