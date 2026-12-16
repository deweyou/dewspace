import AppKit
import LauncherCore
import SwiftUI

private enum Layout {
  static let panelRadius: CGFloat = 22
  static let resultInset: CGFloat = 8
  static let rowHeight: CGFloat = 48
}

private final class GlassTint: NSView {
  var offsetFromTop: CGFloat = 0

  override func viewDidChangeEffectiveAppearance() {
    super.viewDidChangeEffectiveAppearance()
    needsDisplay = true
  }

  override func draw(_ dirtyRect: NSRect) {
    let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    let colors =
      dark
      ? [
        NSColor(red: 0.14, green: 0.47, blue: 1, alpha: 0.06),
        NSColor(red: 0.43, green: 0.35, blue: 0.94, alpha: 0.05),
        NSColor(red: 0.74, green: 0.39, blue: 0.93, alpha: 0.05),
      ]
      : [
        NSColor(red: 0.02, green: 0.50, blue: 1, alpha: 0.06),
        NSColor(red: 0.55, green: 0.42, blue: 1, alpha: 0.04),
        NSColor(red: 1, green: 0.32, blue: 0.55, alpha: 0.055),
      ]

    // Anchor both slices to the search field so changing row count never shifts the tint.
    let top = bounds.maxY + offsetFromTop
    NSGradient(colors: colors)?.draw(
      from: NSPoint(x: 0, y: top - bounds.width * 0.4),
      to: NSPoint(x: bounds.width, y: top),
      options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation])
  }
}

private struct SearchMark: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var active = false
  var presentation = 0

  private struct Pose {
    var drop: CGFloat = 0
    var stretch: CGFloat = 1
    var bar: CGFloat = 0
  }

  private var silhouette: some View {
    KeyframeAnimator(initialValue: Pose(), trigger: presentation) { pose in
      ZStack {
        Image("DewDrop").resizable()
          .scaleEffect(x: 1 / pose.stretch, y: pose.stretch, anchor: UnitPoint(x: 0.5, y: 0.75))
          .offset(y: pose.drop)
        Image("SpaceBar").resizable().offset(y: pose.bar)
      }
      .frame(width: 24, height: 24)
    } keyframes: { _ in
      KeyframeTrack(\.drop) {
        MoveKeyframe(-13)
        LinearKeyframe(2, duration: 0.22, timingCurve: .easeIn)
        CubicKeyframe(3.5, duration: 0.06)
        CubicKeyframe(-1.2, duration: 0.12)
        CubicKeyframe(0, duration: 0.12)
      }
      KeyframeTrack(\.stretch) {
        MoveKeyframe(1)
        CubicKeyframe(1.1, duration: 0.22)
        CubicKeyframe(0.84, duration: 0.06)
        CubicKeyframe(1.04, duration: 0.12)
        CubicKeyframe(1, duration: 0.12)
      }
      KeyframeTrack(\.bar) {
        MoveKeyframe(0)
        LinearKeyframe(0, duration: 0.22)
        CubicKeyframe(1.5, duration: 0.06)
        CubicKeyframe(-0.4, duration: 0.12)
        CubicKeyframe(0, duration: 0.12)
      }
    }
  }

  var body: some View {
    Color(nsColor: .secondaryLabelColor)
      .overlay {
        LinearGradient(
          colors: [Color(red: 0.24, green: 0.65, blue: 1), Color(red: 0.62, green: 0.42, blue: 0.94)],
          startPoint: .leading, endPoint: .trailing
        )
        .opacity(active ? 1 : 0)
      }
      .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: active)
      .mask {
        if reduceMotion {
          Image("DewSpaceTemplate").resizable().frame(width: 24, height: 24)
        } else {
          silhouette
        }
      }
      .accessibilityHidden(true)
      .allowsHitTesting(false)
  }
}

private struct Matches: View {
  let apps: [Application]
  let selection: Int
  let language: AppLanguage
  let runningPaths: Set<String>
  let duplicateNames: Set<String>
  let showNumbers: Bool
  let message: String?
  let open: (Application) -> Void
  @State private var hovered: URL?

