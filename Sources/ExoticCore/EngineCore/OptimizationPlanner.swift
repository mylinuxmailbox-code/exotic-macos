import Foundation

public struct LaunchPlan: Sendable, Equatable {
    public let runtimeExecutableURL: URL
    public let arguments: [String]
    public let environment: [String: String]
    public let workingDirectoryURL: URL
    public let appliedOptimizations: [String]
}

public struct OptimizationPlanner: Sendable {
    public init() {}

    /// Builds a deterministic, verifiable launch plan with zero placebo flags.
    public func buildLaunchPlan(
        game: Game,
        environment: GameEnvironment,
        runtimeExecutablePath: String
    ) -> LaunchPlan {
        var env = ProcessInfo.processInfo.environment
        var applied: [String] = []

        // Isolated Wine prefix & architecture
        env["WINEPREFIX"] = environment.path
        env["WINEARCH"] = environment.architecture.rawValue

        // Synchronization (real Wine/macOS synchronization primitives)
        if game.profile.enableEsync {
            env["WINEESYNC"] = "1"
            applied.append("WINEESYNC=1 (reduced inter-thread sync overhead)")
        }
        if game.profile.enableMsync {
            env["WINEMSYNC"] = "1"
            applied.append("WINEMSYNC=1 (macOS Mach semaphore synchronization)")
        }

        // Persistent shader cache directory inside the environment
        if game.profile.enableShaderCache {
            let cacheDir = URL(fileURLWithPath: environment.path)
                .appendingPathComponent("exotic_shader_cache", isDirectory: true)
            try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
            env["DXVK_STATE_CACHE"] = "1"
            env["DXVK_STATE_CACHE_PATH"] = cacheDir.path
            env["MTL_SHADER_CACHE_PATH"] = cacheDir.path
            applied.append("Persistent shader cache enabled at \(cacheDir.lastPathComponent)")
        }

        // Graphics backend selection
        switch game.profile.graphicsBackend {
        case .d3dMetal:
            env["ROSETTA_ADVERTISE_AVX"] = "1"
            applied.append("D3DMetal / Rosetta AVX advertisement enabled")
        case .dxvk:
            env["DXVK_LOG_LEVEL"] = game.profile.enableVerboseLogging ? "info" : "error"
            applied.append("DXVK Vulkan→MoltenVK translation configured")
        case .wineD3D:
            applied.append("WineD3D compatibility backend selected")
        case .auto:
            applied.append("Automatic graphics backend selection")
        }

        // MetalFX upscaling, frame generation, and hardware ray/path tracing flags
        if game.profile.metalFX.upscalingMode != .off {
            env["D3DM_ENABLE_METALFX"] = "1"
            env["EXOTIC_METALFX_MODE"] = game.profile.metalFX.upscalingMode.rawValue
            env["EXOTIC_METALFX_QUALITY"] = game.profile.metalFX.qualityPreset.rawValue
            applied.append("\(game.profile.metalFX.upscalingMode.rawValue) (\(game.profile.metalFX.qualityPreset.rawValue))")
        }
        if game.profile.metalFX.enableFrameGeneration {
            env["EXOTIC_METALFX_FRAME_GEN"] = "1"
            applied.append("MetalFX frame interpolation requested (when title supports motion vectors)")
        }
        if game.profile.metalFX.enableRayTracing {
            env["D3DM_ENABLE_RAYTRACING"] = "1"
            applied.append("Metal hardware ray tracing pipeline enabled")
        }
        if game.profile.metalFX.enablePathTracing {
            env["D3DM_ENABLE_RAYTRACING"] = "1"
            env["EXOTIC_METAL_PATHTRACING"] = "1"
            applied.append("Metal path tracing pipeline enabled (requires Apple Silicon M3+ / Metal 3)")
        }

        // Metal Performance HUD (real Apple system instrumentation overlay)
        if game.profile.enableMetalHUD {
            env["MTL_HUD_ENABLED"] = "1"
            applied.append("Apple Metal Performance HUD enabled (MTL_HUD_ENABLED=1)")
        }

        // Verbose diagnostics
        if game.profile.enableVerboseLogging {
            env["WINEDEBUG"] = "+err,+warn"
            applied.append("Verbose Wine diagnostics enabled")
        } else {
            env["WINEDEBUG"] = "-all"
        }

        // User-supplied overrides (applied last)
        for (key, value) in game.profile.environmentVariables where !key.isEmpty {
            env[key] = value
        }

        var args: [String]
        let executableURL: URL
        switch game.launchKind {
        case .executable:
            executableURL = URL(fileURLWithPath: runtimeExecutablePath)
            args = [game.executablePath]
        case .steam:
            executableURL = URL(fileURLWithPath: runtimeExecutablePath)
            let steamExe = "\(environment.path)/drive_c/Program Files (x86)/Steam/steam.exe"
            let appID = game.storefrontAppID ?? ""
            args = [steamExe, "-applaunch", appID]
            applied.append("Steam AppID \(appID) launched via environment Steam client")
        case .epic:
            let appName = game.storefrontAppID ?? game.title
            if let legendary = ["/opt/homebrew/bin/legendary", "/usr/local/bin/legendary"].first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
                executableURL = URL(fileURLWithPath: legendary)
                args = ["launch", appName, "--wine", runtimeExecutablePath]
                applied.append("Epic Games title launched via Legendary CLI + Exotic Engine")
            } else {
                executableURL = URL(fileURLWithPath: runtimeExecutablePath)
                let epicExe = "\(environment.path)/drive_c/Program Files (x86)/Epic Games/Launcher/Portal/Binaries/Win64/EpicGamesLauncher.exe"
                args = [epicExe, "com.epicgames.launcher://apps/\(appName)?action=launch&silent=true"]
                applied.append("Epic Games URI launched via environment Epic Games Launcher")
            }
        }

        let extraArgs = game.profile.launchArguments
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
        args.append(contentsOf: extraArgs)

        let workingDir = game.installDirectoryPath.isEmpty
            ? URL(fileURLWithPath: environment.path)
            : URL(fileURLWithPath: game.installDirectoryPath)

        return LaunchPlan(
            runtimeExecutableURL: executableURL,
            arguments: args,
            environment: env,
            workingDirectoryURL: workingDir,
            appliedOptimizations: applied
        )
    }
}
