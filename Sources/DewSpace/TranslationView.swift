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

struct TranslationView: View {
  let query: TranslationQuery
  let state: TranslationState
  let language: AppLanguage
  let speechButton: SpeechButton
  let sourceOverride: TranslationLanguage?
  let targetOverride: TranslationLanguage?
  let choose: (TranslationLanguage?, SpeechPart) -> Void
  let submit: () -> Void

  private func selector(_ part: SpeechPart) -> some View {
    let source = part == .original
    let selected = source ? sourceOverride : targetOverride
    let current = source ? query.source : query.target
    return Menu {
      Button {
        choose(nil, part)
      } label: {
        Text(language.text("Automatic"))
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
      Text(verbatim: current.name(in: language)).lineLimit(1)
    }
    .menuStyle(.borderlessButton)
    .fixedSize()
    .focusable(false)
    .help(language.text(source ? "Source language" : "Target language"))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      switch state {
      case .translated(let text, _):
        HStack(alignment: .top, spacing: 12) {
          ScrollView {
            Text(verbatim: text).font(.system(size: 20))
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .scrollBounceBehavior(.basedOnSize)
          speechButton.padding(.trailing, -6).offset(y: -3)
        }
      case .missingLanguages:
        Link(
          language.text("Download offline languages in System Settings ↗"),
          destination: TranslationSettings.manageURL)
      case .failed:
        Text(language.text("Translation failed. Press Return to retry."))
      default: EmptyView()
      }
      HStack(spacing: 12) {
        HStack(spacing: 6) {
          selector(.original)
          Image(systemName: "arrow.right").imageScale(.small)
          selector(.translation)
        }
        if case .translated(_, let provider) = state {
          Text(provider == "Youdao" ? language.text("Youdao") : provider)
        } else if state == .ready {
          Text("Google")
        }
        Spacer()
        if state == .loading {
          ProgressView().controlSize(.small)
          Text(language.text("Translating…"))
        } else {
          Button(action: submit) {
            HStack(spacing: 5) {
              Text(
                language.text(
                  state.output != nil ? "Copy" : state == .ready ? "Translate" : "Retry"))
              Image(systemName: "return")
            }
          }.buttonStyle(.plain).foregroundStyle(.primary)
        }
      }
      .font(.system(size: 13)).foregroundStyle(.secondary)
    }
    .padding(.horizontal, 24).padding(.vertical, 16)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
