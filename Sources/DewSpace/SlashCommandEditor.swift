import SwiftUI

struct SlashCommandEditor: View {
  let language: AppLanguage
  @State private var saved: SlashNames
  @State private var baseline: SlashNames
  @State private var fields: [SlashCommand: String]

  init(language: AppLanguage) {
    self.language = language
    let original = SlashNames.load()
    _saved = State(initialValue: original)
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
    let changed = fields != saved.fields || baseline != saved
    Form {
      Section {
        ForEach(SlashCommand.allCases, id: \.self) { command in
          HStack {
            Text(command.title(in: language))
            Spacer()
            TextField(
              command.title(in: language),
              text: Binding(get: { fields[command] ?? "" }, set: { fields[command] = $0 })
            )
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .autocorrectionDisabled()
            .frame(width: 265)
          }
        }
      } header: {
        Text("Slash Commands")
      } footer: {
        if case .failure(let error) = result {
          Text(message(for: error)).foregroundStyle(.red)
        } else {
          Text("Separate names with commas. Removed names stop working after you save.")
        }
      }
      HStack {
        Button("Restore Defaults") {
          baseline = SlashNames()
          fields = baseline.fields
        }
        Spacer()
        Button("Undo Changes") {
          baseline = saved
          fields = saved.fields
        }
        .disabled(!changed)
        Button("Save") {
          guard let validated else { return }
          validated.save()
          saved = validated
          baseline = validated
          fields = validated.fields
        }
        .keyboardShortcut(.defaultAction)
        .disabled(!changed || validated == nil)
      }
    }
  }
}
