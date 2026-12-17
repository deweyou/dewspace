import AppKit
import LauncherCore
import ServiceManagement
import SwiftUI

@MainActor @Observable
private final class SettingsState {
  let access = AccessibilityStatus()
  let shortcut: GlobalShortcut
  let preferences: SearchPreferences
  let status: NSStatusItem
  var presentation = 0
  var loginEnabled = false
  var menuVisible = true
  var recording = false
  var current: Shortcut?
  var language = AppLanguage.system.resolved()
  var loginFailed = false
  var shortcutIssue: ShortcutIssue?

  func refreshShortcutIssue() {
    shortcutIssue = current?.systemWarning ?? shortcut.startupFailure
  }

  var apps: [Application] = []
  var query = ""
  var pane = SettingsPane.general {
    didSet {
      guard oldValue != pane else { return }
      recording = false
      loginFailed = false
      if pane == .general { refreshShortcutIssue() }
      onPaneChange?()
    }
  }
  var filter = ""
  var onPaneChange: (() -> Void)?

  var matches: [SettingsPane] { SettingsPane.matching(filter, language: language) }

  func filterPanes(_ text: String) {
    filter = text
    if !matches.contains(pane), let first = matches.first {
      pane = first
    } else {
      onPaneChange?()
    }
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
    loginFailed = false
    do {
      if enabled {
        if service.status != .requiresApproval { try service.register() }
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
      } else {
        try service.unregister()
      }
    } catch {
      loginFailed = true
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

  func record(_ event: NSEvent) {
    if event.keyCode == 53 {
      recording = false
      refreshShortcutIssue()
    } else if let candidate = Shortcut.recorded(event) {
      saveShortcut(candidate)
    } else {
      NSSound.beep()
    }
  }

  func saveShortcut(_ candidate: Shortcut) {
    recording = false
    shortcutIssue = shortcut.register(candidate)
    current = shortcut.current
    syncMenuIcon()
  }
}

private struct ShortcutHint: View {
  let state: SettingsState
  var welcome = false

  var body: some View {
    Group {
      if state.recording {
        Text("Use ⌘, ⌥ or ⌃ with a letter, digit or Space. Esc cancels.")
      } else if let issue = state.shortcutIssue {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
          Image(
            systemName: issue.isWarning
              ? "exclamationmark.triangle.fill" : "exclamationmark.circle.fill"
          )
          .foregroundStyle(issue.isWarning ? Color.orange : Color.red)
          .accessibilityHidden(true)
          Text(verbatim: issue.message(in: state.language))
            .foregroundStyle(issue.isWarning ? Color.primary : Color.red)
        }
      } else if state.current == nil {
        Text("Shortcut unavailable. Choose another.").foregroundStyle(.red)
      } else if welcome {
        Text("Click the keys to change your shortcut.")
      }
    }
    .font(.callout)
    .foregroundStyle(.secondary)
    .fixedSize(horizontal: false, vertical: true)
  }
}

private struct ShortcutControls: View {
  let state: SettingsState
  @State private var hovering = false

  private var canReset: Bool {
    if let current = state.current { return current != .standard }
    return false
  }

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
    HStack(spacing: 0) {
      Button {
        state.refreshShortcutIssue()
        state.recording.toggle()
      } label: {
        Group {
          if let current = state.current, !state.recording {
            Text(verbatim: current.displayLabel)
              .font(.system(size: 14, weight: .medium))
              .accessibilityLabel(Text(verbatim: current.label))
          } else {
            Text(state.recording ? "Press keys…" : "Record shortcut")
              .foregroundStyle(Color.accentColor)
          }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
      }
      .help(state.recording ? "Cancel" : "Click to record a shortcut")
      .onHover { hovering = $0 }
      if state.recording || canReset {
        Divider().frame(height: 16)
        Button {
          if state.recording {
            state.recording = false
          } else {
            state.saveShortcut(.standard)
          }
        } label: {
          Image(systemName: state.recording ? "xmark" : "arrow.counterclockwise")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(width: 30, height: 30)
            .contentShape(Rectangle())
        }
        .help(state.recording ? "Cancel" : "Restore default shortcut")
        .accessibilityLabel(state.recording ? "Cancel" : "Restore default shortcut")
      }
    }
    .buttonStyle(.plain)
    .frame(width: 156, height: 30)
    .background(Color(nsColor: .textBackgroundColor), in: shape)
    .overlay {
      shape.strokeBorder(
        state.recording ? Color.accentColor : Color.primary.opacity(hovering ? 0.32 : 0.16),
        lineWidth: state.recording ? 2 : 1
      )
      .allowsHitTesting(false)
    }
    .fixedSize()
  }
}

private struct SettingsForm: View {
  @Bindable var state: SettingsState
  @Bindable var display: DisplayPreferences
  let showWelcome: () -> Void

