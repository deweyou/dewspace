import Cocoa

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
  private let launcher = Launcher()
  private lazy var shortcut: GlobalShortcut = GlobalShortcut { [weak self] in
    guard let self else { return }
    if settings.recording { settings.finishRecording() } else { toggle() }
  }
  private lazy var settings: Settings = Settings(
    shortcut: shortcut, preferences: launcher.preferences, status: status)
  private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

  func applicationDidFinishLaunching(_ notification: Notification) {
    launcher.showSettings = { [weak self] in self?.showSettings() }
    status.button?.image = NSImage(named: "DewSpaceTemplate")
      ?? NSImage(systemSymbolName: "sparkle.magnifyingglass", accessibilityDescription: "DewSpace")
    status.button?.setAccessibilityLabel("DewSpace")
    let menu = NSMenu()
    menu.addItem(withTitle: "搜索应用", action: #selector(toggle), keyEquivalent: "").target = self
    menu.addItem(withTitle: "设置…", action: #selector(showSettings), keyEquivalent: ",").target =
      self
    menu.addItem(.separator())
    menu.addItem(
      withTitle: "退出 DewSpace", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    status.menu = menu
    guard shortcut.restore() else {
      showSettings()
      return
    }
    status.isVisible = Settings.shouldShowMenuIcon(hasShortcut: true)
    let event = NSAppleEventManager.shared().currentAppleEvent
    if !Settings.isLoginLaunch(event) {
      launcher.toggle()
    }
  }

  @objc private func showSettings() {
    let selected = launcher.selectedApp
    launcher.orderOut(nil)
    settings.show(apps: launcher.apps, selected: selected)
    launcher.onIndexLoaded = { [weak settings] apps in
      if settings?.isVisible == true { settings?.updateApps(apps) }
    }
  }

  @objc private func toggle() { launcher.toggle() }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    if !launcher.isVisible { launcher.toggle() }
    return true
  }
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.run()
