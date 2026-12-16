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
  let submit: () -> Void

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
        Text(
          language.text(
            "Google unavailable. Download English and Chinese in System Settings → General → Language & Region → Translation Languages."
          ))
      case .rateLimited:
        Text(
          language.text(
            "Google is rate limiting requests. Try later or download English and Chinese for Apple Translation in System Settings."
          ))
      case .failed:
        Text(language.text("Translation failed. Press Return to retry."))
      default: EmptyView()
      }
      HStack(spacing: 12) {
        Text(language.text(query.toEnglish ? "Chinese → English" : "English → Chinese"))
        if case .translated(_, let provider) = state {
          Text(provider)
        } else if state == .ready {
          Text("Google")
        }
        Spacer()
        if state == .loading {
          ProgressView().controlSize(.small)
          Text(language.text("Translating…"))
        } else {
          if let url = query.baiduURL {
            Link(language.text("Open in Baidu"), destination: url)
              .help(language.text("Send the original text to Baidu in your browser"))
          }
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