  var body: some View {
    VStack(spacing: 0) {
      if let message {
        Text(message).foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ScrollViewReader { reader in
          ScrollView {
            LazyVStack(spacing: 0) {
              ForEach(apps.indices, id: \.self) { index in
                let app = apps[index]
                let selected = index == selection
                Button {
                  open(app)
                } label: {
                  HStack(spacing: 13) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                      .resizable().frame(width: 34, height: 34)
                    VStack(alignment: .leading, spacing: 1) {
                      HStack(spacing: 7) {
                        Text(app.name).font(.system(size: 16)).lineLimit(1)
                        if runningPaths.contains(app.url.path) {
                          Circle().fill(Color(nsColor: .systemGreen)).frame(width: 6, height: 6)
                            .accessibilityLabel(language.text("Running"))
                        }
                      }
                      if duplicateNames.contains(app.name.lowercased()) {
                        Text((app.url.path as NSString).abbreviatingWithTildeInPath)
                          .font(.system(size: 11)).foregroundStyle(.secondary)
                          .lineLimit(1).truncationMode(.middle)
                      }
                    }
                    Spacer()
                    if showNumbers && index < 9 {
                      Text("⌘\(index + 1)").monospacedDigit().foregroundStyle(.secondary)
                    } else if selected {
                      Image(systemName: "return").foregroundStyle(.secondary)
                    }
                  }
                  .padding(.horizontal, 14).frame(height: Layout.rowHeight)
                  .background(
                    .primary.opacity(selected ? 0.13 : hovered == app.id ? 0.06 : 0),
                    in: RoundedRectangle(cornerRadius: Layout.panelRadius - Layout.resultInset)
                  )
                  .contentShape(Rectangle())
                }
                .buttonStyle(.plain).focusable(false).help(app.url.path)
                .onHover { inside in hovered = inside ? app.id : nil }
                .id(index)
              }
            }
          }
          .onChange(of: selection) { reader.scrollTo(selection) }
          .onChange(of: apps.first?.id) { reader.scrollTo(selection) }
          .padding(.vertical, Layout.resultInset)
        }
      }
    }
    .padding(.horizontal, Layout.resultInset)
    .background(Color(nsColor: .windowBackgroundColor).opacity(0.10))
  }
}

