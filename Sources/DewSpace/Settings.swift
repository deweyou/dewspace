import AppKit
import LauncherCore
import ServiceManagement
import SwiftUI

@MainActor @Observable
private final class SettingsState {
  let shortcut: GlobalShortcut
  let preferences: SearchPreferences
  let status: NSStatusItem
  var loginEnabled = false
  var menuVisible = true
  var recording = false
  var current: Shortcut?
  var message: String?
  var apps: [Application] = []
  var selected: URL?
  var aliases = ""

  var contentHeight: CGFloat {
    let hasHint = recording || message != nil || current == nil || !menuVisible
    return 156 + (selected == nil ? 0 : 85) + (hasHint ? 30 : 0)
  }

  init(shortcut: GlobalShortcut, preferences: SearchPreferences, status: NSStatusItem) {
    self.shortcut = shortcut
    self.preferences = preferences
    self.status = status
    current = shortcut.current
  }

  func toggleLogin(_ enabled: Bool) {
    let service = SMAppService.mainApp
    defer { loginEnabled = service.status == .enabled }
    message = nil
    do {
      if enabled {
        if service.status != .requiresApproval { try service.register() }
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
      } else {
        try service.unregister()
      }
    } catch {
      message = "无法更改登录启动设置。"
      NSLog("Login item update failed: %@", error.localizedDescription)
    }
  }

  func setMenuVisible(_ visible: Bool) {
    UserDefaults.standard.set(visible, forKey: Settings.menuIconKey)
    syncMenuIcon()
  }

  func syncMenuIcon() {
    menuVisible = Settings.shouldShowMenuIcon(hasShortcut: current != nil)
    status.isVisible = menuVisible
  }

  func saveShortcut(_ candidate: Shortcut) {
    recording = false
    message = shortcut.register(candidate) ? nil : "无法使用 \(candidate.label)，请换一个组合。"
    current = shortcut.current
    syncMenuIcon()
  }

  func select(_ url: URL?) {
    selected = url
    aliases =
      apps.first { $0.id == url }.map { preferences.aliases(for: $0).joined(separator: "，") } ?? ""
  }

  func saveAliases(_ text: String) {
    guard let app = apps.first(where: { $0.id == selected }) else { return }
    aliases = text
    preferences.setAliases(text, for: app)
  }
}

private struct SettingLabel: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 9) {
      configuration.icon.frame(width: 18).foregroundStyle(.secondary)
      configuration.title
    }
  }
}

private struct SettingsForm: View {
  let state: SettingsState
  let resize: () -> Void

  var body: some View {
    Form {
      Section {
        Toggle(isOn: Binding(get: { state.loginEnabled }, set: state.toggleLogin)) {
          Label("登录时启动", systemImage: "power")
        }
        Toggle(isOn: Binding(get: { state.menuVisible }, set: state.setMenuVisible)) {
          Label("显示菜单栏图标", systemImage: "menubar.rectangle")
        }
        .disabled(state.current == nil)
        LabeledContent {
          if let current = state.current, current != .standard, !state.recording {
            Button {
              state.saveShortcut(.standard)
            } label: {
              Image(systemName: "arrow.counterclockwise")
            }
            .buttonStyle(.borderless).help("恢复默认快捷键").accessibilityLabel("恢复默认快捷键")
          }
          Button {
            state.message = nil
            state.recording.toggle()
          } label: {
            Text(state.recording ? "请按快捷键…" : state.current?.label ?? "录制快捷键")
              .frame(minWidth: 92)
          }
          .help("点击录制快捷键")
        } label: {
          Label("唤起快捷键", systemImage: "keyboard")
        }
      } footer: {
        if state.recording {
          Text("使用 ⌘、⌥ 或 ⌃ 搭配字母、数字或空格。按 Esc 取消。")
        } else if let message = state.message {
          Text(message).foregroundStyle(.red)
        } else if state.current == nil {
          Text("无法注册快捷键，请换一个组合。").foregroundStyle(.red)
        } else if !state.menuVisible {
          Text("在启动器中按 ⌘, 打开设置。")
        }
      }
      if state.selected != nil {
        Section {
          Picker("应用", selection: Binding(get: { state.selected }, set: state.select)) {
            ForEach(state.apps) { app in
              Text(app.name).tag(Optional(app.id)).help(app.url.path)
            }
          }
          TextField(
            "搜索别名", text: Binding(get: { state.aliases }, set: state.saveAliases),
            prompt: Text("用逗号分隔多个别名"))
        }
      }
    }
    .formStyle(.grouped)
    .labelStyle(SettingLabel())
    .onChange(of: state.contentHeight) { resize() }
    .toggleStyle(.switch)
    .scrollBounceBehavior(.basedOnSize)
  }
}

