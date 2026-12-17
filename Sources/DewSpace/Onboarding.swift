import Foundation

enum SetupPermission: String, CaseIterable {
  case accessibility
}

enum Onboarding: Equatable {
  case welcome
  case permissions(Set<SetupPermission>)

  private static let key = "presentedSetupPermissions"

  func includes(_ permission: SetupPermission) -> Bool {
    switch self {
    case .welcome: true
    case .permissions(let permissions): permissions.contains(permission)
    }
  }

  // Capture the previous installation before shortcut.restore() writes a default.
  static func pending(
    defaults: UserDefaults = .standard,
    authorized: Set<SetupPermission>
  ) -> Self? {
    if defaults.array(forKey: key) == nil {
      let previouslyInstalled =
        defaults.object(forKey: "shortcut") != nil
        || defaults.object(forKey: "launchChoices") != nil
        || defaults.object(forKey: "showMenuIcon") != nil
      // Accessibility existed before the welcome screen.
      defaults.set(previouslyInstalled ? [SetupPermission.accessibility.rawValue] : [], forKey: key)
    }
    let seen = Set(defaults.stringArray(forKey: key) ?? [])
    if seen.isEmpty { return .welcome }
    let missing = Set(SetupPermission.allCases).subtracting(authorized).filter {
      !seen.contains($0.rawValue)
    }
    return missing.isEmpty ? nil : .permissions(missing)
  }

  static func markPresented(defaults: UserDefaults = .standard) {
    let seen = Set(defaults.stringArray(forKey: key) ?? [])
    defaults.set(Array(seen.union(SetupPermission.allCases.map(\.rawValue))), forKey: key)
  }
}
