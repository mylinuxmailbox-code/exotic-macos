import SwiftUI
import UniformTypeIdentifiers

struct AddGameSheet: View {
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var selectedExecutableURL: URL?
    @State private var selectedEnvironmentID: UUID?
    @State private var isPickingFile = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Add Windows Game")
                .font(.title3.weight(.semibold))
                .foregroundStyle(ExoticTheme.textPrimary)

            Form {
                TextField("Game Title", text: $title, prompt: Text("e.g. Hades II"))

                LabeledContent("Executable (.exe)") {
                    HStack {
                        Text(selectedExecutableURL?.lastPathComponent ?? "Not selected")
                            .foregroundStyle(selectedExecutableURL == nil ? ExoticTheme.textMuted : ExoticTheme.textPrimary)
                            .lineLimit(1)
                        Button("Choose…") {
                            isPickingFile = true
                        }
                    }
                }

                Picker("Environment", selection: $selectedEnvironmentID) {
                    Text("Unassigned").tag(UUID?.none)
                    ForEach(appState.environments) { env in
                        Text("\(env.name) (\(env.architecture.rawValue))").tag(UUID?.some(env.id))
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Add to Library") {
                    guard let url = selectedExecutableURL else { return }
                    let finalTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? url.deletingPathExtension().lastPathComponent
                        : title
                    appState.addGame(
                        title: finalTitle,
                        executableURL: url,
                        environmentID: selectedEnvironmentID
                    )
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(ExoticTheme.accent)
                .disabled(selectedExecutableURL == nil)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 480)
        .onAppear {
            selectedEnvironmentID = appState.environments.first?.id
        }
        .fileImporter(
            isPresented: $isPickingFile,
            allowedContentTypes: [.exe, .item]
        ) { result in
            if case .success(let url) = result {
                selectedExecutableURL = url
                if title.isEmpty {
                    title = url.deletingPathExtension().lastPathComponent
                }
            }
        }
    }
}
