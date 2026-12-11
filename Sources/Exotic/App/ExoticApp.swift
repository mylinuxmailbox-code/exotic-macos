import ExoticCore
import SwiftUI
import AppKit

@main
struct ExoticApp: App {
    @State private var appState = AppState()

    init() {
        NSApplication.shared.applicationIconImage = ExoticMarkView.makeAppIconImage(size: 512)
    }

    var body: some Scene {
        WindowGroup("Exotic") {
            MainShellView(appState: appState)
                .preferredColorScheme(.dark)
                .frame(minWidth: 1020, minHeight: 680)
                .task {
                    await appState.bootstrap()
                }
        }
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1280, height: 820)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Add Game…") {
                    appState.isShowingAddGameSheet = true
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("New Environment…") {
                    appState.isShowingCreateEnvironmentSheet = true
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            }

            CommandMenu("Navigate") {
                ForEach(Array(NavigationSection.allCases.enumerated()), id: \.element.id) { index, section in
                    Button(section.rawValue) {
                        appState.selectedSection = section
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                }

                Divider()

                Button(appState.isInspectorPresented ? "Hide Inspector" : "Show Inspector") {
                    withAnimation(.easeOut(duration: 0.2)) {
                        appState.isInspectorPresented.toggle()
                    }
                }
                .keyboardShortcut("i", modifiers: [.command, .option])

                Button("Refresh Engine & Runtimes") {
                    Task { await appState.refreshEngine() }
                }
                .keyboardShortcut("r", modifiers: .command)
            }
        }

        Settings {
            SettingsView(appState: appState)
                .preferredColorScheme(.dark)
                .frame(minWidth: 680, minHeight: 480)
        }
    }
}
