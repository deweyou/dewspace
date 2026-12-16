import Cocoa

final class Settings: NSWindow {
  private let shortcut: GlobalShortcut
  private let record = NSButton()
  private let hint = NSTextField(labelWithString: "")
  private(set) var recording = false

  init(shortcut: GlobalShortcut) {
    self.shortcut = shortcut
    super.init(
      contentRect: NSRect(x: 0, y: 0, width: 406, height: 146),
      styleMask: [.titled, .closable], backing: .buffered, defer: false)
    title = "DewSpace 设置"
    isReleasedWhenClosed = false
    center()
    let label = NSTextField(labelWithString: "唤起启动器")
    label.frame = NSRect(x: 24, y: 94, width: 130, height: 20)
    record.frame = NSRect(x: 190, y: 86, width: 196, height: 34)
    record.bezelStyle = .rounded
    record.target = self
    record.action = #selector(startRecording)
    record.toolTip = "点击录制快捷键"
    hint.frame = NSRect(x: 24, y: 54, width: 360, height: 24)
    hint.font = .systemFont(ofSize: 12)
    let reset = NSButton(title: "恢复默认", target: self, action: #selector(resetShortcut))
    reset.frame = NSRect(x: 284, y: 12, width: 102, height: 32)
    for view in [label, record, hint, reset] { contentView?.addSubview(view) }
    finishRecording()
  }

  func show() {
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