  var body: some View {
    HStack(spacing: 0) {
      sidebar
        .frame(width: 205)
        .background(.regularMaterial)
      Divider()
      VStack(alignment: .leading, spacing: 0) {
        if state.matches.isEmpty {
          ContentUnavailableView.search(text: state.filter)
        } else {
          Text(verbatim: state.language.text(state.pane.label))
            .font(.title2.weight(.semibold))
            .padding(.horizontal, 20)
            .frame(height: 52)
          detail.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background(Color(nsColor: .windowBackgroundColor))
    }
    .ignoresSafeArea()
    .environment(\.locale, Locale(identifier: state.language.rawValue))
  }

  private var sidebar: some View {
    let matches = state.matches
    let selection = Binding<SettingsPane?>(
      get: { matches.contains(state.pane) ? state.pane : nil },
      set: { if let pane = $0 { state.pane = pane } })
    return VStack(spacing: 6) {
      SettingsSearchField(
        prompt: "Search settings",
        query: Binding(get: { state.filter }, set: state.filterPanes)
      )
      .padding(.horizontal, 12)
      .padding(.top, 42)
      List(selection: selection) {
        ForEach(SettingsPane.Group.allCases, id: \.self) { group in
          let panes = matches.filter { $0.group == group }
          if !panes.isEmpty {
            Section {
              ForEach(panes, id: \.self) { pane in
                Label {
                  Text(verbatim: state.language.text(pane.label))
                } icon: {
                  Image(systemName: pane.symbol).frame(width: 20)
                }
                .frame(height: 27)
                .tag(pane)
              }
            } header: {
              if group == .features { Text("Features") }
            }
          }
        }
      }
      .listStyle(.sidebar)
      .scrollContentBackground(.hidden)
    }
  }

  private var detail: some View {
    Group {
      switch state.pane {
      case .general: general
      case .appearance: appearance
      case .permissions:
        Form {
          Section {
            LabeledContent("Use selected text on shortcut") {
              AccessibilityAccess(status: state.access)
            }
          } footer: {
            Text(
              "Accessibility lets DewSpace read selected text only when you use the launcher shortcut."
            )
          }
        }
      case .about:
        AboutSettings(language: state.language, showWelcome: showWelcome)
          .frame(maxWidth: .infinity)
      case .applications:
        SearchSettings(
          apps: state.apps, preferences: state.preferences, language: state.language,
          query: $state.query)
      case .commands:
        SlashCommandEditor(language: state.language)
      case .webSearch:
        Form { BrowserSettings() }
      case .translation:
        TranslationSettings(language: state.language)
      }
    }
    .formStyle(.grouped)
    .scrollContentBackground(.hidden)
    .toggleStyle(.switch)
    .scrollBounceBehavior(.basedOnSize)
  }

  private var general: some View {
    Form {
      Section {
        VStack(alignment: .leading, spacing: 4) {
          LabeledContent {
            ShortcutControls(state: state)
          } label: {
            HStack(spacing: 10) {
              DewSpaceMark(size: 24, active: true, presentation: state.presentation)
                .frame(width: 24, height: 44)
                .frame(height: 40)
              Text("Launcher shortcut").fontWeight(.semibold)
            }
          }
          ShortcutHint(state: state)
        }
        .padding(.horizontal, 8)
        Toggle(isOn: Binding(get: { state.loginEnabled }, set: { state.toggleLogin($0) })) {
          Text("Launch at login")
        }
        .padding(.horizontal, 8)
        Toggle(isOn: Binding(get: { state.menuVisible }, set: { state.setMenuVisible($0) })) {
          Text("Show menu bar icon")
        }
        .disabled(state.current == nil)
        .padding(.horizontal, 8)
      } footer: {
        if state.loginFailed {
          Text("Couldn’t change the login setting.").foregroundStyle(.red)
        } else if !state.menuVisible {
          Text("Type / in the launcher and choose Open Settings.")
        }
      }
    }
  }

  private var appearance: some View {
    Form {
      Section {
        Picker(selection: $display.language) {
          Text("System").tag(AppLanguage.system)
          Text(verbatim: "简体中文").tag(AppLanguage.chinese)
          Text(verbatim: "English").tag(AppLanguage.english)
        } label: {
          Text("Interface language")
        }
        .padding(.horizontal, 8)
        Picker(selection: $display.theme) {
          Text("System").tag(AppTheme.system)
          Text("Light").tag(AppTheme.light)
          Text("Dark").tag(AppTheme.dark)
        } label: {
          Text("Appearance")
        }
        .padding(.horizontal, 8)
      }
    }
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
  var selectedPane: SettingsPane { state.pane }
  var recording: Bool { state.recording }

  init(
    shortcut: GlobalShortcut, preferences: SearchPreferences, status: NSStatusItem,
    display: DisplayPreferences
  ) {
    self.display = display
    state = SettingsState(shortcut: shortcut, preferences: preferences, status: status)
    let initialSize = NSSize(width: 742, height: 478)
    super.init(
      contentRect: NSRect(origin: .zero, size: initialSize),
      styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered,
      defer: false)
    isReleasedWhenClosed = false
    contentMinSize = NSSize(width: 680, height: 418)
    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    let form = SettingsForm(state: state, display: display) { [weak self] in
      self?.showOnboarding(.welcome)
    }
    let host = NSHostingController(rootView: form)
    host.sizingOptions = []
    contentViewController = host
    setContentSize(initialSize)
    state.onPaneChange = { [weak self] in
      self?.refreshAccessVisibility()
      self?.refreshTitle()
    }
    refreshLanguage()
    collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .canJoinAllApplications]
    observeVisibility(of: self)
    NotificationCenter.default.addObserver(
      self, selector: #selector(syncLogin),
      name: NSApplication.didBecomeActiveNotification, object: NSApp)
  }

  @objc private func refreshAccessVisibility() {
    let permissionsVisible =
      state.pane == .permissions && !state.matches.isEmpty
      && isVisible && occlusionState.contains(.visible)
    let welcomeVisible = onboardingVisible && welcome?.occlusionState.contains(.visible) == true
    state.access.setVisible(permissionsVisible || welcomeVisible)
  }

  private func observeVisibility(of window: NSWindow) {
    NotificationCenter.default.addObserver(
      self, selector: #selector(refreshAccessVisibility),
      name: NSWindow.didChangeOcclusionStateNotification, object: window)
  }

  func refreshLanguage() {
    state.language = display.language.resolved()
    state.filterPanes(state.filter)
  }

  private func refreshTitle() {
    title =
      state.language.text(state.pane.label) + " · "
      + String(format: state.language.text("%@ Settings"), AppBuild.name)
  }

  @objc private func syncLogin() {
    refreshAccessVisibility()
    if (isVisible || onboardingVisible) && state.shortcutIssue?.isWarning != false {
      state.refreshShortcutIssue()
    }
    state.loginEnabled = SMAppService.mainApp.status == .enabled
  }

  func updateApps(_ available: [Application]) {
    state.apps = available.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }

  static func centeredOrigin(for size: NSSize, in area: NSRect) -> NSPoint {
    NSPoint(
      x: (area.midX - size.width / 2).rounded(),
      y: min(area.midY - size.height / 2, area.maxY - size.height).rounded())
  }

  func show(apps: [Application], selected: Application?, on target: NSScreen?) {
    dismissOnboarding()
    if isVisible && !isOnActiveSpace { orderOut(nil) }
    let opening = !isVisible
    state.filter = ""
    refreshLanguage()
    updateApps(apps)
    if let selected {
      state.query = state.preferences.displayName(for: selected)
      state.pane = .applications
    } else if opening {
      state.query = ""
    }
    syncLogin()
    state.syncMenuIcon()
    finishRecording()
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

  private var welcome: WelcomeWindow?
  var onboardingVisible: Bool { welcome?.isVisible == true }
  var onGetStarted: (() -> Void)?

  func showOnboarding(_ page: Onboarding) {
    if isVisible { orderOut(nil) }
    finishRecording()
    state.current = state.shortcut.current
    refreshLanguage()
    let welcome = welcome ?? WelcomeWindow(state: state)
    if self.welcome == nil {
      self.welcome = welcome
      observeVisibility(of: welcome)
    }
    welcome.present(page) { [weak self] in self?.onGetStarted?() }
    Onboarding.markPresented()
  }

  func dismissOnboarding() {
    if onboardingVisible { welcome?.close() }
  }

  func finishRecording() {
    state.recording = false
    state.loginFailed = false
    state.refreshShortcutIssue()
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
      state.record(event)
    } else if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "w" {
      performClose(nil)
    } else {
      super.sendEvent(event)
    }
  }
}

private final class WelcomeWindow: NSWindow {
  private let state: SettingsState

  init(state: SettingsState) {
    self.state = state
    super.init(
      contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView],
      backing: .buffered, defer: false)
    titlebarAppearsTransparent = true
    titleVisibility = .hidden
    isMovableByWindowBackground = true
    isReleasedWhenClosed = false
    collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
  }

  func present(_ page: Onboarding, start: @escaping () -> Void) {
    title = state.language.text("Setup Guide")
    let view = WelcomeView(page: page, state: state) { [weak self] in
      self?.close()
      start()
    }
    .environment(\.locale, Locale(identifier: state.language.rawValue))
    let host = NSHostingView(rootView: view)
    contentView = host
    setContentSize(host.fittingSize)
    center()
    NSApp.activate()
    makeKeyAndOrderFront(nil)
  }

  override func resignKey() {
    state.recording = false
    super.resignKey()
  }

  override func sendEvent(_ event: NSEvent) {
    if event.type == .keyDown && state.recording {
      state.record(event)
    } else if event.type == .keyDown && event.modifierFlags.contains(.command)
      && event.charactersIgnoringModifiers == "w"
    {
      performClose(nil)
    } else {
      super.sendEvent(event)
    }
  }
}

private struct WelcomeView: View {
  let page: Onboarding
  let state: SettingsState
  let start: () -> Void

