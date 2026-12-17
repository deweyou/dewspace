import Foundation
import LauncherCore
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

@MainActor @Test func importsRefreshPersistAndDeduplicateOutsideSearchRoots() async throws {
  let files = FileManager.default
  let root = files.temporaryDirectory.appending(path: UUID().uuidString).resolvingSymlinksInPath()
  try files.createDirectory(at: root, withIntermediateDirectories: true)
  defer { try? files.removeItem(at: root) }
  let suite = UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  let prefs = SearchPreferences(defaults: defaults)
  let monitor = ApplicationMonitor(roots: [root])
  var seen: [Application] = []
  monitor.onApplications = { seen = $0 }
  prefs.onImportsChanged = { monitor.importedURLs = $0 }
  let folder = root.appending(path: ".outside")
  try files.createDirectory(at: folder, withIntermediateDirectories: true)
  let app = folder.appending(path: "Independent.app")
  let binary = app.appending(path: "Contents/MacOS/Independent")
  try files.createDirectory(
    at: binary.deletingLastPathComponent(), withIntermediateDirectories: true)
  #expect(prefs.addApplication(at: app) == nil)
  #expect(
    files.createFile(atPath: binary.path, contents: Data(), attributes: [.posixPermissions: 0o755]))
  let plist = try PropertyListSerialization.data(
    fromPropertyList: ["CFBundleExecutable": "Independent", "CFBundlePackageType": "APPL"],
    format: .xml, options: 0)
  try plist.write(to: app.appending(path: "Contents/Info.plist"))
  let imported = try #require(prefs.addApplication(at: app))
  let link = folder.appending(path: "Shortcut.app")
  try files.createSymbolicLink(at: link, withDestinationURL: app)
  _ = prefs.addApplication(at: link)
  let restored = SearchPreferences(defaults: defaults)
  #expect(restored.importedURLs.map(\.path) == [app.path])
  #expect(
    Application.installed(roots: [folder], extraURLs: restored.importedURLs).filter {
      $0.url.path == app.path
    }.count == 1)
  for _ in 0..<80 where !seen.contains(where: { $0.id == imported.id }) {
    try await Task.sleep(for: .milliseconds(50))
  }
  #expect(prefs.search("Independent", in: seen).first?.url.path == app.path)
  prefs.removeImport(at: imported.url)
  for _ in 0..<80 where seen.contains(where: { $0.id == imported.id }) {
    try await Task.sleep(for: .milliseconds(50))
  }
  #expect(!seen.contains { $0.id == imported.id })
  #expect(SearchPreferences(defaults: defaults).importedURLs.isEmpty)
  #expect(files.fileExists(atPath: binary.path))
}
