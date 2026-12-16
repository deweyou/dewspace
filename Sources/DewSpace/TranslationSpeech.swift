import AVFoundation
import SwiftUI

enum SpeechPart {
  case original, translation

  func language(for query: TranslationQuery) -> String {
    let chinese = self == .original ? query.toEnglish : !query.toEnglish
    return chinese ? "zh-CN" : "en-US"
  }

  var shortcut: String { self == .original ? "⌘S" : "⇧⌘S" }
}

@MainActor @Observable final class TranslationSpeech: NSObject, AVSpeechSynthesizerDelegate {
  private(set) var playing: SpeechPart?
  private var active: AVSpeechUtterance?
  @ObservationIgnored private lazy var synthesizer: AVSpeechSynthesizer = {
    let synthesizer = AVSpeechSynthesizer()
    synthesizer.delegate = self
    return synthesizer
  }()

  static func utterance(_ text: String, language: String) -> AVSpeechUtterance {
    let utterance = AVSpeechUtterance(string: text)
    let voices = AVSpeechSynthesisVoice.speechVoices().filter {
      $0.language == language && $0.quality != .default
        && !$0.voiceTraits.contains(.isPersonalVoice)
    }
    utterance.voice =
      voices.max { $0.quality.rawValue < $1.quality.rawValue }
      ?? AVSpeechSynthesisVoice(language: language)
    return utterance
  }

  func toggle(_ part: SpeechPart, query: TranslationQuery, output: String?) {
    guard let text = part == .original ? query.text : output, !text.isEmpty else { return }
    let same = playing == part
    stop()
    guard !same else { return }
    let utterance = Self.utterance(text, language: part.language(for: query))
    active = utterance
    playing = part
    synthesizer.speak(utterance)
  }

  func stop() {
    guard active != nil else { return }
    active = nil
    playing = nil
    synthesizer.stopSpeaking(at: .immediate)
  }

  nonisolated func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance
  ) {
    finished(ObjectIdentifier(utterance))
  }

  nonisolated func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance
  ) {
    finished(ObjectIdentifier(utterance))
  }

  private nonisolated func finished(_ id: ObjectIdentifier) {
    Task { @MainActor [weak self] in
      // A cancelled utterance can finish after the other button has started playback.
      guard let self, let active, ObjectIdentifier(active) == id else { return }
      self.active = nil
      playing = nil
    }
  }
}

struct SpeechButton: View {
  let speech: TranslationSpeech
  let part: SpeechPart
  let language: AppLanguage
  let toggle: () -> Void

  var body: some View {
    let playing = speech.playing == part
    let action = part == .original ? "Read original aloud" : "Read translation aloud"
    let title = language.text(playing ? "Stop reading" : action)
    Button(action: toggle) {
      Image(systemName: playing ? "waveform" : "speaker.wave.2")
        .symbolEffect(.variableColor.iterative, isActive: playing)
        .font(.system(size: 16, weight: .medium))
        .foregroundStyle(playing ? Color.accentColor : Color.secondary)
        .frame(width: 32, height: 32)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .focusable(false)
    .accessibilityLabel(title)
    .help("\(title)  \(part.shortcut)")
  }
}
