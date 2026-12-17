import AppKit
import CoreServices
import LauncherCore

@MainActor
final class ApplicationMonitor {
  private var stream: FSEventStreamRef?
  private var pending: Task<Void, Never>?
  private var scan: Task<Void, Never>?
  private var needsRescan = false
  private var lastScan = Date.distantPast
  var onApplications: (([Application]) -> Void)?
  var onRunningPaths: ((Set<String>) -> Void)?

  private let roots: [URL]
  var importedURLs: [URL] = [] {
    didSet {
      if oldValue != importedURLs { refresh() }
    }
  }

  init(roots: [URL] = Application.roots) {
    self.roots = roots
    let center = NSWorkspace.shared.notificationCenter
    for name in [
      NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
    ] {
      center.addObserver(self, selector: #selector(runningChanged), name: name, object: nil)
    }
    var context = FSEventStreamContext(
      version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
      retain: nil, release: nil, copyDescription: nil)
    stream = FSEventStreamCreate(
      nil,
      { _, pointer, _, _, _, _ in
        guard let pointer else { return }
        MainActor.assumeIsolated {
          Unmanaged<ApplicationMonitor>.fromOpaque(pointer).takeUnretainedValue().scheduleScan()
        }
      }, &context, roots.map(\.path) as CFArray,
      FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
      0.25, FSEventStreamCreateFlags(kFSEventStreamCreateFlagNoDefer))
    if let stream {
      FSEventStreamSetDispatchQueue(stream, .main)
      if FSEventStreamStart(stream) { return }
      FSEventStreamInvalidate(stream)
      FSEventStreamRelease(stream)
      self.stream = nil
    }
    NSLog("Application directory monitoring unavailable. Refreshing when DewSpace opens.")
  }

  isolated deinit {
    NSWorkspace.shared.notificationCenter.removeObserver(self)
    if let stream {
      FSEventStreamStop(stream)
      FSEventStreamInvalidate(stream)
      FSEventStreamRelease(stream)
    }
  }

  private var runningURLs: [URL] {
    NSWorkspace.shared.runningApplications.compactMap {
      $0.activationPolicy == .regular ? $0.bundleURL?.resolvingSymlinksInPath() : nil
    }
  }

  @objc private func runningChanged() {
    onRunningPaths?(Set(runningURLs.map(\.path)))
    scheduleScan()
  }

  func refreshIfNeeded() {
    onRunningPaths?(Set(runningURLs.map(\.path)))
    if stream == nil || Date().timeIntervalSince(lastScan) > 60 { refresh() }
  }

  private func scheduleScan() {
    pending?.cancel()
    pending = Task { [weak self] in
      do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
      self?.refresh()
    }
  }

  private func refresh() {
    guard scan == nil else {
      needsRescan = true
      return
    }
    lastScan = Date()
    let extra = runningURLs + importedURLs
    let roots = self.roots
    scan = Task {
      let apps = await Task.detached(priority: .utility) {
        Application.installed(roots: roots, extraURLs: extra)
      }.value
      onApplications?(apps)
      scan = nil
      if needsRescan {
        needsRescan = false
        refresh()
      }
    }
  }
}