final class Settings: NSWindow {
  static let menuIconKey = "showMenuIcon"

  static func shouldShowMenuIcon(hasShortcut: Bool, defaults: UserDefaults = .standard) -> Bool {
    !hasShortcut || (defaults.object(forKey: menuIconKey) as? Bool ?? true)
  }

  static func isLoginLaunch(_ event: NSAppleEventDescriptor?) -> Bool {
    event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
  }

  private let state: SettingsState
  var recording: Bool { state.recording }

  init(shortcut: GlobalShortcut, preferences: SearchPreferences, status: NSStatusItem) {
    state = SettingsState(shortcut: shortcut, preferences: preferences, status: status)
    super.init(
      contentRect: NSRect(x: 0, y: 0, width: 420, height: 156),
      styleMask: [.titled, .closable], backing: .buffered, defer: false)
    title = "DewSpace 设置"
    isReleasedWhenClosed = false
    let host = NSHostingView(
      rootView: SettingsForm(state: state) { [weak self] in self?.resizeForm() })
    host.sizingOptions = []
    contentView = host
    center()
    NotificationCenter.default.addObserver(
      self, selector: #selector(syncLogin),
      name: NSApplication.didBecomeActiveNotification, object: NSApp)
  }

  @objc private func syncLogin() {
    state.loginEnabled = SMAppService.mainApp.status == .enabled
  }

  func updateApps(_ available: [Application]) {
    guard let selected = state.selected else { return }
    state.apps = available.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    if !available.contains(where: { $0.id == selected }) { state.select(state.apps.first?.id) }
  }

  private func resizeForm() {
    guard contentView?.frame.height != state.contentHeight else { return }
    let top = frame.maxY
    setContentSize(NSSize(width: 420, height: state.contentHeight))
    setFrameTopLeftPoint(NSPoint(x: frame.minX, y: top))
  }

  func show(apps: [Application], selected: Application?) {
    state.selected = selected?.id
    updateApps(apps)
    state.select(state.selected)
    syncLogin()
    state.syncMenuIcon()
    finishRecording()
    resizeForm()
    NSApp.activate()
    makeKeyAndOrderFront(nil)
  }

  func finishRecording() {
    state.recording = false
    state.message = nil
  }

  override func resignKey() {
    state.recording = false
    super.resignKey()
  }

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    if !recording, let editor = firstResponder as? NSTextView,
      event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
    {
      switch event.charactersIgnoringModifiers {
      case "a":
        editor.selectAll(nil)
        return true
      case "c":
        editor.copy(nil)
        return true
      case "v":
        editor.paste(nil)
        return true
      case "x":
        editor.cut(nil)
        return true
      default: break
      }
    }
    return super.performKeyEquivalent(with: event)
  }

  override func sendEvent(_ event: NSEvent) {
    guard event.type == .keyDown else {
      super.sendEvent(event)
      return
    }
    if recording {
      if event.keyCode == 53 {
        finishRecording()
      } else if let candidate = Shortcut.recorded(event) {
        state.saveShortcut(candidate)
      } else {
        NSSound.beep()
      }
    } else if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "w" {
      performClose(nil)
    } else {
      super.sendEvent(event)
    }
  }
}
