import SwiftUI

enum SelectedText {
  static let disabledKey = "ignoreSelectedText"

  static func singleLine(_ text: String) -> String {
    text.split(whereSeparator: \.isNewline)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
      .joined(separator: " ")
  }

  @MainActor static func read() -> String? {
    guard !UserDefaults.standard.bool(forKey: disabledKey), AXIsProcessTrusted(),
      let app = NSWorkspace.shared.frontmostApplication,
      app.processIdentifier != ProcessInfo.processInfo.processIdentifier
    else { return nil }
    return read(from: app.processIdentifier)
  }

  static func read(from pid: pid_t) -> String? {
    // Bound cross-process requests because they run before the launcher takes focus.
    let app = AXUIElementCreateApplication(pid)
    guard AXUIElementSetMessagingTimeout(app, 0.06) == .success,
      let focused = attribute(kAXFocusedUIElementAttribute, of: app),
      CFGetTypeID(focused) == AXUIElementGetTypeID()
    else { return nil }
    let element = focused as! AXUIElement
    guard AXUIElementSetMessagingTimeout(element, 0.06) == .success,
      attribute(kAXSubroleAttribute, of: element) as? String != kAXSecureTextFieldSubrole
    else { return nil }
    return attribute(kAXSelectedTextAttribute, of: element) as? String
  }

  private static func attribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
      return nil
    }
    return value
  }
}

struct SelectedTextSetting: View {
  @AppStorage(SelectedText.disabledKey) private var disabled = false
  @State private var authorized = AXIsProcessTrusted()

  var body: some View {
    Group {
      if authorized {
        Toggle(
          "Use selected text on shortcut",
          isOn: Binding(
            get: { !disabled }, set: { disabled = !$0 }))
      } else {
        LabeledContent("Use selected text on shortcut") {
          Button("Allow Accessibility…") {
            disabled = false
            let prompt = "AXTrustedCheckOptionPrompt"
            AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
          }
        }
      }
    }
    .padding(.horizontal, 8)
    .onAppear { authorized = AXIsProcessTrusted() }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification))
    {
      _ in authorized = AXIsProcessTrusted()
    }
  }
}
