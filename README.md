# Exotic — Native macOS Gaming Platform (GUI + CLI)

**Exotic** is a native Swift 6 / SwiftUI macOS application and terminal CLI (`macOS 14+`, Apple Silicon prioritized) for installing, managing, configuring, and running supported Windows games on macOS via the modular **Exotic Engine**.

## Quick Install (CLI — No Gatekeeper `.dmg` Prompts)

```bash
git clone https://github.com/mylinuxmailbox-code/exotic-macos.git
cd exotic-macos
./scripts/install_cli.sh
~/.local/bin/exotic status
```

### CLI Commands

```bash
exotic status
exotic doctor
exotic install-runtimes
exotic env create Main --arch win64 --backend d3dmetal
exotic add "Hades II" --exe "/path/to/Hades2.exe" --env Main
exotic add-steam "Counter-Strike 2" --appid 730 --env Main
exotic add-epic "Fortnite" --app Fortnite --env Main
exotic scan-steam "~/Library/Application Support/Steam/steamapps"
exotic check "Counter-Strike 2"
exotic launch "Counter-Strike 2" --bottle
```

## Native macOS App & DMG

```bash
./run.sh                    # Launch native SwiftUI app
./scripts/package_dmg.sh    # Build release Exotic.app + dist/Exotic.dmg
```

> Note: Both the SwiftUI app (`Exotic`) and CLI (`exotic`) share the `ExoticCore` library and persist to the same workspace in `~/Library/Application Support/Exotic/workspace.json`.
