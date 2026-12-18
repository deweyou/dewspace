import AppKit
import LauncherCore
import SwiftUI

private enum Layout {
  static let panelRadius: CGFloat = 22
  static let resultInset: CGFloat = 8
  static let rowHeight: CGFloat = 48
  static let calculationHeight: CGFloat = 68
  static let dividerHeight: CGFloat = 9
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

private enum LauncherMatch: Identifiable {
  case currency(CurrencyQuery, ExchangeRates.Quote?, failed: Bool)
  case calculation(String, detail: String? = nil)
  case app(Application)
  case command(SlashCommand)
  case suggestion(QuerySuggestion)

  func help(in language: AppLanguage) -> String {
    switch self {
    case .currency(_, nil, let failed): language.text(failed ? "Retry" : "Loading exchange rates…")
    case .currency, .calculation: language.text("Copy result")
    case .suggestion(let action): action.title(in: language).full
    case .app(let app): app.url.path
    case .command(let command): command.title(in: language)
    }
  }

  var isSuggestion: Bool {
    if case .suggestion = self { return true }
    return false
  }

  var rowHeight: CGFloat {
    switch self {
    case .calculation, .currency: Layout.calculationHeight
    default: Layout.rowHeight
    }
  }

  var id: String {
    switch self {
    case .currency: "currency"
    case .calculation: "calculation"
    case .app(let app): app.url.path
    case .command(let command): command.rawValue
    case .suggestion(.open): "suggestion.open"
    case .suggestion(.translate): "suggestion.translate"
    case .suggestion(.search): "suggestion.search"
    }
  }
}

private struct Matches: View {
  let items: [LauncherMatch]
  let pinnedCount: Int
  let dividerIndex: Int?
  let preferences: SearchPreferences
  let selection: Int
  let language: AppLanguage
  let runningPaths: Set<String>
  let duplicateNames: Set<String>
  let showNumbers: Bool
  let message: String?
  let open: (LauncherMatch) -> Void
  @State private var hovered: String?

