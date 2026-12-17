import Cocoa

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
  private let display = DisplayPreferences()
  private let launcher = Launcher(commandUsage: SlashCommandUsage(defaults: .standard))
  private lazy var shortcut: GlobalShortcut = GlobalShortcut { [weak self] in
    guard let self else { return }
    if settings.recording {
      settings.finishRecording()
    } else {
      settings.dismissOnboarding()
      launcher.toggle(selectedText: SelectedText.read)
    }
  }
  private lazy var settings: Settings = {
    let settings = Settings(
      shortcut: shortcut, preferences: launcher.preferences, status: status, display: display)
    settings.onGetStarted = { [weak self] in
      guard let self, !launcher.isVisible else { return }
      launcher.toggle()
    }
    return settings
  }()
  private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

  func applicationDidFinishLaunching(_ notification: Notification) {
    launcher.showSettings = { [weak self] in self?.showSettings() }
    status.button?.image =
      NSImage(named: "DewSpaceTemplate")
      ?? NSImage(systemSymbolName: "sparkle.magnifyingglass", accessibilityDescription: "DewSpace")
    status.button?.setAccessibilityLabel(AppBuild.name)
    status.button?.toolTip = AppBuild.name
    _ = UpdateCheck.shared
    display.onChange = { [weak self] in self?.refreshDisplay() }
    NotificationCenter.default.addObserver(
      self, selector: #selector(refreshDisplay),
      name: NSLocale.currentLocaleDidChangeNotification, object: nil)
    applyDisplayPreferences()
    let page = Onboarding.pending(authorized: AXIsProcessTrusted() ? [.accessibility] : [])
    let registered = shortcut.restore()
    status.isVisible = Settings.shouldShowMenuIcon(hasShortcut: registered)
    let event = NSAppleEventManager.shared().currentAppleEvent
    guard !Settings.isLoginLaunch(event) else { return }
    presentLauncherOrSetup(page)
  }

  private func presentLauncherOrSetup(_ page: Onboarding?) {
    if let page {
      settings.showOnboarding(page)
    } else if shortcut.current == nil {
      showSettings()
    } else if !launcher.isVisible {
      launcher.toggle()
    }
  }

  @objc private func refreshDisplay() {
    applyDisplayPreferences()
    if settings.isVisible { settings.refreshLanguage() }
  }

  private func applyDisplayPreferences() {
    NSApp.appearance = display.theme.appearance
    let language = display.language.resolved()
    launcher.setLanguage(language)
    let menu = NSMenu()
    menu.addItem(
      withTitle: language.text("Settings…"), action: #selector(showSettings), keyEquivalent: ""
    ).target = self
    menu.addItem(
      withTitle: language.text("Check for Updates…"), action: #selector(checkForUpdates),
      keyEquivalent: ""
    ).target = self
    menu.addItem(.separator())
    menu.addItem(
      withTitle: String(format: language.text("Quit %@"), AppBuild.name),
      action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q")
    status.menu = menu
  }

  func validateMenuItem(_ item: NSMenuItem) -> Bool {
    guard item.action == #selector(checkForUpdates) else { return true }
    let updates = UpdateCheck.shared
    item.title = display.language.resolved().text(
      updates.checking ? "Checking…" : "Check for Updates…")
    return updates.canCheck
  }

  @objc private func checkForUpdates() {
    launcher.orderOut(nil)
    UpdateCheck.shared.check(language: display.language.resolved())
  }

  @objc private func showSettings() {
    let screen = launcher.presentationScreen
    let selected = launcher.selectedApp
    launcher.orderOut(nil)
    settings.show(apps: launcher.apps, selected: selected, on: screen)
    launcher.onIndexLoaded = { [weak settings] apps in
      if settings?.isVisible == true { settings?.updateApps(apps) }
    }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    if !settings.onboardingVisible {
      presentLauncherOrSetup(
        Onboarding.pending(authorized: AXIsProcessTrusted() ? [.accessibility] : []))
    }
    return true
  }
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.run()
