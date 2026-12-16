import AppKit
import LauncherCore
import ServiceManagement
import SwiftUI

struct SettingsLogoPlayback {
  private var lastStart: ContinuousClock.Instant?
  private(set) var trigger = 0

  mutating func play(at now: ContinuousClock.Instant = .now) {
    if let lastStart, now - lastStart < .seconds(1) { return }
    lastStart = now
    trigger += 1
  }
}

@MainActor @Observable
private final class SettingsState {
  let shortcut: GlobalShortcut
  let preferences: SearchPreferences
  let status: NSStatusItem
  var logo = SettingsLogoPlayback()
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
    return 438 + (selected == nil ? 0 : 116) + (hasHint ? 44 : 0)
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

private struct SettingLabel: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 12) {
      configuration.icon.frame(width: 18).foregroundStyle(.secondary)
      configuration.title
    }
    .frame(minHeight: 32)
  }
}

private struct SettingsForm: View {
  let state: SettingsState
  @Bindable var display: DisplayPreferences
  let resize: () -> Void

  var body: some View {
    VStack(spacing: 0) {
      DewSpaceMark(size: 60, active: true, presentation: state.logo.trigger)
        .frame(width: 60, height: 128)
        .overlay {
          // Keep the hover target fixed while the drop moves.
          Color.clear.frame(width: 60, height: 60)
            .contentShape(Rectangle())
            .onHover { inside in
              if inside { state.logo.play() }
            }
        }
        // Keep the full drop trajectory while sharing the form's top inset.
        .padding(.bottom, -16)
      controls
    }
    .ignoresSafeArea(.container, edges: .top)
    .background {
      Color(nsColor: .windowBackgroundColor).ignoresSafeArea()
      LinearGradient(
        colors: [.primary.opacity(0.035), .clear],
        startPoint: .top, endPoint: .center
      )
      .ignoresSafeArea()
    }
    .environment(\.locale, Locale(identifier: state.language.rawValue))
    .onChange(of: state.contentHeight) { resize() }
  }

  private var controls: some View {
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
            Text(
              state.recording
                ? state.language.text("Press keys…")
                : state.current?.label ?? state.language.text("Record shortcut"))
              .frame(minWidth: 92)
          }
          .help("Click to record a shortcut")
        } label: {
          Label("Launcher shortcut", systemImage: "keyboard")
        }
        .padding(.horizontal, 8)
        Toggle(isOn: Binding(get: { state.loginEnabled }, set: state.toggleLogin)) {
          Label("Launch at login", systemImage: "power")
        }
        .padding(.horizontal, 8)
        Toggle(isOn: Binding(get: { state.menuVisible }, set: state.setMenuVisible)) {
          Label("Show menu bar icon", systemImage: "menubar.rectangle")
        }
        .disabled(state.current == nil)
        .padding(.horizontal, 8)
      } footer: {
        if state.recording {
          Text("Use ⌘, ⌥ or ⌃ with a letter, digit or Space. Esc cancels.")
        } else if let message = state.message {
          Text(message).foregroundStyle(.red)
        } else if state.current == nil {
          Text("Shortcut unavailable. Choose another.").foregroundStyle(.red)
        } else if !state.menuVisible {
          Text("Press ⌘, in the launcher to open Settings.")
        }
      }
      Section {
        Picker(selection: $display.language) {
          Text("System").tag(AppLanguage.system)
          Text(verbatim: "简体中文").tag(AppLanguage.chinese)
          Text(verbatim: "English").tag(AppLanguage.english)
        } label: {
          Label("Language", systemImage: "globe")
        }
        .padding(.horizontal, 8)
        Picker(selection: $display.theme) {
          Text("System").tag(AppTheme.system)
          Text("Light").tag(AppTheme.light)
          Text("Dark").tag(AppTheme.dark)
        } label: {
          Label("Appearance", systemImage: "circle.lefthalf.filled")
        }
        .padding(.horizontal, 8)
      }

      if state.selected != nil {
        Section {
          Picker(selection: Binding(get: { state.selected }, set: state.select)) {
            ForEach(state.apps) { app in
              Text(app.name).tag(Optional(app.id)).help(app.url.path)
            }
          } label: {
            Label("App", systemImage: "app")
          }
          .padding(.horizontal, 8)
          TextField(
            text: Binding(get: { state.aliases }, set: state.saveAliases),
            prompt: Text("Separate aliases with commas")
          ) {
            Label("Search aliases", systemImage: "tag")
          }
          .padding(.horizontal, 8)
        }
      }
    }
    .formStyle(.grouped)
    .scrollContentBackground(.hidden)
    .labelStyle(SettingLabel())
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
      contentRect: NSRect(x: 0, y: 0, width: 468, height: state.contentHeight),
      styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    titlebarSeparatorStyle = .none
    refreshLanguage()
    isReleasedWhenClosed = false
    let host = NSHostingView(
      rootView: SettingsForm(state: state, display: display) { [weak self] in self?.resizeForm() })
    host.sizingOptions = []
    contentView = host
    center()
    NotificationCenter.default.addObserver(
      self, selector: #selector(syncLogin),
      name: NSApplication.didBecomeActiveNotification, object: NSApp)
  }

  func refreshLanguage() {
    state.language = display.language.resolved()
    title = state.language.text("DewSpace Settings")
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

  func show(apps: [Application], selected: Application?) {
    refreshLanguage()
    state.selected = selected?.id
    updateApps(apps)
    state.select(state.selected)
    syncLogin()
    state.syncMenuIcon()
    finishRecording()
    resizeForm()
    NSApp.activate()
    makeKeyAndOrderFront(nil)
    // Mount the header before changing the keyframe trigger on first presentation.
    contentView?.layoutSubtreeIfNeeded()
    contentView?.displayIfNeeded()
    state.logo.play()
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
