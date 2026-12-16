import Foundation
import Testing

@testable import DewSpace

@MainActor @Test func liveApplicationChanges() async throws {
  let files = FileManager.default
  let root = files.temporaryDirectory.appending(path: UUID().uuidString).resolvingSymlinksInPath()
  try files.createDirectory(at: root, withIntermediateDirectories: true)
  defer { try? files.removeItem(at: root) }
  let monitor = ApplicationMonitor(roots: [root])
  var paths: [String]?
  monitor.onApplications = { apps in
    paths = apps.map(\.url.path).filter { $0.hasPrefix(root.path + "/") }
  }
  func waitFor(_ expected: [String]) async throws {
    for _ in 0..<80 {
      if paths == expected { return }
      try await Task.sleep(for: .milliseconds(50))
    }
    #expect(paths == expected)
  }
  monitor.refreshIfNeeded()
  try await waitFor([])
  let app = root.appending(path: "Example.app")
  let binary = app.appending(path: "Contents/MacOS/Example")
  try files.createDirectory(
    at: binary.deletingLastPathComponent(), withIntermediateDirectories: true)
  #expect(
    files.createFile(atPath: binary.path, contents: Data(), attributes: [.posixPermissions: 0o755]))
  let plist = try PropertyListSerialization.data(
    fromPropertyList: ["CFBundleExecutable": "Example", "CFBundlePackageType": "APPL"],
    format: .xml, options: 0)
  try plist.write(to: app.appending(path: "Contents/Info.plist"))
  try await waitFor([app.path])
  let moved = root.appending(path: "Tools/Example.app")
  try files.createDirectory(
    at: moved.deletingLastPathComponent(), withIntermediateDirectories: true)
  try files.moveItem(at: app, to: moved)
  try await waitFor([moved.path])
  try files.removeItem(at: moved)
  try await waitFor([])
}
