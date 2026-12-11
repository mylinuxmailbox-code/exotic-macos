import Foundation
import ExoticCore

@main
struct ExoticCLI {
    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let command = args.first else {
            printUsage()
            return
        }

        let engine = EngineManager()
        let store = PersistenceStore()

        switch command {
        case "help", "-h", "--help":
            printUsage()

        case "--version", "-v", "version":
            print("exotic \(EngineManager.engineVersion) (Swift 6 native macOS CLI)")

        case "status":
            await handleStatus(engine: engine, store: store)

        case "doctor":
            await handleDoctor(engine: engine)

        case "install-runtimes":
            await handleInstallRuntimes(engine: engine)

        case "env":
            await handleEnv(args: Array(args.dropFirst()), engine: engine, store: store)

        case "games":
            await handleListGames(store: store)

        case "add":
            await handleAddExecutable(args: Array(args.dropFirst()), store: store)

        case "add-steam":
            await handleAddStorefront(kind: .steam, args: Array(args.dropFirst()), store: store)

        case "add-epic":
            await handleAddStorefront(kind: .epic, args: Array(args.dropFirst()), store: store)

        case "scan-steam":
            await handleScanSteam(args: Array(args.dropFirst()), engine: engine)

        case "check":
            await handleCheck(args: Array(args.dropFirst()), engine: engine, store: store)

        case "launch":
            await handleLaunch(args: Array(args.dropFirst()), engine: engine, store: store)

        default:
            fputs("Unknown command: \(command)\n\n", stderr)
            printUsage()
            exit(1)
        }
    }

    private static func printUsage() {
        print("""
        Exotic CLI (\(EngineManager.engineVersion)) — Native macOS Windows Gaming Platform

        Usage:
          exotic status
          exotic doctor
          exotic install-runtimes
          exotic env list
          exotic env create <name> [--arch win64|win32] [--backend auto|d3dmetal|dxvk|wined3d]
          exotic env delete <name>
          exotic games
          exotic add <title> --exe <path> [--env <name>]
          exotic add-steam <title> --appid <steam-app-id> [--env <name>]
          exotic add-epic <title> --app <epic-app-name> [--env <name>]
          exotic scan-steam <steamapps-folder>
          exotic check <game-title>
          exotic launch <game-title> [--bottle]
        """)
    }

    private static func handleStatus(engine: EngineManager, store: PersistenceStore) async {
        let host = await engine.hostSnapshot()
        let sample = await engine.sampleHostTelemetry()
        let (health, runtimes) = await engine.initialize()
        let workspace = (try? await store.load()) ?? PersistedWorkspace()

        print("Exotic Engine \(EngineManager.engineVersion)")
        print("  Status:          \(health.label)")
        print("  Host OS:         \(host.macOSVersion) (\(host.architecture))")
        print("  CPU:             \(host.cpuBrand) — \(String(format: "%.1f%%", sample.cpuUsagePercent)) busy")
        print("  Memory:          \(String(format: "%.1f / %.0f GB", sample.memoryUsedGB, host.totalMemoryGB))")
        print("  GPU:             \(host.gpuName) (\(host.supportsMetal3 ? "Metal 3" : "Metal"))")
        print("  MetalFX:         Spatial=\(host.metalFX.supportsSpatialUpscaling ? "yes" : "no"), Temporal=\(host.metalFX.supportsTemporalUpscaling ? "yes" : "no"), FrameGen=\(host.metalFX.supportsFrameGeneration ? "yes" : "no")")
        print("  Ray Tracing:     Hardware=\(host.metalFX.supportsHardwareRayTracing ? "yes" : "no"), PathTracing=\(host.metalFX.supportsPathTracingPipeline ? "yes" : "no")")
        print("  Sandbox VM:      \(host.supportsVirtualization ? "Virtualization.framework ready" : "Unavailable")")
        print("  Free Disk:       \(String(format: "%.1f GB", host.availableDiskGB))")
        print("  Runtimes:        \(runtimes.filter(\.isInstalled).count)/\(runtimes.count) installed")
        print("  Environments:    \(workspace.environments.count)")
        print("  Games:           \(workspace.games.count)")
    }

    private static func handleDoctor(engine: EngineManager) async {
        let (_, runtimes) = await engine.initialize()
        let legendary = await engine.isLegendaryInstalled()
        let storefronts = await engine.scanStorefronts()

        print("Compatibility Runtimes:")
        for rt in runtimes {
            let marker = rt.isInstalled ? "[OK]" : "[MISSING]"
            print("  \(marker) \(rt.name) — \(rt.executablePath ?? "not installed")")
        }
        print("  \(legendary ? "[OK]" : "[MISSING]") Legendary CLI (Epic Games)")

        print("\nLocal Storefront Folders:")
        for sf in storefronts {
            let marker = sf.isAvailable ? "[FOUND]" : "[NONE]"
            print("  \(marker) \(sf.storefrontName) — \(sf.detectedPath ?? "not detected")")
        }
    }

    private static func handleInstallRuntimes(engine: EngineManager) async {
        let (_, runtimes) = await engine.initialize()
        let missing = runtimes.filter { !$0.isInstalled }
        if missing.isEmpty {
            print("All supported runtimes are already installed.")
            return
        }

        for rt in missing {
            print("==> Installing \(rt.name)...")
            let state = await engine.installRuntime(id: rt.id) { line in
                print("    \(line)")
            }
            switch state {
            case .succeeded:
                print("  [OK] Installed \(rt.name)")
            case .openedExternalPortal(_, let msg):
                print("  [PORTAL] \(msg)")
            case .failed(_, let reason):
                print("  [FAILED] \(reason)")
            case .idle, .installing:
                break
            }
        }
    }

    private static func handleEnv(args: [String], engine: EngineManager, store: PersistenceStore) async {
        guard let sub = args.first else {
            print("Usage: exotic env <list|create|delete>")
            return
        }

        var workspace = (try? await store.load()) ?? PersistedWorkspace()
        switch sub {
        case "list":
            if workspace.environments.isEmpty {
                print("No environments created. Run: exotic env create Main")
                return
            }
            for env in workspace.environments {
                print("  • \(env.name) [\(env.architecture.rawValue)] (\(env.defaultGraphicsBackend.rawValue)) — \(env.path)")
            }

        case "create":
            guard args.count >= 2 else {
                fputs("Error: missing environment name\n", stderr)
                exit(1)
            }
            let name = args[1]
            let archStr = flagValue("--arch", in: args) ?? "win64"
            let arch: WindowsArchitecture = archStr == "win32" ? .win32 : .win64
            let backendStr = (flagValue("--backend", in: args) ?? "auto").lowercased()
            let backend: GraphicsBackend = switch backendStr {
            case "d3dmetal": .d3dMetal
            case "dxvk": .dxvk
            case "wined3d": .wineD3D
            default: .auto
            }
            _ = await engine.initialize()
            do {
                let created = try await engine.createEnvironmentDirectory(
                    name: name,
                    baseDirectory: workspace.preferences.defaultEnvironmentsDirectory,
                    architecture: arch,
                    backend: backend
                )
                workspace.environments.append(created)
                try await store.save(workspace)
                print("Created environment \"\(created.name)\" at \(created.path)")
            } catch {
                fputs("Error: \(error.localizedDescription)\n", stderr)
                exit(1)
            }

        case "delete":
            guard args.count >= 2 else {
                fputs("Error: missing environment name\n", stderr)
                exit(1)
            }
            let name = args[1]
            guard let env = workspace.environments.first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) else {
                fputs("Error: environment \"\(name)\" not found\n", stderr)
                exit(1)
            }
            do {
                try await engine.deleteEnvironmentDirectory(env)
                workspace.environments.removeAll { $0.id == env.id }
                try await store.save(workspace)
                print("Deleted environment \"\(env.name)\"")
            } catch {
                fputs("Error: \(error.localizedDescription)\n", stderr)
                exit(1)
            }

        default:
            fputs("Unknown env subcommand: \(sub)\n", stderr)
            exit(1)
        }
    }

    private static func handleListGames(store: PersistenceStore) async {
        let workspace = (try? await store.load()) ?? PersistedWorkspace()
        if workspace.games.isEmpty {
            print("No games in library. Use `exotic add`, `exotic add-steam`, or `exotic add-epic`.")
            return
        }
        for game in workspace.games {
            let envName = game.environmentID.flatMap { id in workspace.environments.first { $0.id == id }?.name } ?? "Unassigned"
            let target = game.launchKind == .executable ? game.executablePath : "\(game.launchKind.rawValue) ID \(game.storefrontAppID ?? "?")"
            print("  • \(game.title) [\(game.profile.preset.rawValue)] (Env: \(envName)) — \(target)")
        }
    }

    private static func handleAddExecutable(args: [String], store: PersistenceStore) async {
        guard let title = args.first, let exe = flagValue("--exe", in: args) else {
            fputs("Usage: exotic add <title> --exe <path> [--env <name>]\n", stderr)
            exit(1)
        }
        var workspace = (try? await store.load()) ?? PersistedWorkspace()
        let envName = flagValue("--env", in: args)
        let envID = resolveEnvID(name: envName, in: workspace)
        let exeURL = URL(fileURLWithPath: (exe as NSString).expandingTildeInPath)
        let game = Game(
            title: title,
            launchKind: .executable,
            executablePath: exeURL.path,
            installDirectoryPath: exeURL.deletingLastPathComponent().path,
            environmentID: envID,
            sourceStorefront: "Manual"
        )
        workspace.games.insert(game, at: 0)
        try? await store.save(workspace)
        print("Added \"\(game.title)\" (\(game.executablePath))")
    }

    private static func handleAddStorefront(kind: GameLaunchKind, args: [String], store: PersistenceStore) async {
        let idFlag = kind == .steam ? "--appid" : "--app"
        guard let title = args.first, let appID = flagValue(idFlag, in: args) else {
            fputs("Usage: exotic \(kind == .steam ? "add-steam" : "add-epic") <title> \(idFlag) <id> [--env <name>]\n", stderr)
            exit(1)
        }
        var workspace = (try? await store.load()) ?? PersistedWorkspace()
        let envName = flagValue("--env", in: args)
        let envID = resolveEnvID(name: envName, in: workspace)
        let game = Game(
            title: title,
            launchKind: kind,
            executablePath: "",
            storefrontAppID: appID,
            installDirectoryPath: "",
            environmentID: envID,
            sourceStorefront: kind.rawValue
        )
        workspace.games.insert(game, at: 0)
        try? await store.save(workspace)
        print("Added \"\(game.title)\" (\(kind.rawValue) ID: \(appID))")
    }

    private static func handleScanSteam(args: [String], engine: EngineManager) async {
        guard let path = args.first else {
            fputs("Usage: exotic scan-steam <steamapps-folder>\n", stderr)
            exit(1)
        }
        let expanded = (path as NSString).expandingTildeInPath
        let found = await engine.scanSteamManifests(in: URL(fileURLWithPath: expanded))
        if found.isEmpty {
            print("No Steam appmanifest_*.acf files found in \(expanded)")
            return
        }
        for app in found {
            print("  • \(app.name) (AppID: \(app.appID)) — \(app.installDir)")
        }
    }

    private static func handleCheck(args: [String], engine: EngineManager, store: PersistenceStore) async {
        guard let query = args.first else {
            fputs("Usage: exotic check <game-title>\n", stderr)
            exit(1)
        }
        let workspace = (try? await store.load()) ?? PersistedWorkspace()
        guard let game = workspace.games.first(where: { $0.title.localizedCaseInsensitiveContains(query) }) else {
            fputs("Game matching \"\(query)\" not found.\n", stderr)
            exit(1)
        }
        _ = await engine.initialize()
        let env = game.environmentID.flatMap { id in workspace.environments.first { $0.id == id } }
        let report = await engine.runCompatibilityCheck(for: game, environment: env)

        print("Compatibility Check: \(report.gameTitle)")
        print("  Verdict:      \(report.verdict.rawValue)")
        print("  Summary:      \(report.summary)")
        print("  Architecture: \(report.detectedArchitecture)")
        print("  Sandbox VM:   \(report.sandboxVMStatus)")
        if report.requiresWindowsBottle {
            print("  Routing:      Kernel anti-cheat detected — run `exotic launch \"\(report.gameTitle)\" --bottle`")
        }
        print("\nChecks:")
        for item in report.checks {
            let badge = item.passed ? (item.isWarning ? "[WARN]" : "[PASS]") : "[FAIL]"
            print("  \(badge) \(item.name): \(item.detail)")
        }
    }

    private static func handleLaunch(args: [String], engine: EngineManager, store: PersistenceStore) async {
        guard let query = args.first else {
            fputs("Usage: exotic launch <game-title> [--bottle]\n", stderr)
            exit(1)
        }
        let useBottle = args.contains("--bottle")
        let workspace = (try? await store.load()) ?? PersistedWorkspace()
        guard let game = workspace.games.first(where: { $0.title.localizedCaseInsensitiveContains(query) }) else {
            fputs("Game matching \"\(query)\" not found.\n", stderr)
            exit(1)
        }

        _ = await engine.initialize()
        let env = game.environmentID.flatMap { id in workspace.environments.first { $0.id == id } }

        if useBottle {
            let result = await engine.openInWindowsBottle(for: game)
            switch result {
            case .launched(let host, let path):
                print("Launched \"\(game.title)\" in Windows Bottle via \(host) (\(path))")
            case .bottlePreparedNeedsHost(_, let guidance):
                print(guidance)
            case .failed(let reason):
                fputs("Error: \(reason)\n", stderr)
                exit(1)
            }
            return
        }

        guard let assignedEnv = env else {
            fputs("Error: assign an environment first (create one via `exotic env create Main`).\n", stderr)
            exit(1)
        }

        do {
            let session = try await engine.launchGame(game, in: assignedEnv)
            print("Launched \"\(game.title)\" (PID \(session.pid)) via \(session.runtimePath)")
        } catch {
            fputs("Launch failed: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func flagValue(_ flag: String, in args: [String]) -> String? {
        guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else { return nil }
        return args[idx + 1]
    }

    private static func resolveEnvID(name: String?, in workspace: PersistedWorkspace) -> UUID? {
        if let name {
            return workspace.environments.first { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }?.id
        }
        return workspace.environments.first?.id
    }
}
