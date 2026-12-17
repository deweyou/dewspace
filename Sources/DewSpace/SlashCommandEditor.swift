import SwiftUI

struct SlashCommandEditor: View {
  @Environment(\.dismiss) private var dismiss
  @State private var fields: [SlashCommand: String]
  @State private var baseline: SlashNames
  @State private var editingMonitor: Any?
  private let language: AppLanguage

  init(language: AppLanguage, original: SlashNames) {
    self.language = language
    _baseline = State(initialValue: original)
    _fields = State(initialValue: original.fields)
  }

  private func message(for error: Error) -> String {
    switch error {
    case SlashNames.ValidationError.missing:
      language.text("Each action needs at least one name.")
    case SlashNames.ValidationError.duplicate(let name):
      String(format: language.text("“%@” is already in use."), name)
    default:
      language.text("Use letters, numbers, hyphens or underscores.")
    }
  }

  var body: some View {
    let result = Result { try baseline.editing(fields) }
    let validated = try? result.get()
    VStack(alignment: .leading, spacing: 16) {
      Text("Slash Commands").font(.headline)
      Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
        ForEach(SlashCommand.allCases, id: \.self) { command in
          GridRow {
            Text(command.title(in: language))
            TextField(
              command.title(in: language),
              text: Binding(get: { fields[command] ?? "" }, set: { fields[command] = $0 })
            )
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .autocorrectionDisabled()
          }
        }
      }
      Group {
        if case .failure(let error) = result {
          Text(message(for: error)).foregroundStyle(.red)
        } else {
          Text("Separate names with commas. The leading / is optional.").foregroundStyle(.secondary)
        }
      }
      .font(.callout)
      HStack {
        Button("Restore Defaults") {
          baseline = SlashNames()
          fields = baseline.fields
        }
        Spacer()
        Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
        Button("Save") {
          guard let validated else { return }
          validated.save()
          dismiss()
        }
        .keyboardShortcut(.defaultAction)
        .disabled(validated == nil)
      }
    }
    .padding(20)
    .frame(width: 408)
    // A sheet has its own window and bypasses Settings.performKeyEquivalent.
    .onAppear {
      editingMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
        guard let window = event.window, window.sheetParent is Settings else { return event }
        return Settings.handleEditingShortcut(event, in: window) ? nil : event
      }
    }
    .onDisappear {
      if let editingMonitor { NSEvent.removeMonitor(editingMonitor) }
      editingMonitor = nil
    }
  }
}
