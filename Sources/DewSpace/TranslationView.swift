import SwiftUI

struct TranslationBadge: View {
  let language: AppLanguage

  var body: some View {
    Text(language.text("Translate"))
      .font(.system(size: 15, weight: .medium))
      .foregroundStyle(Color.accentColor)
      .padding(.horizontal, 10).padding(.vertical, 6)
      .background(Color.accentColor.opacity(0.12), in: Capsule())
  }
}

struct TranslateButton: View {
  var language: AppLanguage
  let submit: () -> Void
  @State private var hovered = false

  var body: some View {
    let tint = hovered ? Color.accentColor : Color.primary
    Button(action: submit) {
      HStack(spacing: 5) {
        Text(language.text("Translate"))
          .font(.system(size: 13))
        Image(systemName: "return")
          .font(.system(size: 11, weight: .medium))
          .frame(width: 22, height: 18)
          .background(tint.opacity(hovered ? 0.14 : 0.08), in: RoundedRectangle(cornerRadius: 5))
      }
      .foregroundStyle(tint.opacity(hovered ? 1 : 0.65))
      .padding(.horizontal, 4)
      .frame(height: 28)
      .contentShape(Rectangle())
      .fixedSize()
    }
    .buttonStyle(.plain)
    .focusable(false)
    .onHover { hovered = $0 }
    .accessibilityLabel(language.text("Translate"))
    .padding(.trailing, 8)
    .overlay(alignment: .trailing) {
      Rectangle().fill(.separator).frame(width: 1, height: 16)
    }
  }
}

struct TranslationView: View {
  static let comparisonFontSize: CGFloat = 17
  static let toolbarHeight: CGFloat = 50
  private static let resultInsets = EdgeInsets(top: 16, leading: 0, bottom: 12, trailing: 0)

  static func compactHeight(textHeight: CGFloat) -> CGFloat {
    let contentHeight = max(32, textHeight + 4)
    let divider: CGFloat = 1
    return min(240, resultInsets.top + contentHeight + resultInsets.bottom + divider + toolbarHeight)
  }

  let query: TranslationQuery
  let state: TranslationState
  let language: AppLanguage
  let speechButton: SpeechButton
  let originalSpeech: SpeechButton
  let editor: NSTextView?
  let toggleComparison: () -> Void
  let copyOriginal: () -> Void
  let sourceOverride: TranslationLanguage?
  let targetOverride: TranslationLanguage?
  let choose: (TranslationLanguage?, SpeechPart) -> Void
  let submit: () -> Void

  private func selector(_ part: SpeechPart) -> some View {
    let source = part == .original
    let selected = source ? sourceOverride : targetOverride
    let current = source ? query.source : query.target
    let automatic = language.text(source ? "Auto-detect" : "Automatic")
    let name = current.name(in: language)
    let title = source && selected == nil
      ? (query.text.isEmpty ? automatic : String(format: language.text("%@ (auto-detected)"), name))
      : name
    return Menu {
      Button {
        choose(nil, part)
      } label: {
        Text(automatic)
        if selected == nil { Image(systemName: "checkmark") }
      }
      Divider()
      ForEach(TranslationLanguage.allCases, id: \.self) { option in
        Button {
          choose(option, part)
        } label: {
          Text(verbatim: option.name(in: language))
          if selected == option { Image(systemName: "checkmark") }
        }
      }
    } label: {
      Text(verbatim: title).lineLimit(1)
    }
    .menuStyle(.borderlessButton)
    .fixedSize(horizontal: editor == nil, vertical: true)
    .focusable(false)
    .help(language.text(source ? "Source language" : "Target language"))
  }

