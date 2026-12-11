import ExoticCore
import SwiftUI

struct CreateEnvironmentSheet: View {
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var architecture: WindowsArchitecture = .win64
    @State private var backend: GraphicsBackend = .auto
    @State private var isCreating = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Create Environment")
                .font(.title3.weight(.semibold))
                .foregroundStyle(ExoticTheme.textPrimary)

            Form {
                TextField("Name", text: $name, prompt: Text("e.g. DirectX 12 Games"))

                Picker("Architecture", selection: $architecture) {
                    ForEach(WindowsArchitecture.allCases) { arch in
                        Text(arch.displayName).tag(arch)
                    }
                }

                Picker("Default Graphics Backend", selection: $backend) {
                    ForEach(GraphicsBackend.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
            }
            .formStyle(.grouped)

            Text("Environments are stored as isolated prefixes in \(appState.preferences.defaultEnvironmentsDirectory).")
                .font(.caption)
                .foregroundStyle(ExoticTheme.textMuted)

            HStack {
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Create Environment") {
                    isCreating = true
                    Task {
                        await appState.createEnvironment(
                            name: name,
                            architecture: architecture,
                            backend: backend
                        )
                        isCreating = false
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(ExoticTheme.accent)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isCreating)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}
