import Foundation

enum OnlineSpeech {
  case google, youdao

  private static let session: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.httpCookieStorage = nil
    configuration.urlCache = nil
    configuration.timeoutIntervalForResource = 1.5
    return URLSession(configuration: configuration)
  }()

  func request(_ text: String, language: String) throws -> URLRequest {
    var url = URLComponents()
    url.scheme = "https"
    switch self {
    case .google:
      url.host = "translate.google.com"
      url.path = "/translate_tts"
      url.queryItems = [
        .init(name: "ie", value: "UTF-8"), .init(name: "client", value: "gtx"),
        .init(name: "tl", value: language), .init(name: "q", value: text),
      ]
    case .youdao:
      guard
        let code = [
          "zh-CN": "zh", "en-US": "en", "ja-JP": "ja", "ko-KR": "ko",
          "fr-FR": "fr", "de-DE": "de", "es-ES": "es", "ru-RU": "ru",
        ][language]
      else { throw URLError(.unsupportedURL) }
      url.host = "dict.youdao.com"
      url.path = "/dictvoice"
      url.queryItems = [
        .init(name: "audio", value: text),
        .init(name: "le", value: code),
      ]
      if language == "en-US" && !text.contains(where: \.isWhitespace) {
        url.queryItems?.append(.init(name: "type", value: "2"))
      }
    }
    url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
    guard let endpoint = url.url else { throw URLError(.badURL) }
    return URLRequest(url: endpoint)
  }

  static func download(_ request: URLRequest) async throws -> Data {
    let (audio, response) = try await session.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200,
      response.mimeType?.hasPrefix("audio/") == true, !audio.isEmpty
    else { throw URLError(.badServerResponse) }
    return audio
  }

  @MainActor static func speak(
    _ text: String, language: String,
    load: (URLRequest) async throws -> Data = download,
    play: (Data) async -> Bool,
    system: () -> Void
  ) async {
    // Keep long passages in one voice without risking a truncated remote recording.
    if text.utf16.count <= 200 {
      for provider in [OnlineSpeech.google, .youdao] {
        guard !Task.isCancelled else { return }
        do {
          let audio = try await load(provider.request(text, language: language))
          guard !Task.isCancelled else { return }
          if await play(audio) { return }
        } catch let error as URLError where error.code == .notConnectedToInternet {
          break
        } catch {
          continue
        }
      }
    }
    if !Task.isCancelled { system() }
  }
}
