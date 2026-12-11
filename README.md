# Exotic — Native macOS Gaming Platform

**Exotic** is a native Swift 6 / SwiftUI macOS application (macOS 14+, Apple Silicon prioritized) for installing, managing, configuring, and running supported Windows games on macOS via the modular **Exotic Engine**.

## Architecture

- **App & Shell (`Sources/Exotic/App`, `Sources/Exotic/Features/Shell`)**: Native `NavigationSplitView` + `.windowToolbarStyle(.unified)` + toggleable trailing `.inspector` (`⌥⌘I`) inspired by Apple's pro creative suite (Logic Pro, Keynote, Pages, Numbers).
- **EngineCore (`Sources/Exotic/EngineCore`)**:
  - `EngineManager` (`actor`): Centralized runtime lifecycle, health checks, environment management, game launching, and `AsyncStream<ActivityEvent>` publishing.
  - `ProcessRunner` (`actor`): Real `Foundation.Process` execution with live `stdout`/`stderr` capture, PID tracking, and clean termination.
  - `OptimizationPlanner`: Deterministic environment variable planning (`WINEPREFIX`, `WINEARCH`, `WINEESYNC`, `WINEMSYNC`, persistent shader cache, `MTL_HUD_ENABLED`) with zero placebo flags.
- **Platform (`Sources/Exotic/Platform`)**:
  - `SystemInfoProvider` (`actor`): Real macOS host telemetry via `host_processor_info`, `host_statistics64`, `sysctlbyname`, `MTLCreateSystemDefaultDevice`, and `FileManager` volume capacity.
  - `RuntimeAdapter`: Real local filesystem detection for Apple Game Porting Toolkit (`D3DMetal`) and `Wine`, exposing actual graphics capabilities and licensing disclosures without bundling restricted binaries.
- **Persistence (`Sources/Exotic/Persistence`)**: Atomic JSON workspace persistence in `~/Library/Application Support/Exotic/workspace.json` plus diagnostics export.

## Build & Run

```bash
cd /Users/vihaang/ExoticApp
swift build
swift test
swift run Exotic
```

> Note: If building with standalone Xcode Command Line Tools on macOS 27 without full Xcode.app installed, pass `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk` before `swift build` / `swift run`.