  private func resultText(_ value: String, detail: String?) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(verbatim: value)
        .font(.system(size: detail == nil ? 32 : 23, weight: .medium)).monospacedDigit()
        .lineLimit(1).minimumScaleFactor(0.5).truncationMode(.middle)
      if let detail {
        Text(verbatim: detail).font(.system(size: 12)).foregroundStyle(.secondary)
          .lineLimit(1)
      }
    }
  }

  private func row(_ index: Int) -> some View {
    let item = items[index]
    let selected = index == selection
    return Button {
      open(item)
    } label: {
      HStack(spacing: 13) {
        switch item {
        case .currency(_, let quote, let failed):
          Image(systemName: "equal")
            .font(.system(size: 23, weight: .medium))
            .foregroundStyle(.secondary).frame(width: 34, height: 34)
          if let quote {
            let source = failed ? language.text("Cached") : "Frankfurter"
            resultText(quote.value, detail: "\(quote.rate) · \(quote.date) · \(source)")
          } else {
            Text(language.text(failed ? "Exchange rate unavailable" : "Loading exchange rates…"))
              .font(.system(size: 16))
          }
        case .calculation(let value, let detail):
          Image(systemName: detail == nil ? "equal" : "clock")
            .font(.system(size: 23, weight: .medium))
            .foregroundStyle(.secondary).frame(width: 34, height: 34)
          resultText(value, detail: detail)
        case .command(let command):
          // The overlapping translation bubbles are wider and heavier than the gear.
          Image(systemName: command.symbol)
            .font(.system(size: command == .translate ? 18 : 23))
            .frame(width: 34, height: 34)
          Text(command.title(in: language))
            .font(.system(size: 16)).lineLimit(1)
        case .suggestion(let action):
          HStack(spacing: 6) {
            Image(systemName: action.symbol)
              .font(.system(size: 18)).frame(width: 34, height: 34)
            let title = action.title(in: language)
            HStack(spacing: 0) {
              Text(verbatim: title.prefix).fixedSize()
              Text(verbatim: title.query).truncationMode(.middle)
              Text(verbatim: title.suffix).fixedSize()
            }
            .font(.system(size: 16)).lineLimit(1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: title.full))
          }
        case .app(let app):
          Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
            .resizable().frame(width: 34, height: 34)
          VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 7) {
              Text(verbatim: preferences.displayName(for: app)).font(.system(size: 16))
                .lineLimit(1)
              if runningPaths.contains(app.url.path) {
                Circle().fill(Color(nsColor: .systemGreen)).frame(width: 6, height: 6)
                  .accessibilityLabel(language.text("Running"))
              }
            }
            if duplicateNames.contains(preferences.displayName(for: app).lowercased()) {
              Text((app.url.path as NSString).abbreviatingWithTildeInPath)
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.middle)
            }
          }
        }
        Spacer()
        if showNumbers && index < 9 {
          Text("⌘\(index + 1)").monospacedDigit().foregroundStyle(.secondary)
        } else if selected {
          if case .currency(_, nil, false) = item {
            ProgressView().controlSize(.small)
          } else {
            switch item {
            case .calculation, .currency:
              Text(item.help(in: language)).fixedSize().foregroundStyle(.secondary)
            default: EmptyView()
            }
            Image(systemName: "return").foregroundStyle(.secondary)
          }
        }
      }
      .padding(.horizontal, 14).frame(height: item.rowHeight)
      .background(
        .primary.opacity(selected ? 0.13 : hovered == item.id ? 0.06 : 0),
        in: RoundedRectangle(cornerRadius: Layout.panelRadius - Layout.resultInset)
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain).focusable(false).help(item.help(in: language))
    .onHover { inside in hovered = inside ? item.id : nil }
    .padding(.top, index == dividerIndex ? Layout.dividerHeight : 0)
    .overlay(alignment: .top) {
      if index == dividerIndex {
        Divider().padding(.horizontal, 14).frame(height: Layout.dividerHeight)
      }
    }
  }

  var body: some View {
    let boundary = items.count - pinnedCount
    VStack(spacing: 0) {
      if let message {
        Text(message).foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        if boundary > 0 {
          ScrollViewReader { reader in
            ScrollView {
              LazyVStack(spacing: 0) {
                ForEach(0..<boundary, id: \.self) { index in
                  row(index).id(index)
                }
              }
            }
            .onChange(of: selection) {
              if selection < boundary { reader.scrollTo(selection) }
            }
            .onChange(of: items.first?.id) { reader.scrollTo(selection) }
          }
        }
        ForEach(boundary..<items.count, id: \.self) { index in
          row(index)
        }
      }
    }
    .padding(.vertical, Layout.resultInset)
    .padding(.horizontal, Layout.resultInset)
    .background(Color(nsColor: .windowBackgroundColor).opacity(0.10))
  }
}

private final class LauncherFieldEditor: NSTextView {
  override func readSelection(from pasteboard: NSPasteboard, type: NSPasteboard.PasteboardType)
    -> Bool
  {
    guard let text = pasteboard.string(forType: .string), text.contains(where: \.isNewline) else {
      return super.readSelection(from: pasteboard, type: type)
    }
    let line = SelectedText.singleLine(text)
    if !line.isEmpty { insertText(line, replacementRange: selectedRange()) }
    return true
  }
}

private final class LauncherFieldCell: NSTextFieldCell {
  private lazy var editor: LauncherFieldEditor = {
    let editor = LauncherFieldEditor()
    editor.isFieldEditor = true
    return editor
  }()

  override func fieldEditor(for controlView: NSView) -> NSTextView? { editor }
}