  var body: some View {
    if let editor {
      HStack(spacing: 0) {
        VStack(alignment: .leading, spacing: 16) {
          HStack(spacing: 8) {
            Button(action: toggleComparison) {
              Image(systemName: "chevron.left")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.secondary)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusable(false)
            .accessibilityLabel(language.text("Back"))
            .help(language.text("Back") + "  Esc")
            .padding(.leading, -8)
            selector(.original)
            Spacer()
            originalSpeech.disabled(query.text.isEmpty)
          }
          ComparisonInput(editor: editor, title: language.text("Source text"))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
          Button(action: copyOriginal) {
            Label(language.text("Copy original"), systemImage: "doc.on.doc")
          }
          .buttonStyle(.plain)
          .foregroundStyle(Color.secondary)
          .disabled(query.text.isEmpty)
          .frame(height: 24)
        }
        .padding(.horizontal, 24).padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        Divider()
        VStack(alignment: .leading, spacing: 16) {
          HStack {
            selector(.translation)
            Spacer()
            speechButton.disabled(state.output == nil)
          }
          result.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
          HStack {
            provider
            Spacer()
            action
          }.frame(height: 24)
        }
        .padding(.horizontal, 24).padding(.vertical, 16)
        .frame(maxWidth: .infinity)
      }
      .font(.system(size: 13))
    } else {
      VStack(spacing: 0) {
        switch state {
        case .translated:
          HStack(alignment: .top, spacing: 12) {
            result
            expandButton.padding(.trailing, -6).offset(y: -3)
          }
          .padding(Self.resultInsets)
          Divider()
        case .failed, .missingLanguages:
          result.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
          Divider()
        case .ready, .loading:
          EmptyView()
        }
        compactToolbar
      }
      .padding(.horizontal, 24)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  private var expandButton: some View {
    Button(action: toggleComparison) {
      Image(systemName: "arrow.up.left.and.arrow.down.right")
        .font(.system(size: 16, weight: .medium))
        .frame(width: 32, height: 32)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .foregroundStyle(Color.secondary)
    .focusable(false)
    .accessibilityLabel(language.text("Compare texts"))
    .help(language.text("Compare texts") + "  ⌘E")
  }

  private var compactToolbar: some View {
    HStack(spacing: 12) {
      HStack(spacing: 6) {
        selector(.original)
        Image(systemName: "arrow.right").imageScale(.small)
        selector(.translation)
      }
      if state.output != nil {
        provider.font(.system(size: 12)).lineLimit(1)
      }
      Spacer(minLength: 4)
      if state.output == nil { expandButton }
      if state != .ready { action }
    }
    .font(.system(size: 13)).foregroundStyle(.secondary)
    .frame(height: Self.toolbarHeight)
  }

  @ViewBuilder private var result: some View {
    switch state {
    case .translated(let text, _):
      ScrollView {
        Text(verbatim: text)
          .font(.system(size: editor == nil ? 20 : Self.comparisonFontSize))
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      .scrollBounceBehavior(.basedOnSize)
    case .missingLanguages:
      Link(
        language.text("Download offline languages in System Settings ↗"),
        destination: TranslationSettings.manageURL)
    case .failed:
      Text(language.text("Translation failed. Press Return to retry."))
    case .ready:
      if editor != nil {
        Text(language.text("Press Return to translate")).font(.system(size: Self.comparisonFontSize)).foregroundStyle(
          .tertiary)
      }
    case .loading:
      if editor != nil { Color.clear }
    }
  }

  @ViewBuilder private var provider: some View {
    if case .translated(_, let provider) = state {
      Text(provider == "Youdao" ? language.text("Youdao") : provider).foregroundStyle(.secondary)
    }
  }

  @ViewBuilder private var action: some View {
    if state == .loading {
      ProgressView().controlSize(.small)
      Text(language.text("Translating…"))
    } else {
      Button(action: submit) {
        HStack(spacing: 5) {
          Text(
            language.text(state.output != nil ? "Copy" : state == .ready ? "Translate" : "Retry"))
          Image(systemName: "return")
        }
      }
      .buttonStyle(.plain)
      .foregroundStyle(state == .ready || state.output != nil ? Color.secondary : Color.primary)
      .disabled(query.text.isEmpty)
    }
  }
}

private struct ComparisonInput: NSViewRepresentable {
  let editor: NSTextView
  let title: String

  func makeNSView(context: Context) -> NSScrollView {
    let scroll = NSScrollView()
    scroll.drawsBackground = false
    scroll.hasVerticalScroller = true
    scroll.autohidesScrollers = true
    scroll.documentView = editor
    return scroll
  }

  func updateNSView(_ view: NSScrollView, context: Context) {
    editor.setAccessibilityLabel(title)
  }
}
