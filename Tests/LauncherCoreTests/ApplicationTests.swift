import Foundation
import Testing

@testable import LauncherCore

@Test func searchRanksAndMatchesLocalizedNames() {
  let apps = ["Intercom", "Terminal", "Ter", "Google Chrome"].map {
    Application(url: URL(filePath: "/\($0).app"), name: $0 == "Terminal" ? "终端" : $0)
  }
  #expect(Application.search(" TER ", in: apps).map(\.name) == ["Ter", "终端", "Intercom"])
  #expect(Application.search("终", in: apps).first?.name == "终端")
  #expect(Application.search("googlech", in: apps).first?.name == "Google Chrome")
  #expect(Application.search("  ", in: apps).isEmpty)
  #expect(Application.search("xyz", in: apps).isEmpty)
}

@Test func systemUtilitiesAreIndexedOnce() {
  let system = URL(filePath: "/System/Applications")
  let apps = Application.scan([system, system])
  #expect(apps.filter { $0.url.lastPathComponent == "Terminal.app" }.count == 1)
  #expect(apps.allSatisfy { $0.url.pathExtension == "app" && !$0.url.path.contains(".app/") })
}