final class Launcher: NSPanel, NSTextFieldDelegate, NSTextViewDelegate {
  override var canBecomeKey: Bool { true }
  var showSettings: (() -> Void)?

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
    if translating, event.charactersIgnoringModifiers?.lowercased() == "s",
      flags == .command || flags == [.command, .shift]
    {
      if !event.isARepeat { speak(flags.contains(.shift) ? .translation : .original) }
      return true
    }
    if flags == .command {
      switch event.charactersIgnoringModifiers {
      case "e" where translating:
        if !event.isARepeat { toggleComparison() }
        return true
      case "v":
        inputEditor?.paste(nil)
        return true
      case "c":
        if translating, inputEditor?.selectedRange.length == 0,
          translation.output != nil
        {
          copyTranslation()
        } else {
          inputEditor?.copy(nil)
        }
        return true
      case "x":
        inputEditor?.cut(nil)
        return true
      case "a":
        inputEditor?.selectAll(nil)
        return true
      default: break
      }
    }
    return super.performKeyEquivalent(with: event)
  }

  private var language = AppLanguage.system.resolved()
  let field = NSTextField()
  private let translate: (TranslationQuery) async throws -> TranslationState
  private let pasteboard: NSPasteboard
  private let rates: ExchangeRates
  private(set) var rateTask: Task<Void, Never>?
  private let speech = TranslationSpeech()
  private lazy var translateButton = NSHostingView(
    rootView: TranslateButton(language: language) { [weak self] in
      guard let self, translation == .ready, inputEditor?.hasMarkedText() != true else { return }
      submitTranslation()
    })
  private lazy var originalButton = NSHostingView(rootView: makeSpeechButton(.original))
  private var translating = false
  private var translationPreferences = TranslationPreferences.load()
  private var sourceOverride: TranslationLanguage?
  private var targetOverride: TranslationLanguage?
  private(set) var translationQuery = TranslationQuery("")
  private(set) var translation = TranslationState.ready
  private var translationTask: Task<Void, Never>?
  private var translationView: NSHostingView<TranslationView>?
  private lazy var badge = NSHostingView(rootView: TranslationBadge(language: language))
  private let mark = NSHostingView(rootView: DewSpaceMark())
  private let inputGlass = NSGlassEffectView()
  private let resultGlass = NSGlassEffectView()
  private var compactFrame: NSRect?
  var comparing: Bool { compactFrame != nil }
  private var inputEditor: NSTextView? {
    comparing ? comparisonEditor : field.currentEditor() as? NSTextView
  }
  private lazy var comparisonEditor: NSTextView = {
    let editor = LauncherFieldEditor()
    editor.isRichText = false
    editor.allowsUndo = true
    editor.drawsBackground = false
    editor.font = .systemFont(ofSize: TranslationView.comparisonFontSize)
    editor.textColor = .labelColor
    editor.textContainer?.lineFragmentPadding = 0
    editor.isVerticallyResizable = true
    editor.isHorizontallyResizable = false
    editor.autoresizingMask = [.width]
    editor.textContainer?.widthTracksTextView = true
    editor.delegate = self
    return editor
  }()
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
  private var commandNames = SlashNames()
  private var commandUsage: SlashCommandUsage
  private var commandMode = false
  private var matches: [LauncherMatch] = [] {
    didSet {
      var seen = Set<String>()
      duplicateNames.removeAll()
      for case .app(let app) in matches {
        let name = preferences.displayName(for: app).lowercased()
        if !seen.insert(name).inserted { duplicateNames.insert(name) }
      }
    }
  }
  private var selection = 0
  private var displayedQuery = ""
  var selectedApp: Application? {
    guard isVisible, matches.indices.contains(selection),
      case .app(let app) = matches[selection]
    else { return nil }
    return app
  }
  private var loaded = false
  private let monitor = ApplicationMonitor()
  private var top: CGFloat = 0
  private var availableRowHeight = 7 * Layout.rowHeight
  private let header: CGFloat = 60

  init(
    pasteboard: NSPasteboard = .general,
    rates: ExchangeRates = ExchangeRates(),
    commandUsage: SlashCommandUsage = SlashCommandUsage(),
    translate: @escaping (TranslationQuery) async throws -> TranslationState = {
      try await Translator.translate($0)
    }
  ) {
    self.commandUsage = commandUsage
    self.rates = rates
    self.pasteboard = pasteboard
    self.translate = translate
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
    let glass = inputGlass
    glass.frame = container.bounds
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
    field.cell = LauncherFieldCell(textCell: "")
    field.isEditable = true
    field.isBordered = false
    field.drawsBackground = false
    field.focusRingType = .none
    field.font = .systemFont(ofSize: 22)
    field.placeholderString = language.text("Search")
    field.usesSingleLineMode = true
    field.lineBreakMode = .byClipping
    field.cell?.isScrollable = true
    field.isAutomaticTextCompletionEnabled = false
    field.delegate = self
    let fieldHeight = field.intrinsicContentSize.height
    field.frame = NSRect(
      x: 64, y: ((header - fieldHeight) / 2).rounded(), width: 548, height: fieldHeight)
    field.autoresizingMask = [.width, .minYMargin]
    canvas.addSubview(field)
    badge.isHidden = true
    canvas.addSubview(badge)
    translateButton.isHidden = true
    canvas.addSubview(translateButton)
    originalButton.isHidden = true
    originalButton.autoresizingMask = [.minXMargin, .minYMargin]
    canvas.addSubview(originalButton)
    monitor.onRunningPaths = { [weak self] paths in
      guard let self, paths != runningPaths else { return }
      runningPaths = paths
      if isVisible && !matches.isEmpty { render() }
    }
    monitor.onApplications = { [weak self] in self?.updateApplications($0) }
    preferences.onImportsChanged = { [weak monitor] urls in monitor?.importedURLs = urls }
    monitor.importedURLs = preferences.importedURLs
    monitor.refreshIfNeeded()
  }

  private func updateApplications(_ updated: [Application]) {
    let previous = loaded && matches.indices.contains(selection) ? matches[selection].id : nil
    apps = updated
    loaded = true
    onIndexLoaded?(apps)
    guard isVisible, !translating, !commandMode, !displayedQuery.isEmpty else { return }
    matches = searchResults(for: displayedQuery)
    selection = matches.firstIndex { $0.id == previous } ?? 0
    render()
  }

  func setLanguage(_ newLanguage: AppLanguage) {
    guard language != newLanguage else { return }
    language = newLanguage
    translateButton.rootView.language = newLanguage
    field.placeholderString = language.text("Search")
    updateFieldLayout()
    if isVisible { render() }
  }

  var presentationScreen: NSScreen? {
    if isVisible, let screen { return screen }
    return NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
  }

  private var importedQuery: String?

  func toggle(selectedText: @MainActor () -> String? = { nil }) {
    if isVisible && isKeyWindow {
      orderOut(nil)
      return
    }
    guard let screen = presentationScreen else { return }
    let area = screen.visibleFrame
    let width = min(640, area.width - 32)
    top = (area.maxY - area.height * 0.28).rounded()
    availableRowHeight = top - area.minY - header - gap - 2 * Layout.resultInset - 16
    setFrame(
      NSRect(x: (area.midX - width / 2).rounded(), y: top - header, width: width, height: header),
      display: false)
    commandNames = .load()
    showNumbers = false
    let query = selectedText().map(SelectedText.singleLine) ?? ""
    importedQuery = query.isEmpty ? nil : query
    field.stringValue = query
    history.stopBrowsing()
    displayResults(for: query)
    makeKeyAndOrderFront(nil)
    makeFirstResponder(field)
    if !query.isEmpty { inputEditor?.selectAll(nil) }
    mark.rootView.presentation += 1
    monitor.refreshIfNeeded()
  }

  override func orderOut(_ sender: Any?) {
    if translating {
      if comparing { resetComparison() }
      speech.stop()
      translationTask?.cancel()
      translationTask = nil
      displayedQuery = ""
      translationQuery = TranslationQuery("", preferences: translationPreferences)
      field.stringValue = ""
      translationView?.removeFromSuperview()
      translationView = nil
      translating = false
      translation = .ready
      updateFieldLayout()
    } else if isVisible {
      history.finish(displayedQuery == importedQuery ? "" : displayedQuery)
    }
    importedQuery = nil
    super.orderOut(sender)
  }

  override func resignKey() {
    super.resignKey()
    if isVisible { orderOut(nil) }
  }

  func controlTextDidChange(_ notification: Notification) { search() }

  func textDidChange(_ notification: Notification) {
    if comparing { search() }
  }

  func textView(_ textView: NSTextView, doCommandBy command: Selector) -> Bool {
    guard comparing, !textView.hasMarkedText() else { return false }
    switch command {
    case #selector(NSResponder.insertNewline(_:)),
      #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)):
      if NSApp.currentEvent?.isARepeat != true { submitTranslation() }
    case #selector(NSResponder.cancelOperation(_:)):
      toggleComparison()
    default: return false
    }
    return true
  }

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
      if !event.isARepeat { execute(matches[index]) }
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
    guard let editor = inputEditor else { return field.stringValue }
    guard editor.hasMarkedText(), let range = Range(editor.markedRange(), in: editor.string)
    else { return editor.string }
    let letters = editor.string[range].filter { $0 != "'" && $0 != "’" }
    return editor.string.replacingCharacters(in: range, with: letters)
  }

  private func search() {
    history.stopBrowsing()
    let query = searchText
    if translating {
      speech.stop()
      translationTask?.cancel()
      translationTask = nil
      translation = .ready
      translationQuery = TranslationQuery(
        query, preferences: translationPreferences,
        source: sourceOverride, target: targetOverride)
      if targetOverride == translationQuery.source { targetOverride = nil }
      displayedQuery = query
      render()
    } else if (field.currentEditor() as? NSTextView)?.hasMarkedText() != true,
      let input = SlashCommand.translationInput(query, names: commandNames)
    {
      commandUsage.record(.translate)
      setTranslationMode(true, input: input)
    } else {
      displayResults(for: query)
    }
  }

  private func speak(_ part: SpeechPart) {
    guard translating, inputEditor?.hasMarkedText() != true else {
      return
    }
    speech.toggle(part, query: translationQuery, output: translation.output)
  }

  private func makeSpeechButton(_ part: SpeechPart) -> SpeechButton {
    SpeechButton(speech: speech, part: part, language: language) { [weak self] in
      self?.speak(part)
    }
  }

  private func updateFieldLayout() {
    originalButton.isHidden = !translating || displayedQuery.isEmpty
    originalButton.rootView = makeSpeechButton(.original)
    originalButton.frame = NSRect(
      x: canvas.bounds.width - 50, y: (header - 32) / 2, width: 32, height: 32)
    mark.isHidden = translating
    badge.isHidden = !translating
    badge.rootView = TranslationBadge(language: language)
    let size = badge.fittingSize
    badge.frame = NSRect(
      x: 18, y: (header - size.height) / 2, width: size.width, height: size.height)
    translateButton.isHidden = true
    let x = translating ? badge.frame.maxX + 10 : 64
    field.frame.size.width = canvas.bounds.width - x - (translating ? 58 : 28)
    field.frame.origin.x = x
    field.placeholderString = language.text(translating ? "Enter text to translate" : "Search")
  }

  private func layoutTranslateButton() {
    let show = translation == .ready && !translationQuery.text.isEmpty
      && inputEditor?.hasMarkedText() != true
    let end = originalButton.frame.minX - 8
    let size = translateButton.fittingSize
    let gap: CGFloat = 8
    let limit = end - size.width
    let width = (show ? limit - gap : end) - field.frame.minX
    if field.frame.width != width { field.frame.size.width = width }
    translateButton.isHidden = !show
    guard show else { return }
    let textWidth = field.attributedStringValue.size().width
    let x = min(limit, field.frame.minX + 2 + ceil(textWidth) + gap)
    translateButton.frame = NSRect(
      x: x, y: (header - size.height) / 2, width: size.width, height: size.height)
  }

  private func setTranslationMode(_ enabled: Bool, input: String = "") {
    sourceOverride = nil
    targetOverride = nil
    if enabled {
      translationPreferences = .load()
    }
    translating = enabled
    matches = []
    commandMode = false
    updateFieldLayout()
    field.stringValue = input
    field.currentEditor()?.undoManager?.removeAllActions()
    if let editor = field.currentEditor() as? NSTextView {
      editor.string = input
      editor.setSelectedRange(NSRange(location: input.utf16.count, length: 0))
    }
    search()
  }

  func chooseLanguage(_ value: TranslationLanguage?, for part: SpeechPart) {
    guard translating else { return }
    switch part {
    case .original:
      guard value != sourceOverride else { return }
      sourceOverride = value
      if value == targetOverride { targetOverride = nil }
    case .translation:
      guard value != targetOverride else { return }
      if value == translationQuery.source { sourceOverride = translationQuery.target }
      targetOverride = value
    }
    search()
    makeFirstResponder(comparing ? comparisonEditor : field)
  }

  private func resetComparison() {
    makeFirstResponder(nil)
    compactFrame = nil
    inputGlass.isHidden = false
    resultTint.offsetFromTop = header + gap
    comparisonEditor.undoManager?.removeAllActions()
    comparisonEditor.string = ""
  }

  func toggleComparison() {
    guard translating, inputEditor?.hasMarkedText() != true else { return }
    let selection = inputEditor?.selectedRange()
    if let compactFrame {
      resetComparison()
      field.stringValue = displayedQuery
      setFrame(compactFrame, display: false)
      render()
      makeFirstResponder(field)
    } else {
      guard !translationQuery.text.isEmpty else { return }
      compactFrame = frame
      makeFirstResponder(nil)
      inputGlass.isHidden = true
      resultTint.offsetFromTop = 0
      comparisonEditor.string = displayedQuery
      render()
      contentView?.layoutSubtreeIfNeeded()
      makeFirstResponder(comparisonEditor)
    }
    if let selection, NSMaxRange(selection) <= displayedQuery.utf16.count {
      inputEditor?.setSelectedRange(selection)
      let visible = comparing ? NSRange(location: 0, length: 0) : selection
      inputEditor?.scrollRangeToVisible(visible)
    }
  }

  private func copyOriginal() {
    pasteboard.clearContents()
    pasteboard.setString(displayedQuery, forType: .string)
  }

  private func copyTranslation() {
    guard let output = translation.output else { return }
    pasteboard.clearContents()
    pasteboard.setString(output, forType: .string)
  }

  private func submitTranslation() {
    if translation.output != nil {
      copyTranslation()
      orderOut(nil)
      return
    }
    let query = translationQuery
    guard !query.text.isEmpty, translation != .loading else { return }
    translation = .loading
    render()
    translationTask = Task { [weak self, translate] in
      let result = (try? await translate(query)) ?? .failed
      guard !Task.isCancelled, let self else { return }
      translation = result
      render()
    }
  }

  private func searchResults(for query: String) -> [LauncherMatch] {
    let engine = SearchEngine(rawValue: UserDefaults.standard.string(forKey: SearchEngine.key) ?? "")
      ?? .google
    if let time = TimeConversion().result(for: query) {
      return [.calculation(time.value, detail: time.detail), .suggestion(.search(query, engine))]
    }
    if !TimeConversion.resemblesDate(query),
      let value = UnitConversion.result(for: query) ?? Calculator.result(for: query)
    {
      return [.calculation(value), .suggestion(.search(query, engine))]
    }
    let home = Currency.home(override: UserDefaults.standard.string(forKey: Currency.key) ?? "")
    if let conversion = CurrencyQuery.parse(query, home: home) {
      if rates.needsRefresh() { refreshRates() }
      return [currencyMatch(conversion), .suggestion(.search(query, engine))]
    }
    let actions = QuerySuggestion.matches(query, engine: engine)
    let applications = preferences.search(query, in: apps).map(LauncherMatch.app)
    let suggestions = actions.map(LauncherMatch.suggestion)
    if case .open = actions.first { return suggestions + applications }
    return applications + suggestions
  }

  private func currencyMatch(_ query: CurrencyQuery) -> LauncherMatch {
    let quote = rates.quote(query)
    let failed = quote == nil ? rateTask == nil : rates.failed
    return .currency(query, quote, failed: failed)
  }

  private func refreshRates(force: Bool = false) {
    guard rateTask == nil else { return }
    rateTask = Task { [weak self, rates] in
      await rates.refresh(force: force)
      guard let self else { return }
      rateTask = nil
      // A single download serves the latest amount, even if the query changed mid-request.
      guard case .currency(let query, _, _) = matches.first else { return }
      matches[0] = currencyMatch(query)
      if isVisible { render() }
    }
  }

  private func displayResults(for query: String) {
    selection = 0
    displayedQuery = query
    let commands = commandUsage.matches(query, names: commandNames)
    commandMode = commands != nil
    matches =
      commands?.map(LauncherMatch.command)
      ?? searchResults(for: query)
    render()
  }

  private func textHeight(_ text: String, width: CGFloat) -> CGFloat {
    let bounds = (text as NSString).boundingRect(
      with: NSSize(width: max(1, width), height: 1000),
      options: [.usesLineFragmentOrigin, .usesFontLeading],
      attributes: [.font: NSFont.systemFont(ofSize: comparing ? TranslationView.comparisonFontSize : 20)])
    return ceil(bounds.height)
  }

  private func render() {
    let empty = displayedQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    originalButton.isHidden = !translating || empty
    if translating && !comparing { layoutTranslateButton() }
    let dividerIndex = matches.first.flatMap { first in
      matches.firstIndex { $0.isSuggestion != first.isSuggestion }
    }
    let dividerHeight = dividerIndex == nil ? 0 : Layout.dividerHeight
    let extraHeight = dividerHeight + (matches.first?.rowHeight ?? Layout.rowHeight) - Layout.rowHeight
    let maxRows = max(1, min(9, Int((availableRowHeight - extraHeight) / Layout.rowHeight)))
    let height: CGFloat
    if comparing {
      let area = (screen ?? NSScreen.main)?.visibleFrame ?? frame
      let width = frame.width
      let column = width / 2 - 54
      let content = max(
        textHeight(displayedQuery, width: column),
        textHeight(translation.output ?? "", width: column))
      height = min(420, max(240, top - area.minY - 20), max(240, content + 136))
      let target = NSRect(
        x: frame.minX, y: top - height,
        width: width, height: height)
      if frame != target { setFrame(target, display: false) }
    } else if translating {
      switch translation {
      case .ready, .loading: height = TranslationView.toolbarHeight
      case .translated(let text, _):
        height = TranslationView.compactHeight(
          textHeight: textHeight(text, width: frame.width - 104))
      case .missingLanguages, .failed: height = 118
      }
    } else {
      height =
        CGFloat(max(1, min(matches.count, maxRows))) * Layout.rowHeight + 2 * Layout.resultInset
        + extraHeight
    }
    if !comparing {
      let total = header + (empty ? 0 : gap + height)
      setFrame(
        NSRect(x: frame.minX, y: top - total, width: frame.width, height: total), display: false)
      translationView?.removeFromSuperview()
      translationView = nil
    }
    guard comparing || !empty else {
      resultGlass.isHidden = true
      results?.removeFromSuperview()
      results = nil
      return
    }
    resultGlass.frame = NSRect(x: 0, y: 0, width: frame.width, height: height)
    resultTint.frame = resultGlass.bounds
    resultGlass.isHidden = false
    if translating {
      results?.removeFromSuperview()
      results = nil
      let view = TranslationView(
        query: translationQuery, state: translation,
        language: language, speechButton: makeSpeechButton(.translation),
        originalSpeech: makeSpeechButton(.original),
        editor: comparing ? comparisonEditor : nil,
        toggleComparison: { [weak self] in self?.toggleComparison() },
        copyOriginal: { [weak self] in self?.copyOriginal() },
        sourceOverride: sourceOverride, targetOverride: targetOverride,
        choose: { [weak self] in self?.chooseLanguage($0, for: $1) }
      ) { [weak self] in self?.submitTranslation() }
      if let translationView {
        translationView.frame = resultTint.bounds
        translationView.rootView = view
        return
      }
      let host = NSHostingView(rootView: view)
      host.sizingOptions = []
      host.frame = resultTint.bounds
      resultTint.addSubview(host)
      translationView = host
      return
    }
    let message: String?
    if commandMode {
      message = matches.isEmpty ? language.text("No commands found") : nil
    } else if !loaded && matches.isEmpty {
      message = language.text("Loading apps…")
    } else if apps.isEmpty && matches.isEmpty {
      message = language.text("Couldn’t load apps. Reopen the launcher.")
    } else {
      message = matches.isEmpty ? language.text("No apps found") : nil
    }
    let pinnedCount = matches.reversed().prefix(while: \.isSuggestion).count
    let view = Matches(
      items: matches, pinnedCount: pinnedCount < maxRows ? pinnedCount : 0,
      dividerIndex: dividerIndex, preferences: preferences, selection: selection,
      language: language,
      runningPaths: runningPaths,
      duplicateNames: duplicateNames, showNumbers: showNumbers, message: message
    ) { [weak self] in
      self?.execute($0)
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
      if translating {
        submitTranslation()
      } else if history.preview != nil {
        search()
      } else if matches.indices.contains(selection) {
        execute(matches[selection])
      }
    case #selector(NSResponder.deleteBackward(_:)):
      guard translating, textView.string.isEmpty else { return false }
      setTranslationMode(false)
    case #selector(NSResponder.moveDown(_:)), #selector(NSResponder.moveUp(_:)):
      guard !translating else { return false }
      let up = command == #selector(NSResponder.moveUp(_:))
      if let query = up ? history.previous(from: textView.string) : history.next() {
        // Only update the editor. The active search stays empty until Return or an edit.
        textView.string = query
        textView.selectAll(nil)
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

  private func execute(_ item: LauncherMatch) {
    switch item {
    case .currency(let query, nil, let failed):
      guard failed, case .currency(let current, nil, true) = matches.first, current == query
      else { return }
      refreshRates(force: true)
      matches[0] = currencyMatch(query)
      render()
    case .currency(_, let quote?, _):
      pasteboard.clearContents()
      pasteboard.setString(quote.value, forType: .string)
      orderOut(nil)
    case .calculation(let value, _):
      pasteboard.clearContents()
      pasteboard.setString(value, forType: .string)
      orderOut(nil)
    case .suggestion(.open(let url, _)): openWebPage(url)
    case .suggestion(.search(let text, let engine)): openWebPage(engine.url(for: text))
    case .suggestion(.translate(let text)):
      setTranslationMode(true, input: text)
      submitTranslation()
    case .command(.translate):
      commandUsage.record(.translate)
      setTranslationMode(true)
    case .command(.settings):
      commandUsage.record(.settings)
      showSettings?()
    case .app(let app): launch(app)
    }
  }

  private func openWebPage(_ url: URL) {
    orderOut(nil)
    Task {
      do {
        try await Browser.open(url)
      } catch {
        NSApp.activate()
        let alert = NSAlert(error: error)
        alert.messageText = language.text("Couldn’t open webpage.")
        alert.runModal()
      }
    }
  }

  private func launch(_ app: Application) {
    let query = displayedQuery == importedQuery ? "" : displayedQuery
    orderOut(nil)
    Task {
      do {
        _ = try await NSWorkspace.shared.openApplication(at: app.url, configuration: .init())
        preferences.recordLaunch(app, query: query)
      } catch {
        NSApp.activate()
        let alert = NSAlert(error: error)
        alert.messageText = String(
          format: language.text("Couldn’t open %@."), preferences.displayName(for: app))
        alert.runModal()
      }
    }
  }
}
