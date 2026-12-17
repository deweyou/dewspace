import AppKit
import LauncherCore
import ServiceManagement
import SwiftUI

@MainActor @Observable
private final class SettingsState {
  let shortcut: GlobalShortcut
  let preferences: SearchPreferences
  let status: NSStatusItem
  var presentation = 0
  var loginEnabled = false
  var menuVisible = true
  var recording = false
  var current: Shortcut?
  var language = AppLanguage.system.resolved()
  enum Failure {
    case login
    case shortcut(String)
  }
  var failure: Failure?
  var message: String? {
    switch failure {
    case .login: language.text("Couldn’t change the login setting.")
    case .shortcut(let label):
      String(format: language.text("%@ is unavailable. Choose another shortcut."), label)
    case nil: nil
    }
  }
  var apps: [Application] = []
  var selected: URL?
  var aliases = ""

  var contentHeight: CGFloat {
    let hasHint = recording || failure != nil || current == nil || !menuVisible
    return 586 + (selected == nil ? 0 : 104) + (hasHint ? 44 : 0)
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
    failure = nil
    do {
      if enabled {
        if service.status != .requiresApproval { try service.register() }
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
      } else {
        try service.unregister()
      }
    } catch {
      failure = .login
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
    failure = shortcut.register(candidate) ? nil : .shortcut(candidate.label)
    current = shortcut.current
    syncMenuIcon()
  }

  func select(_ url: URL?) {
    selected = url
    let separator = language == .chinese ? "，" : ", "
    aliases = apps.first { $0.id == url }.map {
      preferences.aliases(for: $0).joined(separator: separator)
    } ?? ""
  }

  func saveAliases(_ text: String) {
    guard let app = apps.first(where: { $0.id == selected }) else { return }
    aliases = text
    preferences.setAliases(text, for: app)
  }
}

private struct ShortcutKeys: View {
  let shortcut: Shortcut
  @Environment(\.colorScheme) private var scheme
  @State private var hovering = false

  var body: some View {
    HStack(spacing: 4) {
      ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
        Text(verbatim: key)
          .font(.system(size: key.count > 1 ? 12 : 14, weight: .medium))
          .padding(.horizontal, 6)
          .frame(minWidth: 27, minHeight: 27)
          .background {
            RoundedRectangle(cornerRadius: 6)
              .fill(scheme == .dark ? Color.white.opacity(0.12) : .white)
              .strokeBorder(hovering ? Color.accentColor : .primary.opacity(0.12), lineWidth: 0.75)
              .shadow(color: .black.opacity(0.14), radius: 0.6, y: 1)
          }
      }
    }
    .contentShape(Rectangle())
    .onHover { hovering = $0 }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: shortcut.label))
  }

  private var keys: [String] {
    let modifiers = shortcut.label.prefix { "⌃⌥⇧⌘".contains($0) }
    return modifiers.map(String.init) + [String(shortcut.label.dropFirst(modifiers.count))]
  }
}

struct SettingsRowIcon: View {
  let symbol: String

  var body: some View {
    Image(systemName: symbol)
      .font(.system(size: 15, weight: .medium))
      .foregroundStyle(.secondary)
      .frame(width: 24, height: 24)
      .accessibilityHidden(true)
  }
}

private struct SettingsForm: View {
  let state: SettingsState
  @State private var editingCommands = false
  @Bindable var display: DisplayPreferences
  let resize: () -> Void

  private func rowLabel(_ title: LocalizedStringKey, symbol: String) -> some View {
    HStack(spacing: 10) {
      SettingsRowIcon(symbol: symbol)
      Text(title)
    }
  }

