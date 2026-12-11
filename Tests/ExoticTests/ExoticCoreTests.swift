import Foundation
import XCTest
@testable import ExoticCore

final class ExoticCoreTests: XCTestCase {
    func testOptimizationPlannerBuildsLaunchPlan() {
        let env = GameEnvironment(
            name: "DX12 Prefix",
            path: "/tmp/exotic-test-prefix",
            architecture: .win64
        )
        var profile = GameProfile()
        profile.apply(preset: .performance)
        profile.enableMetalHUD = true
        profile.launchArguments = "-windowed -dx11"
        profile.environmentVariables = ["CUSTOM_FLAG": "42"]

        let game = Game(
            title: "Test Game",
            executablePath: "/tmp/test/game.exe",
            installDirectoryPath: "/tmp/test",
            environmentID: env.id,
            profile: profile
        )

        let planner = OptimizationPlanner()
        let plan = planner.buildLaunchPlan(
            game: game,
            environment: env,
            runtimeExecutablePath: "/opt/homebrew/bin/wine64"
        )

        XCTAssertEqual(plan.runtimeExecutableURL.path, "/opt/homebrew/bin/wine64")
        XCTAssertEqual(plan.arguments, ["/tmp/test/game.exe", "-windowed", "-dx11"])
        XCTAssertEqual(plan.environment["WINEPREFIX"], env.path)
        XCTAssertEqual(plan.environment["WINEARCH"], "win64")
        XCTAssertEqual(plan.environment["WINEESYNC"], "1")
        XCTAssertEqual(plan.environment["WINEMSYNC"], "1")
        XCTAssertEqual(plan.environment["MTL_HUD_ENABLED"], "1")
        XCTAssertEqual(plan.environment["CUSTOM_FLAG"], "42")
    }

    func testPersistenceRoundTrip() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("exotic-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PersistenceStore(baseDirectory: tempDir)
        let game = Game(
            title: "Cyber Test",
            executablePath: "/Applications/Test.exe",
            installDirectoryPath: "/Applications"
        )
        let env = GameEnvironment(name: "Main", path: tempDir.path)
        let workspace = PersistedWorkspace(games: [game], environments: [env])

        try await store.save(workspace)
        let loaded = try await store.load()

        XCTAssertEqual(loaded.games.count, 1)
        XCTAssertEqual(loaded.games.first?.title, "Cyber Test")
        XCTAssertEqual(loaded.environments.count, 1)
        XCTAssertEqual(loaded.environments.first?.name, "Main")
    }

    func testHostTelemetryIsReal() async {
        let provider = SystemInfoProvider()
        let snapshot = await provider.readHostSnapshot()
        let sample = await provider.sampleTelemetry()

        XCTAssertFalse(snapshot.macOSVersion.isEmpty)
        XCTAssertGreaterThan(snapshot.physicalCoreCount, 0)
        XCTAssertGreaterThan(snapshot.totalMemoryGB, 0)
        XCTAssertGreaterThanOrEqual(sample.cpuUsagePercent, 0)
        XCTAssertLessThanOrEqual(sample.cpuUsagePercent, 100)
        XCTAssertGreaterThan(sample.memoryUsedGB, 0)
        XCTAssertNil(sample.measuredFPS)
    }

    func testEngineRejectsMissingExecutable() async {
        let engine = EngineManager(adapters: [])
        _ = await engine.initialize()

        let env = GameEnvironment(name: "MissingEnv", path: "/nonexistent/env/path")
        let game = Game(
            title: "Ghost Game",
            executablePath: "/nonexistent/game.exe",
            installDirectoryPath: "/nonexistent"
        )

        do {
            _ = try await engine.launchGame(game, in: env)
            XCTFail("Expected launchGame to throw executableNotFound")
        } catch let error as EngineError {
            XCTAssertEqual(error, .executableNotFound(path: "/nonexistent/game.exe"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
