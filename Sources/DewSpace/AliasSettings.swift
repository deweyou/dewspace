import AppKit
import SwiftUI

struct SettingsSearchField: View {
  static let height: CGFloat = 36
  static let cornerRadius: CGFloat = 10

  let prompt: LocalizedStringKey
  @Binding var query: String

  var body: some View {
    HStack {
      Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
      TextField(prompt, text: $query)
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
    .padding(.horizontal, 10)
    .frame(height: Self.height)
    .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: Self.cornerRadius))
  }
}

struct AliasSettingsRow: View {
  let title: String
  let icon: Image
  let aliases: [String]
  let language: AppLanguage
  var path: String?
  var defaults: [String]?
  var removeImport: (() -> Void)?
  let prepare: ([String]) throws -> () -> Void
  @State private var editing = false

  var body: some View {
    HStack(spacing: 10) {
      icon.resizable().scaledToFit().frame(width: 24, height: 24)
      Text(verbatim: title).lineLimit(1).help(path ?? title)
      Spacer(minLength: 4)
      if !aliases.isEmpty {
        Text(verbatim: aliases.joined(separator: " · "))
          .foregroundStyle(.secondary).lineLimit(1)
          .frame(maxWidth: 198, alignment: .trailing)
          .help(aliases.joined(separator: "\n"))
      }
      Button {
        editing = true
      } label: {
        Image(systemName: "slider.horizontal.3")
          .frame(width: 26, height: 24).contentShape(Rectangle())
      }
      .buttonStyle(.borderless)
      .help("Edit settings")
      .accessibilityLabel(String(format: language.text("Settings for %@"), title))
      .popover(isPresented: $editing, arrowEdge: .trailing) {
        AliasEditor(row: self, original: aliases)
          .environment(\.locale, Locale(identifier: language.rawValue))
      }
    }
    .padding(.horizontal, 10).padding(.vertical, 9)
  }
}

enum AliasError: Error { case duplicate }

private struct AliasField: Identifiable {
  let id = UUID()
  var text: String
}

private struct AliasEditor: View {
  let row: AliasSettingsRow
  @State private var fields: [AliasField]
  @FocusState private var focus: UUID?
  @Environment(\.dismiss) private var dismiss

  init(row: AliasSettingsRow, original: [String]) {
    self.row = row
    _fields = State(initialValue: (original.isEmpty ? [""] : original).map { AliasField(text: $0) })
  }

  private func message(_ error: Error) -> String {
    switch error {
    case AliasError.duplicate:
      row.language.text("Each alias must be unique.")
    case SlashNames.ValidationError.missing:
      row.language.text("Each action needs at least one name.")
    case SlashNames.ValidationError.duplicate(let name):
      String(format: row.language.text("“%@” is already in use."), name)
    default:
      row.language.text("Use letters, numbers, hyphens or underscores.")
    }
  }

  var body: some View {
    let result = Result { try row.prepare(fields.map(\.text)) }
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 10) {
        row.icon.resizable().scaledToFit().frame(width: 32, height: 32)
        VStack(alignment: .leading, spacing: 3) {
          Text(verbatim: row.title).font(.headline).lineLimit(1)
          if let path = row.path {
            Text(verbatim: path).font(.caption).foregroundStyle(.secondary)
              .lineLimit(1).truncationMode(.middle).help(path)
          }
        }
      }
      Divider()
      Text("Aliases").fontWeight(.medium)
      ScrollViewReader { reader in
        ScrollView {
          VStack(spacing: 6) {
            ForEach($fields) { $field in
              HStack {
                TextField("Alias", text: $field.text)
                  .textFieldStyle(.roundedBorder).autocorrectionDisabled()
                  .focused($focus, equals: field.id)
                Button {
                  if fields.count == 1 {
                    field.text = ""
                  } else {
                    let id = field.id
                    fields.removeAll { $0.id == id }
                  }
                } label: {
                  Image(systemName: "minus.circle")
                }
                .buttonStyle(.borderless).help("Remove alias").accessibilityLabel("Remove alias")
              }
              .frame(height: 28).id(field.id)
            }
          }
          .padding(4)
        }
        .frame(height: CGFloat(min(fields.count, 5)) * 34 + 2)
        .onChange(of: focus) { if let focus { reader.scrollTo(focus) } }
      }
      HStack {
        Button {
          let field = AliasField(text: "")
          fields.append(field)
          focus = field.id
        } label: {
          Label("Add alias", systemImage: "plus")
        }
        .buttonStyle(.link)
        Spacer()
        if let defaults = row.defaults {
          Button("Restore Defaults") {
            fields = defaults.map { AliasField(text: $0) }
          }.buttonStyle(.borderless)
        }
      }
      if case .failure(let error) = result {
        Text(message(error)).font(.callout).foregroundStyle(.red)
      }
      Divider()
      HStack {
        if let remove = row.removeImport {
          Button("Remove import") {
            dismiss()
            remove()
          }
          .buttonStyle(.borderless)
          .help("Keep the app on disk.")
        }
        Spacer()
        Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
        Button("Save") {
          guard case .success(let save) = result else { return }
          dismiss()
          save()
        }
        .keyboardShortcut(.defaultAction)
        .disabled((try? result.get()) == nil)
      }
    }
    .padding(16)
    .frame(width: 340)
    .onAppear { focus = fields.first?.id }
    .background(PopoverEditingShortcuts())
  }
}

// A popover uses a separate window, bypassing Settings.performKeyEquivalent.
private struct PopoverEditingShortcuts: NSViewRepresentable {
  final class Anchor: NSView {
    private var monitor: Any?

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if let monitor { NSEvent.removeMonitor(monitor) }
      monitor = nil
      guard let window else { return }
      monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak window] event in
        guard let window, event.window === window else { return event }
        return Settings.handleEditingShortcut(event, in: window) ? nil : event
      }
    }
  }

  func makeNSView(context: Context) -> Anchor { Anchor() }
  func updateNSView(_ nsView: Anchor, context: Context) {}
}
