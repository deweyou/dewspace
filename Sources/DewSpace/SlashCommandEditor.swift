import SwiftUI

struct SlashCommandEditor: View {
  let language: AppLanguage
  @State private var names = SlashNames.load()
  @State private var query = ""
  @State private var confirmingReset = false

  private var matches: [SlashCommand] {
    let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return SlashCommand.allCases.filter { command in
      term.isEmpty || command.title(in: language).localizedCaseInsensitiveContains(term)
        || names[command].contains { $0.localizedCaseInsensitiveContains(term) }
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      SettingsSearchField(prompt: "Search actions or aliases", query: $query)
      Text("Slash Commands").font(.headline).padding(.leading, 10)
      let commands = matches
      if commands.isEmpty {
        ContentUnavailableView("No commands found", systemImage: "magnifyingglass")
      } else {
        VStack(spacing: 0) {
          ForEach(commands, id: \.self) { command in
            AliasSettingsRow(
              title: command.title(in: language), icon: Image(systemName: command.symbol),
              aliases: names[command], language: language
            ) {
              CommandAliasEditor(command: command, language: language, names: $names)
            }
            if command != commands.last { Divider().padding(.leading, 44) }
          }
        }
        .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
        Spacer(minLength: 0)
      }
      HStack {
        Spacer()
        Button("Restore All Defaults") { confirmingReset = true }
          .disabled(names == SlashNames())
          .alert("Restore all command names?", isPresented: $confirmingReset) {
            Button("Cancel", role: .cancel) {}
            Button("Restore Defaults", role: .destructive) {
              names = SlashNames()
              names.save()
              query = ""
            }
          }
      }
    }
    .padding(20)
  }
}
