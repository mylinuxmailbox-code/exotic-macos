import ExoticCore
import SwiftUI
import AppKit

struct LibraryView: View {
    @Bindable var appState: AppState
    @State private var searchText = ""
    @State private var filterFavoritesOnly = false
    @State private var sortOrder: LibrarySort = .recentlyPlayed
    @State private var isDropTargeted = false

    enum LibrarySort: String, CaseIterable, Identifiable {
        case recentlyPlayed = "Recently Played"
        case title = "Title"
        case dateAdded = "Date Added"

        var id: String { rawValue }
    }

    private var filteredGames: [Game] {
        appState.games
            .filter { game in
                let matchesSearch = searchText.isEmpty || game.title.localizedCaseInsensitiveContains(searchText)
                let matchesFav = !filterFavoritesOnly || game.isFavorite
                return matchesSearch && matchesFav
            }
            .sorted { lhs, rhs in
                switch sortOrder {
                case .recentlyPlayed:
                    return (lhs.lastPlayed ?? lhs.createdAt) > (rhs.lastPlayed ?? rhs.createdAt)
                case .title:
                    return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
                case .dateAdded:
                    return lhs.createdAt > rhs.createdAt
                }
            }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Filter & Sort Header Bar
                HStack(spacing: 12) {
                    TextField("Search library", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 260)

                    Toggle("Favorites", isOn: $filterFavoritesOnly)
                        .toggleStyle(.button)

                    Picker("Sort", selection: $sortOrder) {
                        ForEach(LibrarySort.allCases) { order in
                            Text(order.rawValue).tag(order)
                        }
                    }
                    .frame(width: 170)

                    Spacer()

                    Text("\(filteredGames.count) \(filteredGames.count == 1 ? "game" : "games")")
                        .font(.caption)
                        .foregroundStyle(ExoticTheme.textMuted)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(ExoticTheme.surfacePrimary)

                Divider()

                if filteredGames.isEmpty {
                    ContentUnavailableView {
                        Label("Library Empty", systemImage: "square.grid.2x2")
                    } description: {
                        Text("Drag and drop a Windows .exe file here or click Add Game to register an installation.")
                    } actions: {
                        Button("Add Game…") {
                            appState.isShowingAddGameSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(ExoticTheme.accent)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 280), spacing: 16)], spacing: 16) {
                            ForEach(filteredGames) { game in
                                NavigationLink(value: game.id) {
                                    GameArtworkCard(
                                        game: game,
                                        isSelected: appState.selectedGameID == game.id,
                                        isRunning: appState.isGameRunning(game.id)
                                    )
                                }
                                .buttonStyle(.plain)
                                .simultaneousGesture(TapGesture().onEnded {
                                    appState.selectedGameID = game.id
                                })
                                .contextMenu {
                                    Button(appState.isGameRunning(game.id) ? "Stop Game" : "Launch Game") {
                                        Task {
                                            if appState.isGameRunning(game.id) {
                                                await appState.stopGame(game)
                                            } else {
                                                await appState.launchGame(game)
                                            }
                                        }
                                    }
                                    Button("Test in macOS Sandbox") {
                                        appState.selectedGameID = game.id
                                        Task { await appState.runCompatibilityCheck(for: game) }
                                    }
                                    Button("Open in Windows Bottle") {
                                        Task { await appState.launchInWindowsBottle(game) }
                                    }
                                    Button(game.isFavorite ? "Remove from Favorites" : "Add to Favorites") {
                                        var copy = game
                                        copy.isFavorite.toggle()
                                        appState.updateGame(copy)
                                    }
                                    Button("Reveal in Finder") {
                                        NSWorkspace.shared.selectFile(game.executablePath, inFileViewerRootedAtPath: "")
                                    }
                                    Divider()
                                    Button("Remove from Library", role: .destructive) {
                                        appState.deleteGame(game)
                                    }
                                }
                            }
                        }
                        .padding(24)
                    }
                }
            }
            .overlay {
                if isDropTargeted {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(ExoticTheme.accent, style: StrokeStyle(lineWidth: 2, dash: [6]))
                        .padding(12)
                        .allowsHitTesting(false)
                }
            }
            .dropDestination(for: URL.self) { urls, _ in
                guard let url = urls.first else { return false }
                let title = url.deletingPathExtension().lastPathComponent
                appState.addGame(title: title, executableURL: url, environmentID: appState.environments.first?.id)
                return true
            } isTargeted: { targeted in
                isDropTargeted = targeted
            }
            .navigationTitle("Library")
            .navigationDestination(for: UUID.self) { gameID in
                if let game = appState.games.first(where: { $0.id == gameID }) {
                    GameDetailView(appState: appState, game: game)
                } else {
                    Text("Game not found")
                }
            }
        }
    }
}

private struct GameArtworkCard: View {
    let game: Game
    let isSelected: Bool
    let isRunning: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let artPath = game.artworkPath, let nsImage = NSImage(contentsOfFile: artPath) {
                        Image(nsImage: nsImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        ZStack {
                            ExoticTheme.surfaceElevated
                            VStack(spacing: 8) {
                                Image(systemName: "gamecontroller.fill")
                                    .font(.system(size: 28))
                                    .foregroundStyle(ExoticTheme.textMuted)
                                Text(game.sourceStorefront)
                                    .font(.caption2)
                                    .foregroundStyle(ExoticTheme.textMuted)
                            }
                        }
                    }
                }
                .frame(height: 140)
                .clipped()

                HStack(spacing: 6) {
                    if isRunning {
                        Text("Running")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(ExoticTheme.statusHealthy.opacity(0.9)))
                            .foregroundStyle(.black)
                    }
                    if game.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .padding(6)
                            .background(Circle().fill(.black.opacity(0.6)))
                            .foregroundStyle(ExoticTheme.accentHighlight)
                    }
                }
                .padding(8)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(game.title)
                    .font(.headline)
                    .foregroundStyle(ExoticTheme.textPrimary)
                    .lineLimit(1)

                HStack {
                    Text(game.profile.preset.rawValue)
                        .font(.caption)
                        .foregroundStyle(ExoticTheme.textSecondary)
                    Spacer()
                    Circle()
                        .fill(game.executableExists ? ExoticTheme.statusHealthy : ExoticTheme.statusWarning)
                        .frame(width: 6, height: 6)
                }
            }
            .padding(12)
        }
        .background(ExoticTheme.surfacePrimary)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isSelected ? ExoticTheme.accent : ExoticTheme.hairline, lineWidth: isSelected ? 1.5 : 1)
        )
    }
}
