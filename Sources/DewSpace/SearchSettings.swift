import LauncherCore
import SwiftUI

struct SearchSettings: View {
  let apps: [Application]
  let preferences: SearchPreferences
  @Binding var query: String

  private var results: [Application] {
    query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      ? apps : preferences.search(query, in: apps)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField("Search apps or aliases", text: $query)
          .textFieldStyle(.plain)
          .autocorrectionDisabled()
        if !query.isEmpty {
          Button {
            query = ""
          } label: {
            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Clear search")
        }
      }
      .padding(10)
      .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
      Text("App aliases").font(.headline).padding(.leading, 10)
      let matches = results
      if matches.isEmpty {
        ContentUnavailableView("No apps found", systemImage: "magnifyingglass")
      } else {
        ScrollView {
          LazyVStack(spacing: 0) {
            ForEach(matches) { app in
              AliasRow(app: app, preferences: preferences)
              if app.id != matches.last?.id { Divider().padding(.leading, 46) }
            }
          }
          .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
        }
        .id(query)
      }
      Text("Separate aliases with commas").font(.callout).foregroundStyle(.secondary)
        .padding(.leading, 10)
    }
    .padding(20)
  }
}

private struct AliasRow: View {
  let app: Application
  let preferences: SearchPreferences
  @State private var draft: String?
  @FocusState private var focused: Bool

  var body: some View {
    HStack(spacing: 10) {
      Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
        .resizable().frame(width: 24, height: 24)
      Text(verbatim: app.name).lineLimit(1).help(app.url.path)
      Spacer()
      TextField(
        app.name,
        text: Binding(
          get: { draft ?? preferences.aliases(for: app).joined(separator: ", ") },
          set: {
            draft = $0
            preferences.setAliases($0, for: app)
          }
        ), prompt: Text("Add alias")
      )
      .focused($focused)
      .onChange(of: focused) { if !focused { draft = nil } }
      .labelsHidden().textFieldStyle(.plain).multilineTextAlignment(.trailing)
      .autocorrectionDisabled().frame(width: 210)
    }
    .padding(10)
  }
}
