import ExoticCore
import SwiftUI

struct MainShellView: View {
    @Bindable var appState: AppState

    var body: some View {
        NavigationSplitView {
            SidebarView(appState: appState)
        } detail: {
            detailContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(ExoticTheme.canvasBackground)
        }
        .inspector(isPresented: $appState.isInspectorPresented) {
            InspectorView(appState: appState)
                .inspectorColumnWidth(min: 260, ideal: 290, max: 350)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                adaptiveToolbarActions

                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        appState.isInspectorPresented.toggle()
                    }
                } label: {
                    Label("Inspector", systemImage: "sidebar.right")
                }
                .help("Toggle Inspector (⌥⌘I)")
            }
        }
        .sheet(isPresented: $appState.isShowingAddGameSheet) {
            AddGameSheet(appState: appState)
        }
        .sheet(isPresented: $appState.isShowingCreateEnvironmentSheet) {
            CreateEnvironmentSheet(appState: appState)
        }
        .sheet(isPresented: $appState.isShowingOnboarding) {
            OnboardingSheet(appState: appState)
        }
        .sheet(isPresented: $appState.isShowingRuntimeDownloadSheet) {
            RuntimeDownloadSheet(appState: appState)
        }
        .alert(
            "Exotic Notice",
            isPresented: Binding(
                get: { appState.lastErrorMessage != nil },
                set: { if !$0 { appState.lastErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                appState.lastErrorMessage = nil
            }
        } message: {
            Text(appState.lastErrorMessage ?? "")
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        switch appState.selectedSection {
        case .home:
            HomeView(appState: appState)
        case .library:
            LibraryView(appState: appState)
        case .environments:
            EnvironmentsView(appState: appState)
        case .engine:
            EngineView(appState: appState)
        case .performance:
            PerformanceView(appState: appState)
        case .activity:
            ActivityView(appState: appState)
        case .settings:
            SettingsView(appState: appState)
        }
    }

    @ViewBuilder
    private var adaptiveToolbarActions: some View {
        switch appState.selectedSection {
        case .home, .library:
            Button {
                appState.isShowingAddGameSheet = true
            } label: {
                Label("Add Game", systemImage: "plus")
            }
        case .environments:
            Button {
                appState.isShowingCreateEnvironmentSheet = true
            } label: {
                Label("New Environment", systemImage: "plus")
            }
        case .engine:
            Button {
                Task { await appState.refreshEngine() }
            } label: {
                Label("Re-Scan Runtimes", systemImage: "arrow.clockwise")
            }
        case .performance, .activity, .settings:
            EmptyView()
        }
    }
}
