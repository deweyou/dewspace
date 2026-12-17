import AVFoundation
import SwiftUI

enum SpeechPart {
  case original, translation

  func language(for query: TranslationQuery) -> String {
    (self == .original ? query.source : query.target).voiceCode
  }

  var shortcut: String { self == .original ? "⌘S" : "⇧⌘S" }
}

@MainActor @Observable final class TranslationSpeech: NSObject, AVSpeechSynthesizerDelegate,
  AVAudioPlayerDelegate
{
  private var playback: Task<Void, Never>?
  private var player: AVAudioPlayer?
  private var completion: CheckedContinuation<Bool, Never>?
  private(set) var playing: SpeechPart?
  private var active: AVSpeechUtterance?
  @ObservationIgnored private lazy var synthesizer: AVSpeechSynthesizer = {
    let synthesizer = AVSpeechSynthesizer()
    synthesizer.delegate = self
    return synthesizer
  }()

  static func utterance(_ text: String, language: String) -> AVSpeechUtterance? {
    let utterance = AVSpeechUtterance(string: text)
    let voices = AVSpeechSynthesisVoice.speechVoices().filter {
      $0.language == language && $0.quality != .default
        && !$0.voiceTraits.contains(.isPersonalVoice)
    }
    utterance.voice =
      voices.max { $0.quality.rawValue < $1.quality.rawValue }
      ?? AVSpeechSynthesisVoice(language: language)
    return utterance.voice == nil ? nil : utterance
  }

  func toggle(_ part: SpeechPart, query: TranslationQuery, output: String?) {
    guard let text = part == .original ? query.text : output, !text.isEmpty else { return }
    let same = playing == part
    stop()
    guard !same else { return }
    playing = part
    let language = part.language(for: query)
    playback = Task { [weak self] in
      await OnlineSpeech.speak(text, language: language) { audio in
        await self?.play(audio) ?? false
      } system: {
        guard let utterance = Self.utterance(text, language: language) else { return }
        self?.active = utterance
        self?.synthesizer.speak(utterance)
      }
      guard !Task.isCancelled, let self else { return }
      playback = nil
      if active == nil { playing = nil }
    }
  }

  private func play(_ audio: Data) async -> Bool {
    guard let player = try? AVAudioPlayer(data: audio), player.duration > 0 else { return false }
    player.delegate = self
    guard player.play() else { return false }
    self.player = player
    return await withCheckedContinuation { completion = $0 }
  }

  func stop() {
    playback?.cancel()
    playback = nil
    playing = nil
    player?.stop()
    finishAudio(false)
    if active != nil {
      active = nil
      synthesizer.stopSpeaking(at: .immediate)
    }
  }

  private func finishAudio(_ success: Bool) {
    player = nil
    completion?.resume(returning: success)
    completion = nil
  }

  nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    audioEnded(ObjectIdentifier(player), success: flag)
  }

  nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
    audioEnded(ObjectIdentifier(player), success: false)
  }

  private nonisolated func audioEnded(_ id: ObjectIdentifier, success: Bool) {
    Task { @MainActor [weak self] in
      guard let self, let player, ObjectIdentifier(player) == id else { return }
      finishAudio(success)
    }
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
