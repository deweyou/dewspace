import SwiftUI

enum SelectedText {
  static func singleLine(_ text: String) -> String {
    text.split(whereSeparator: \.isNewline)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
      .joined(separator: " ")
  }

  @MainActor static func read() -> String? {
    guard AXIsProcessTrusted(),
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

@MainActor @Observable
final class AccessibilityStatus {
  private(set) var authorized = false
  private let check: () -> Bool
  @ObservationIgnored private var polling: Task<Void, Never>?

  init(check: @escaping () -> Bool = { AXIsProcessTrusted() }) {
    self.check = check
  }

  func setVisible(_ visible: Bool) {
    guard visible else {
      polling?.cancel()
      polling = nil
      return
    }
    authorized = check()
    guard polling == nil else { return }
    polling = Task { [weak self] in
      while !Task.isCancelled {
        do { try await Task.sleep(for: .seconds(1)) } catch { return }
        guard let self, !Task.isCancelled else { return }
        authorized = check()
      }
    }
  }

  deinit { polling?.cancel() }
}

struct AccessibilityAccess: View {
  let status: AccessibilityStatus

  var body: some View {
    Group {
      if status.authorized {
        Label("Allowed", systemImage: "checkmark.circle.fill")
          .foregroundStyle(.secondary)
      } else {
        Button("Allow Accessibility…") {
          let prompt = "AXTrustedCheckOptionPrompt"
          AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        }
      }
    }
    .help("Accessibility lets DewSpace read selected text only when you use the launcher shortcut.")
  }
}