final class Launcher: NSPanel, NSTextFieldDelegate {
  override var canBecomeKey: Bool { true }
  var showSettings: (() -> Void)?

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command {
      switch event.charactersIgnoringModifiers {
      case ",":
        showSettings?()
        return true
      case "v":
        field.currentEditor()?.paste(nil)
        return true
      case "c":
        field.currentEditor()?.copy(nil)
        return true
      case "x":
        field.currentEditor()?.cut(nil)
        return true
      case "a":
        field.currentEditor()?.selectAll(nil)
        return true
      default: break
      }
    }
    return super.performKeyEquivalent(with: event)
  }

  private var language = AppLanguage.system.resolved()
  private let field = NSTextField()
  private let mark = NSHostingView(rootView: SearchMark())
  private let resultGlass = NSGlassEffectView()
  private let gap: CGFloat = 10
  private let canvas = GlassTint()
  private let resultTint = GlassTint()
  private var results: NSHostingView<Matches>?
  let preferences = SearchPreferences()
  private lazy var history = SearchHistory(queries: preferences.launchQueries)
  var onIndexLoaded: (([Application]) -> Void)?
  private(set) var apps: [Application] = []
  private var runningPaths = Set<String>()
  private var showNumbers = false
  private var duplicateNames = Set<String>()
  private var matches: [Application] = [] {
    didSet {
      var seen = Set<String>()
      duplicateNames.removeAll()
      for app in matches {
        let name = app.name.lowercased()
        if !seen.insert(name).inserted { duplicateNames.insert(name) }
      }
    }
  }
  private var selection = 0
  private var displayedQuery = ""
  var selectedApp: Application? {
    isVisible && matches.indices.contains(selection) ? matches[selection] : nil
  }
  private var loaded = false
  private let monitor = ApplicationMonitor()
  private var top: CGFloat = 0
  private var maxRows = 7
  private let header: CGFloat = 60

  init() {
    super.init(
      contentRect: NSRect(x: 0, y: 0, width: 640, height: header),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    isFloatingPanel = true
    level = .floating
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    hidesOnDeactivate = false
    isOpaque = false
    backgroundColor = .clear
    hasShadow = true
    isReleasedWhenClosed = false
    let container = NSView(frame: NSRect(origin: .zero, size: frame.size))
    contentView = container
    let glass = NSGlassEffectView(frame: container.bounds)
    glass.cornerRadius = Layout.panelRadius
    glass.autoresizingMask = [.width, .minYMargin]
    container.addSubview(glass)
    resultGlass.cornerRadius = Layout.panelRadius
    resultGlass.wantsLayer = true
    resultGlass.layer?.cornerCurve = .continuous
    resultGlass.layer?.cornerRadius = Layout.panelRadius
    resultGlass.layer?.masksToBounds = true
    resultTint.offsetFromTop = header + gap
    resultTint.autoresizingMask = [.width, .height]
    resultGlass.contentView = resultTint
    resultGlass.isHidden = true
    container.addSubview(resultGlass)
    canvas.frame = glass.bounds
    canvas.autoresizingMask = [.width, .height]
    glass.contentView = canvas
    mark.sizingOptions = []
    mark.frame = NSRect(x: 27, y: 0, width: 24, height: header)
    mark.autoresizingMask = [.minYMargin]
    canvas.addSubview(mark)
    field.isBordered = false
    field.drawsBackground = false
    field.focusRingType = .none
    field.font = .systemFont(ofSize: 22)
    field.placeholderString = language.text("Search")
    field.usesSingleLineMode = true
    field.isAutomaticTextCompletionEnabled = false
    field.delegate = self
    let fieldHeight = field.intrinsicContentSize.height
    field.frame = NSRect(
      x: 64, y: ((header - fieldHeight) / 2).rounded(), width: 548, height: fieldHeight)
    field.autoresizingMask = [.width, .minYMargin]
    canvas.addSubview(field)
    monitor.onRunningPaths = { [weak self] paths in
      guard let self, paths != runningPaths else { return }
      runningPaths = paths
      if isVisible && !matches.isEmpty { render() }
    }
    monitor.onApplications = { [weak self] in self?.updateApplications($0) }
    monitor.refreshIfNeeded()
  }

  private func updateApplications(_ updated: [Application]) {
    let previous = selectedApp?.id
    apps = updated
    loaded = true
    onIndexLoaded?(apps)
    guard isVisible, !displayedQuery.isEmpty else { return }
    matches = preferences.search(displayedQuery, in: apps)
    selection = matches.firstIndex { $0.id == previous } ?? 0
    render()
  }

  func setLanguage(_ newLanguage: AppLanguage) {
    guard language != newLanguage else { return }
    language = newLanguage
    field.placeholderString = language.text("Search")
    if isVisible { render() }
  }

  func toggle() {
    if isVisible && isKeyWindow {
      orderOut(nil)
      return
    }
    guard
      let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
        ?? NSScreen.main
    else { return }
    let area = screen.visibleFrame
    let width = min(640, area.width - 32)
    top = (area.maxY - area.height * 0.28).rounded()
    maxRows = max(
      1,
      min(9, Int((top - area.minY - header - gap - 2 * Layout.resultInset - 16) / Layout.rowHeight))
    )
    setFrame(
      NSRect(x: (area.midX - width / 2).rounded(), y: top - header, width: width, height: header),
      display: false)
    showNumbers = false
    field.stringValue = ""
    search()
    makeKeyAndOrderFront(nil)
    makeFirstResponder(field)
    mark.rootView.presentation += 1
    monitor.refreshIfNeeded()
  }

  override func orderOut(_ sender: Any?) {
    if isVisible { history.finish(displayedQuery) }
    super.orderOut(sender)
  }

  override func resignKey() {
    super.resignKey()
    if isVisible { orderOut(nil) }
  }

  func controlTextDidChange(_ notification: Notification) { search() }

  override func sendEvent(_ event: NSEvent) {
    if event.type == .flagsChanged {
      let command =
        event.modifierFlags.intersection([.command, .option, .control, .shift]) == .command
      if showNumbers != command {
        showNumbers = command
        if !matches.isEmpty { render() }
      }
    }
    if event.type == .keyDown, let index = Self.shortcutIndex(event, count: matches.count) {
      if !event.isARepeat { launch(matches[index]) }
      return
    }
    super.sendEvent(event)
    // Marked text changes can precede NSTextField's notification until the IME commits.
    if event.type == .keyDown, isKeyWindow, (history.preview ?? displayedQuery) != searchText {
      search()
    }
  }

  static func shortcutIndex(_ event: NSEvent, count: Int) -> Int? {
    guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
      let characters = event.charactersIgnoringModifiers, let digit = Int(characters),
      (1...9).contains(digit), digit <= count
    else { return nil }
    return digit - 1
  }

  private var searchText: String {
    guard let editor = field.currentEditor() as? NSTextView else { return field.stringValue }
    guard editor.hasMarkedText(), let range = Range(editor.markedRange(), in: editor.string)
    else { return editor.string }
    let letters = editor.string[range].filter { $0 != "'" && $0 != "’" }
    return editor.string.replacingCharacters(in: range, with: letters)
  }

  private func search() {
    history.stopBrowsing()
    displayResults(for: searchText)
  }

  private func displayResults(for query: String) {
    updateMark(for: query)
    selection = 0
    displayedQuery = query
    matches = preferences.search(query, in: apps)
    render()
  }

  private func updateMark(for query: String) {
    let active = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    if mark.rootView.active != active { mark.rootView.active = active }
  }

  private func render() {
    let empty = displayedQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let height: CGFloat =
      empty
      ? 0 : CGFloat(max(1, min(matches.count, maxRows))) * Layout.rowHeight + 2 * Layout.resultInset
    let total = header + (empty ? 0 : gap + height)
    setFrame(
      NSRect(x: frame.minX, y: top - total, width: frame.width, height: total), display: false)
    guard !empty else {
      resultGlass.isHidden = true
      results?.removeFromSuperview()
      results = nil
      return
    }
    resultGlass.frame = NSRect(x: 0, y: 0, width: frame.width, height: height)
    resultTint.frame = resultGlass.bounds
    resultGlass.isHidden = false
    let message: String?
    if !loaded {
      message = language.text("Loading apps…")
    } else if apps.isEmpty {
      message = language.text("Couldn’t load apps. Reopen the launcher.")
    } else {
      message = matches.isEmpty ? language.text("No apps found") : nil
    }
    let view = Matches(
      apps: matches, selection: selection, language: language, runningPaths: runningPaths,
      duplicateNames: duplicateNames, showNumbers: showNumbers, message: message
    ) { [weak self] in
      self?.launch($0)
    }
    if let results {
      results.rootView = view
    } else {
      let host = NSHostingView(rootView: view)
      host.sizingOptions = []
      host.frame = resultGlass.bounds
      host.autoresizingMask = [.width, .height]
      resultTint.addSubview(host)
      results = host
    }
  }

  func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
    guard !textView.hasMarkedText() else { return false }
    switch command {
    case #selector(NSResponder.cancelOperation(_:)): orderOut(nil)
    case #selector(NSResponder.insertNewline(_:)):
      if NSApp.currentEvent?.isARepeat == true { return true }
      if history.preview != nil {
        search()
      } else if matches.indices.contains(selection) {
        launch(matches[selection])
      }
    case #selector(NSResponder.moveDown(_:)), #selector(NSResponder.moveUp(_:)):
      let up = command == #selector(NSResponder.moveUp(_:))
      if let query = up ? history.previous(from: textView.string) : history.next() {
        // Only update the editor. The active search stays empty until Return or an edit.
        textView.string = query
        textView.selectAll(nil)
        updateMark(for: query)
        return true
      }
      history.stopBrowsing()
      guard !matches.isEmpty else { return true }
      let step = up ? -1 : 1
      selection = (selection + step + matches.count) % matches.count
      render()
    default: return false
    }
    return true
  }

  private func launch(_ app: Application) {
    let query = displayedQuery
    orderOut(nil)
    Task {
      do {
        _ = try await NSWorkspace.shared.openApplication(at: app.url, configuration: .init())
        preferences.recordLaunch(app, query: query)
      } catch {
        NSApp.activate()
        let alert = NSAlert(error: error)
        alert.messageText = String(format: language.text("Couldn’t open %@."), app.name)
        alert.runModal()
      }
    }
  }
}
