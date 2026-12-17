import Carbon
import Cocoa

struct Shortcut: Codable, Equatable {
  let key: UInt32
  let modifiers: UInt32
  let label: String

  static let standard = AppBuild.isDev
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

@MainActor final class GlobalShortcut {
  private var registration: EventHotKeyRef?
  private var handler: EventHandlerRef?
  private var serial: UInt32 = 0
  private(set) var current: Shortcut?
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
    return register(saved ?? .standard)
  }

  func register(_ shortcut: Shortcut) -> Bool {
    guard handler != nil else { return false }
    if current == shortcut { return true }
    var next: EventHotKeyRef?
    let id = EventHotKeyID(signature: 0x4457_5350, id: serial &+ 1)
    guard
      RegisterEventHotKey(
        shortcut.key, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &next) == noErr
    else { return false }
    if let registration { UnregisterEventHotKey(registration) }
    registration = next
    serial = id.id
    current = shortcut
    UserDefaults.standard.set(try? JSONEncoder().encode(shortcut), forKey: "shortcut")
    return true
  }

  isolated deinit {
    if let registration { UnregisterEventHotKey(registration) }
    if let handler { RemoveEventHandler(handler) }
  }
}
