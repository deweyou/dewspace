import Foundation
import Testing

@testable import LauncherCore

@Test func systemSafariIsSearchable() {
  let apps = Application.installed()
  #expect(
    Application.search("safari", in: apps).contains { $0.url.lastPathComponent == "Safari.app" })
}

@Test func linksAreDeduplicatedAndHiddenBackupsSkipped() throws {
  let files = FileManager.default
  let root = files.temporaryDirectory.appending(path: UUID().uuidString)
  let hidden = root.appending(path: ".backups")
  try files.createDirectory(at: hidden, withIntermediateDirectories: true)
  defer { try? files.removeItem(at: root) }
  let terminal = URL(filePath: "/System/Applications/Utilities/Terminal.app")
  try files.createSymbolicLink(at: root.appending(path: "Shell.app"), withDestinationURL: terminal)
  try files.createSymbolicLink(
    at: hidden.appending(path: "Copy.app"),
    withDestinationURL: URL(filePath: "/System/Applications/Calculator.app"))
  #expect(Application.scan([root], extraURLs: [terminal]).count == 1)
  #expect(Application.scan([root]).first?.url.path == terminal.path)
}
