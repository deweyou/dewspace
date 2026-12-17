import Carbon
import Cocoa

struct Shortcut: Codable, Equatable {
  let key: UInt32
  let modifiers: UInt32
  let label: String

  static let standard =
    AppBuild.isDev
    ? Shortcut(key: UInt32(kVK_Space), modifiers: UInt32(controlKey | shiftKey), label: "⌃⇧Space")
    : Shortcut(key: UInt32(kVK_Space), modifiers: UInt32(cmdKey | shiftKey), label: "⇧⌘Space")

  var displayLabel: String {
    let modifiers = label.prefix { "⌃⌥⇧⌘".contains($0) }
    return (modifiers.map(String.init) + [String(label.dropFirst(modifiers.count))])
      .joined(separator: " ")
  }

  static func recorded(_ event: NSEvent) -> Shortcut? {
    let flags = event.modifierFlags
    guard !flags.intersection([.command, .option, .control]).isEmpty else { return nil }
    var mask: UInt32 = 0
    var label = ""
    for (flag, bit, glyph) in [
      (NSEvent.ModifierFlags.control, controlKey, "⌃"), (.option, optionKey, "⌥"),
      (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘"),
    ] where flags.contains(flag) {
      mask |= UInt32(bit)
      label += glyph
    }
    guard let character = event.characters(byApplyingModifiers: [])?.first,
      character.isASCII && (character.isLetter || character.isNumber || character == " ")
    else { return nil }
    label += character == " " ? "Space" : character.uppercased()
    return Shortcut(key: UInt32(event.keyCode), modifiers: mask, label: label)
  }
}

enum ShortcutIssue: Equatable {
  case occupied(String)
  case unavailable(String)
  case system(String)

  var isWarning: Bool {
    if case .system = self { return true }
    return false
  }

  func message(in language: AppLanguage) -> String {
    switch self {
    case .occupied(let label):
      String(format: language.text("%@ is already in use. Choose another shortcut."), label)
    case .unavailable(let label):
      String(format: language.text("%@ is unavailable. Choose another shortcut."), label)
    case .system(let label):
      String(
        format: language.text(
          "%@ may conflict with a macOS shortcut. You can keep it or choose another."), label)
    }
  }
}

extension Shortcut {
  func matchesEnabledSystemShortcut(in entries: [[String: Any]]) -> Bool {
    entries.contains { row in
      row[kHISymbolicHotKeyEnabled] as? Bool == true
        && row[kHISymbolicHotKeyCode] as? UInt32 == key
        && row[kHISymbolicHotKeyModifiers] as? UInt32 == modifiers
    }
  }

  @MainActor var systemWarning: ShortcutIssue? {
    var list: Unmanaged<CFArray>?
    guard CopySymbolicHotKeys(&list) == noErr,
      let entries = list?.takeRetainedValue() as? [[String: Any]],
      matchesEnabledSystemShortcut(in: entries)
    else { return nil }
    return .system(label)
  }

  @MainActor fileprivate var usedByOtherBuild: Bool {
    let builds = ["dev.deweyou.dewspace", "dev.deweyou.dewspace.dev"]
    guard let ownID = Bundle.main.bundleIdentifier, builds.contains(ownID),
      let otherID = builds.first(where: { $0 != ownID }),
      !NSRunningApplication.runningApplications(withBundleIdentifier: otherID).isEmpty,
      let data = UserDefaults.standard.persistentDomain(forName: otherID)?["shortcut"] as? Data,
      let saved = try? JSONDecoder().decode(Shortcut.self, from: data)
    else { return false }
    return saved.key == key && saved.modifiers == modifiers
  }
}

@MainActor final class GlobalShortcut {
  private var registration: EventHotKeyRef?
  private var handler: EventHandlerRef?
  private var serial: UInt32 = 0
  private(set) var current: Shortcut?
  private(set) var startupFailure: ShortcutIssue?
  private let onPress: () -> Void

  init(onPress: @escaping () -> Void) {
    self.onPress = onPress
    var type = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let status = InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, context in
        guard let context, let event else { return OSStatus(eventNotHandledErr) }
        var id = EventHotKeyID()
        guard
          GetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
            nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
          id.signature == 0x4457_5350
        else { return OSStatus(eventNotHandledErr) }
        MainActor.assumeIsolated {
          let shortcut = Unmanaged<GlobalShortcut>.fromOpaque(context).takeUnretainedValue()
          if shortcut.serial == id.id { shortcut.onPress() }
        }
        return noErr
      }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
    if status != noErr { NSLog("Could not install shortcut event handler: %d", status) }
  }

  func restore() -> Bool {
    let saved = UserDefaults.standard.data(forKey: "shortcut").flatMap {
      try? JSONDecoder().decode(Shortcut.self, from: $0)
    }
    let issue = register(saved ?? .standard)
    startupFailure = current == nil ? issue : nil
    return current != nil
  }

  // Non-exclusive registration succeeds even if another app owns an exclusive hotkey.
  // Probe briefly, then keep normal registration so we don't suppress other apps.
  private func checkAvailability(_ shortcut: Shortcut) -> ShortcutIssue? {
    if shortcut.usedByOtherBuild { return .occupied(shortcut.label) }
    var probe: EventHotKeyRef?
    let status = RegisterEventHotKey(
      shortcut.key, shortcut.modifiers, EventHotKeyID(signature: 0x4453_5052, id: 1),
      GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &probe)
    if let probe { UnregisterEventHotKey(probe) }
    return status == eventHotKeyExistsErr ? .occupied(shortcut.label) : nil
  }

  func register(_ shortcut: Shortcut) -> ShortcutIssue? {
    guard handler != nil else { return .unavailable(shortcut.label) }
    if current == shortcut { return shortcut.systemWarning }
    if let conflict = checkAvailability(shortcut) { return conflict }
    var next: EventHotKeyRef?
    let id = EventHotKeyID(signature: 0x4457_5350, id: serial &+ 1)
    let status = RegisterEventHotKey(
      shortcut.key, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &next)
    guard status == noErr else {
      return status == eventHotKeyExistsErr
        ? .occupied(shortcut.label) : .unavailable(shortcut.label)
    }
    startupFailure = nil
    if let registration { UnregisterEventHotKey(registration) }
    registration = next
    serial = id.id
    current = shortcut
    UserDefaults.standard.set(try? JSONEncoder().encode(shortcut), forKey: "shortcut")
    return shortcut.systemWarning
  }

  isolated deinit {
    if let registration { UnregisterEventHotKey(registration) }
    if let handler { RemoveEventHandler(handler) }
  }
}