  var body: some View {
    VStack(spacing: 22) {
      VStack(spacing: 8) {
        DewSpaceMark(size: 64, active: true)
          .frame(width: 64, height: 64)
        Text(page == .welcome ? "Welcome to DewSpace" : "New permissions")
          .font(.system(size: 25, weight: .semibold))
        if page == .welcome {
          Text("Launch apps, translate text and search the web from one place.")
            .foregroundStyle(.secondary)
        }
      }
      VStack(alignment: .leading, spacing: 15) {
        if page == .welcome {
          HStack {
            Label("Launcher shortcut", systemImage: "keyboard").fontWeight(.medium)
            Spacer()
            ShortcutControls(state: state)
          }
          ShortcutHint(state: state, welcome: true)
            .frame(minHeight: 18, alignment: .leading)
          Divider()
        }
        if page.includes(.accessibility) {
          HStack {
            Label("Selected text", systemImage: "text.cursor").fontWeight(.medium)
            Spacer()
            AccessibilityAccess(status: state.access)
          }
          Text(
            "With Accessibility access, the shortcut brings selected text into the search field. You can also allow access later in Settings."
          )
          .font(.callout).foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(18)
      .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 15))
      Button(action: start) {
        Text("Get Started").frame(minWidth: 150)
      }
      .keyboardShortcut(.defaultAction)
      .buttonStyle(.borderedProminent)
      .controlSize(.large)
      .disabled(state.recording)
    }
    .padding(.horizontal, 28).padding(.vertical, 30)
    .frame(width: 500)
    .fixedSize(horizontal: false, vertical: true)
  }
}