  var body: some View {
    Form {
      Section {
        LabeledContent {
          if let current = state.current, current != .standard, !state.recording {
            Button {
              state.saveShortcut(.standard)
            } label: {
              Image(systemName: "arrow.counterclockwise")
            }
            .buttonStyle(.borderless)
            .help("Restore default shortcut")
            .accessibilityLabel("Restore default shortcut")
          }
          Button {
            state.failure = nil
            state.recording.toggle()
          } label: {
            if let current = state.current, !state.recording {
              ShortcutKeys(shortcut: current)
            } else {
              Text(state.recording ? "Press keys…" : "Record shortcut")
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, 8)
                .frame(height: 28)
            }
          }
          .buttonStyle(.plain)
          .help("Click to record a shortcut")
        } label: {
          HStack(spacing: 10) {
            DewSpaceMark(size: 24, active: true, presentation: state.presentation)
              .frame(width: 24, height: 44)
              .frame(height: 40)
            Text("Launcher shortcut").fontWeight(.semibold)
          }
        }
        .padding(.horizontal, 8)
      } footer: {
        if state.recording {
          Text("Use ⌘, ⌥ or ⌃ with a letter, digit or Space. Esc cancels.")
        } else if let message = state.message {
          Text(message).foregroundStyle(.red)
        } else if state.current == nil {
          Text("Shortcut unavailable. Choose another.").foregroundStyle(.red)
        } else if !state.menuVisible {
          Text("Type / in the launcher and choose Open Settings.")
        }
      }

      Section {
        Toggle(isOn: Binding(get: { state.loginEnabled }, set: { state.toggleLogin($0) })) {
          rowLabel("Launch at login", symbol: "power")
        }
        .padding(.horizontal, 8)
        Toggle(isOn: Binding(get: { state.menuVisible }, set: { state.setMenuVisible($0) })) {
          rowLabel("Show menu bar icon", symbol: "menubar.rectangle")
        }
        .disabled(state.current == nil)
        .padding(.horizontal, 8)
      }
      Section {
        Picker(selection: $display.language) {
          Text("System").tag(AppLanguage.system)
          Text(verbatim: "简体中文").tag(AppLanguage.chinese)
          Text(verbatim: "English").tag(AppLanguage.english)
        } label: {
          rowLabel("Language", symbol: "globe")
        }
        .padding(.horizontal, 8)
        Picker(selection: $display.theme) {
          Text("System").tag(AppTheme.system)
          Text("Light").tag(AppTheme.light)
          Text("Dark").tag(AppTheme.dark)
        } label: {
          rowLabel("Appearance", symbol: "circle.lefthalf.filled")
        }
        .padding(.horizontal, 8)
        LabeledContent {
          Button("Customize…") { editingCommands = true }
        } label: {
          rowLabel("Slash Commands", symbol: "terminal")
        }
        .padding(.horizontal, 8)
      }

      TranslationSettings(language: state.language)

      if state.selected != nil {
        Section {
          Picker(selection: Binding(get: { state.selected }, set: { state.select($0) })) {
            ForEach(state.apps) { app in
              Text(app.name).tag(Optional(app.id)).help(app.url.path)
            }
          } label: {
            rowLabel("App", symbol: "app")
          }
          .padding(.horizontal, 8)
          TextField(
            text: Binding(get: { state.aliases }, set: { state.saveAliases($0) }),
            prompt: Text("Separate aliases with commas")
          ) {
            rowLabel("Search aliases", symbol: "tag")
          }
          .padding(.horizontal, 8)
        }
      }
      Section {
        VersionFooter(language: state.language)
          .padding(.horizontal, 8)
      }
    }
    .sheet(isPresented: $editingCommands) {
      SlashCommandEditor(language: state.language, original: .load())
    }
    .formStyle(.grouped)
    .scrollContentBackground(.hidden)
    .background(Color(nsColor: .windowBackgroundColor).ignoresSafeArea())
    .environment(\.locale, Locale(identifier: state.language.rawValue))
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

  private let display: DisplayPreferences
  private let state: SettingsState
  var recording: Bool { state.recording }

  init(
    shortcut: GlobalShortcut, preferences: SearchPreferences, status: NSStatusItem,
    display: DisplayPreferences
  ) {
    self.display = display
    state = SettingsState(shortcut: shortcut, preferences: preferences, status: status)
    super.init(
      contentRect: NSRect(x: 0, y: 0, width: 432, height: state.contentHeight),
      styleMask: [.titled, .closable], backing: .buffered, defer: false)
    titlebarAppearsTransparent = true
    titlebarSeparatorStyle = .none
    refreshLanguage()
    isReleasedWhenClosed = false
    let host = NSHostingView(
      rootView: SettingsForm(state: state, display: display) { [weak self] in self?.resizeForm() })
    host.sizingOptions = []
    contentView = host
    collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .canJoinAllApplications]
    NotificationCenter.default.addObserver(
      self, selector: #selector(syncLogin),
      name: NSApplication.didBecomeActiveNotification, object: NSApp)
  }

  func refreshLanguage() {
    state.language = display.language.resolved()
    title = String(format: state.language.text("%@ Settings"), AppBuild.name)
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
    setContentSize(NSSize(width: frame.width, height: state.contentHeight))
    setFrameTopLeftPoint(NSPoint(x: frame.minX, y: top))
  }

  static func centeredOrigin(for size: NSSize, in area: NSRect) -> NSPoint {
    NSPoint(
      x: (area.midX - size.width / 2).rounded(),
      y: min(area.midY - size.height / 2, area.maxY - size.height).rounded())
  }

  func show(apps: [Application], selected: Application?, on target: NSScreen?) {
    if isVisible && !isOnActiveSpace { orderOut(nil) }
    let opening = !isVisible
    refreshLanguage()
    state.selected = selected?.id
    updateApps(apps)
    state.select(state.selected)
    syncLogin()
    state.syncMenuIcon()
    finishRecording()
    resizeForm()
    if let target {
      setFrameOrigin(Self.centeredOrigin(for: frame.size, in: target.visibleFrame))
    }
    NSApp.activate()
    makeKeyAndOrderFront(nil)
    guard opening else { return }
    // Mount the shortcut row before changing the keyframe trigger on first presentation.
    contentView?.layoutSubtreeIfNeeded()
    contentView?.displayIfNeeded()
    state.presentation += 1
  }

  func finishRecording() {
    state.recording = false
    state.failure = nil
  }

  override func resignKey() {
    state.recording = false
    super.resignKey()
  }

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    if !recording && Self.handleEditingShortcut(event, in: self) { return true }
    return super.performKeyEquivalent(with: event)
  }

  static func handleEditingShortcut(_ event: NSEvent, in window: NSWindow) -> Bool {
    if let editor = window.firstResponder as? NSTextView,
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
    return false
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
