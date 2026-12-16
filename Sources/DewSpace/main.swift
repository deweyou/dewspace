import Cocoa

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
  private let launcher = Launcher()
  private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

  func applicationDidFinishLaunching(_ notification: Notification) {
    status.button?.image = NSImage(
      systemSymbolName: "sparkle.magnifyingglass", accessibilityDescription: "DewSpace")
    let menu = NSMenu()
    menu.addItem(withTitle: "搜索应用", action: #selector(toggle), keyEquivalent: "").target = self
    menu.addItem(.separator())
    menu.addItem(
      withTitle: "退出 DewSpace", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    status.menu = menu
    launcher.toggle()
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
