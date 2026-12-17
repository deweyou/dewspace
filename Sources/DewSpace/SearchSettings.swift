import LauncherCore
import SwiftUI
import UniformTypeIdentifiers

struct SearchSettings: View {
  let apps: [Application]
  let preferences: SearchPreferences
  let language: AppLanguage
  @Binding var query: String
  @State private var importing = false
  @State private var importError: String?

  var body: some View {
    let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    let matches = term.isEmpty ? apps : preferences.search(term, in: apps)
    let imports = Set(preferences.importedURLs.map(\.path))
    let available = Set(apps.map(\.url.path))
    let missing = preferences.importedURLs.filter {
      !available.contains($0.path)
        && (term.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(term))
    }
    let added = matches.filter { imports.contains($0.url.path) }
    let other = matches.filter { !imports.contains($0.url.path) }
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        SettingsSearchField(prompt: "Search apps or aliases", query: $query)
        AddApplicationButton(label: language.text("Add app")) { importing = true }
          .frame(width: SettingsSearchField.height, height: SettingsSearchField.height)
          .background(
            Color.accentColor, in: RoundedRectangle(cornerRadius: SettingsSearchField.cornerRadius))
      }
      if matches.isEmpty && missing.isEmpty {
        ContentUnavailableView("No apps found", systemImage: "magnifyingglass")
      } else {
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 12) {
            if !missing.isEmpty {
              Text("Unavailable").font(.headline).padding(.leading, 10)
              ForEach(missing, id: \.path) { url in
                HStack {
                  Text(verbatim: url.lastPathComponent).lineLimit(1).help(url.path)
                  Spacer()
                  Button("Remove import") { preferences.removeImport(at: url) }
                }.padding(.horizontal, 10)
              }
            }
            if !added.isEmpty {
              appSection("Imported apps", apps: added, imported: true)
            }
            if !other.isEmpty {
              appSection("Applications", apps: other, imported: false)
            }
          }
        }
        .id(query)
      }
    }
    .padding(20)
    .fileImporter(
      isPresented: $importing, allowedContentTypes: [.applicationBundle],
      allowsMultipleSelection: true
    ) { result in
      do {
        let urls = try result.get()
        var invalid: [String] = []
        for url in urls {
          if preferences.addApplication(at: url) == nil { invalid.append(url.lastPathComponent) }
        }
        query = ""
        if !invalid.isEmpty { importError = invalid.joined(separator: "\n") }
      } catch {
        importError = error.localizedDescription
      }
    }
    .alert(
      "Couldn’t add app",
      isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })
    ) {
      Button("OK") { importError = nil }
    } message: {
      Text(verbatim: importError ?? "")
    }
  }

  private func appSection(_ title: LocalizedStringKey, apps: [Application], imported: Bool)
    -> some View
  {
    Section {
      LazyVStack(spacing: 0) {
        ForEach(apps) { app in
          AliasSettingsRow(
            title: app.name, icon: Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path)),
            aliases: preferences.aliases(for: app), language: language, path: app.url.path,
            removeImport: imported ? { preferences.removeImport(at: app.url) } : nil
          ) { values in
            let nonempty = values.filter {
              !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            guard SearchPreferences.normalizedAliases(nonempty).count == nonempty.count else {
              throw AliasError.duplicate
            }
            return { preferences.setAliases(values, for: app) }
          }
          if app.id != apps.last?.id { Divider().padding(.leading, 44) }
        }
      }
      .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
    } header: {
      Text(title).font(.headline).padding(.leading, 10)
    }
  }
}

// Use the native button for both the tooltip and the cursor over its entire hit area.
private struct AddApplicationButton: NSViewRepresentable {
  let label: String
  let action: () -> Void

  final class Button: NSButton {
    var onPress: (() -> Void)?
    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsets() }

    @objc func addApplication() { onPress?() }

    override func resetCursorRects() {
      addCursorRect(bounds, cursor: .pointingHand)
    }
  }

  func makeNSView(context: Context) -> Button {
    let button = Button(frame: .zero)
    button.isBordered = false
    button.imagePosition = .imageOnly
    button.image = NSImage(systemSymbolName: "plus", accessibilityDescription: nil)?
      .withSymbolConfiguration(.init(pointSize: 16, weight: .semibold))
    button.contentTintColor = .white
    button.target = button
    button.action = #selector(Button.addApplication)
    return button
  }

  func updateNSView(_ button: Button, context: Context) {
    button.onPress = action
    button.toolTip = label
    button.setAccessibilityLabel(label)
  }
}
