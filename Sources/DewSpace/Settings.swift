import Cocoa
import LauncherCore

final class Settings: NSWindow, NSTextFieldDelegate {
  private let preferences: SearchPreferences
  private let picker = NSPopUpButton()
  private let aliases = NSTextField()
  private var apps: [Application] = []
  private var editingApp: Application?
  private let shortcut: GlobalShortcut
  private let record = NSButton()
  private let hint = NSTextField(labelWithString: "")
  private(set) var recording = false

  init(shortcut: GlobalShortcut, preferences: SearchPreferences) {
    self.preferences = preferences
    self.shortcut = shortcut
    super.init(
      contentRect: NSRect(x: 0, y: 0, width: 406, height: 246),
      styleMask: [.titled, .closable], backing: .buffered, defer: false)
    title = "DewSpace 设置"
    isReleasedWhenClosed = false
    center()
    let label = NSTextField(labelWithString: "唤起启动器")
    label.frame = NSRect(x: 24, y: 199, width: 130, height: 20)
    record.frame = NSRect(x: 132, y: 191, width: 160, height: 34)
    record.bezelStyle = .rounded
    record.target = self
    record.action = #selector(startRecording)
    record.toolTip = "点击录制快捷键"
    hint.frame = NSRect(x: 24, y: 155, width: 360, height: 24)
    hint.font = .systemFont(ofSize: 12)
    let reset = NSButton(title: "恢复默认", target: self, action: #selector(resetShortcut))
    reset.frame = NSRect(x: 294, y: 192, width: 92, height: 32)
    let separator = NSBox(frame: NSRect(x: 24, y: 142, width: 358, height: 1))
    separator.boxType = .separator
    let appLabel = NSTextField(labelWithString: "应用")
    appLabel.frame = NSRect(x: 24, y: 100, width: 90, height: 20)
    picker.frame = NSRect(x: 132, y: 93, width: 254, height: 32)
    picker.target = self
    picker.action = #selector(changeApp)
    let aliasLabel = NSTextField(labelWithString: "搜索别名")
    aliasLabel.frame = NSRect(x: 24, y: 60, width: 90, height: 20)
    aliases.frame = NSRect(x: 136, y: 55, width: 246, height: 28)
    aliases.placeholderString = "例如：浏览器，工作"
    aliases.usesSingleLineMode = true
    aliases.delegate = self
    aliases.setAccessibilityLabel("搜索别名")
    let note = NSTextField(labelWithString: "多个别名用逗号分隔，清空即可移除。自动保存。")
    note.frame = NSRect(x: 24, y: 16, width: 360, height: 20)
    note.font = hint.font
    note.textColor = .secondaryLabelColor
    for view in [
      label, record, hint, reset, separator, appLabel, picker, aliasLabel, aliases, note,
    ] { contentView?.addSubview(view) }
    finishRecording()
  }

  func updateApps(_ available: [Application], selected: Application? = nil) {
    let target = selected ?? editingApp
    apps = available.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    picker.removeAllItems()
    for app in apps {
      let entry = NSMenuItem(title: app.name, action: nil, keyEquivalent: "")
      entry.toolTip = app.url.path
      picker.menu?.addItem(entry)
    }
    picker.isEnabled = !apps.isEmpty
    aliases.isEnabled = !apps.isEmpty
    if apps.isEmpty { picker.addItem(withTitle: "正在加载应用…") }
    picker.selectItem(at: apps.firstIndex { $0.id == target?.id } ?? 0)
    changeApp()
  }

  @objc private func changeApp() {
    let index = picker.indexOfSelectedItem
    let app = apps.indices.contains(index) ? apps[index] : nil
    guard app?.id != editingApp?.id else { return }
    editingApp = app
    aliases.stringValue = app.map { preferences.aliases(for: $0).joined(separator: "，") } ?? ""
  }

  func controlTextDidChange(_ notification: Notification) {
    guard let editingApp, (aliases.currentEditor() as? NSTextView)?.hasMarkedText() != true else {
      return
    }
    preferences.setAliases(aliases.stringValue, for: editingApp)
  }

  func show(apps: [Application], selected: Application?) {
    updateApps(apps, selected: selected)
    NSApp.activate()
    makeKeyAndOrderFront(nil)
  }

  @objc private func startRecording() {
    if recording {
      finishRecording()
      return
    }
    recording = true
    record.title = "请按快捷键…"
    hint.textColor = .secondaryLabelColor
    hint.stringValue = "使用 ⌘、⌥ 或 ⌃ 搭配字母、数字或空格。按 Esc 取消。"
  }

  func finishRecording(error: String? = nil) {
    recording = false
    record.title = shortcut.current?.label ?? "录制快捷键"
    let problem = error ?? (shortcut.current == nil ? "无法注册快捷键，请换一个组合。" : nil)
    hint.textColor = problem == nil ? .secondaryLabelColor : .systemRed
    hint.stringValue = problem ?? "点击快捷键可重新录制。"
  }

  @objc private func resetShortcut() { save(.standard) }

  private func save(_ candidate: Shortcut) {
    finishRecording(error: shortcut.register(candidate) ? nil : "无法使用 \(candidate.label)，请换一个组合。")
  }

  override func resignKey() {
    finishRecording()
    super.resignKey()
  }

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    if !recording, let editor = aliases.currentEditor(),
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
    if !recording, event.type == .keyDown, event.modifierFlags.contains(.command),
      event.charactersIgnoringModifiers == "w"
    {
      performClose(nil)
      return
    }
    guard recording, event.type == .keyDown else {
      super.sendEvent(event)
      return
    }
    if event.keyCode == 53 {
      finishRecording()
    } else if let candidate = Shortcut.recorded(event) {
      save(candidate)
    } else {
      NSSound.beep()
    }
  }
}
