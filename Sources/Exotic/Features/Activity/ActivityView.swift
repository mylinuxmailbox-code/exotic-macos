import ExoticCore
import SwiftUI
import UniformTypeIdentifiers

struct DiagnosticsDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct ActivityView: View {
    @Bindable var appState: AppState
    @State private var searchText = ""
    @State private var severityFilter: EventSeverity?
    @State private var showAdvancedOutput = false
    @State private var exportDocument: DiagnosticsDocument?
    @State private var isExporting = false

    private var filteredEvents: [ActivityEvent] {
        appState.activities.filter { event in
            let matchesSeverity = severityFilter == nil || event.severity == severityFilter
            let matchesQuery = searchText.isEmpty
                || event.title.localizedCaseInsensitiveContains(searchText)
                || event.detail.localizedCaseInsensitiveContains(searchText)
            return matchesSeverity && matchesQuery
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                TextField("Filter activity logs", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 260)

                Picker("Severity", selection: $severityFilter) {
                    Text("All Severities").tag(EventSeverity?.none)
                    ForEach(EventSeverity.allCases) { sev in
                        Text(sev.rawValue).tag(EventSeverity?.some(sev))
                    }
                }
                .frame(width: 150)

                Toggle("Advanced Output", isOn: $showAdvancedOutput)
                    .toggleStyle(.checkbox)

                Spacer()

                Button {
                    Task {
                        if let host = appState.hostSnapshot,
                           let data = try? await appState.store.exportDiagnostics(activities: appState.activities, system: host) {
                            exportDocument = DiagnosticsDocument(data: data)
                            isExporting = true
                        }
                    }
                } label: {
                    Label("Export Diagnostics…", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(ExoticTheme.surfacePrimary)

            Divider()

            if filteredEvents.isEmpty {
                ContentUnavailableView(
                    "No Matching Activity",
                    systemImage: "list.bullet.rectangle",
                    description: Text("Engine initialization, environment changes, and game launches appear here.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(filteredEvents) {
                    TableColumn("Time") { event in
                        Text(event.timestamp.formatted(date: .omitted, time: .standard))
                            .font(.caption.monospaced())
                            .foregroundStyle(ExoticTheme.textMuted)
                    }
                    .width(min: 80, ideal: 95, max: 110)

                    TableColumn("Severity") { event in
                        StatusIndicator(label: event.severity.rawValue, color: severityColor(event.severity))
                    }
                    .width(min: 80, ideal: 95, max: 110)

                    TableColumn("Category") { event in
                        Text(event.category.rawValue)
                            .font(.caption)
                            .foregroundStyle(ExoticTheme.textSecondary)
                    }
                    .width(min: 80, ideal: 100, max: 120)

                    TableColumn("Event") { event in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(ExoticTheme.textPrimary)
                            Text(event.detail)
                                .font(.caption)
                                .foregroundStyle(ExoticTheme.textSecondary)
                            if showAdvancedOutput, let tech = event.technicalOutput {
                                Text(tech)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(ExoticTheme.textMuted)
                                    .padding(.top, 2)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                .tableStyle(.inset)
                .alternatingRowBackgrounds()
            }
        }
        .navigationTitle("Activity")
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "exotic-diagnostics.json"
        ) { _ in }
    }

    private func severityColor(_ severity: EventSeverity) -> Color {
        switch severity {
        case .info: return ExoticTheme.accentHighlight
        case .warning: return ExoticTheme.statusWarning
        case .error: return ExoticTheme.statusError
        }
    }
}
