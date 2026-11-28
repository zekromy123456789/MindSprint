# MindSprint

MindSprint is a planned, fully offline native iPhone mental-speed game inspired by OpenQuant's Game Room. The intended release includes eight independently implemented games, fast native input, local records, backups, and an unsigned device IPA for evaluation with LiveContainer.

All eight games, including Letter Speed, are playable in simulator. Arithmetic Pro is a provisional independently generated implementation. Pro has four custom difficulty levels and a question mix that differs from the reference; Sequence offers Classic and four custom family mixes; Optiver follows reference-style decimal precision and distractor ranges with documented safety and fixed-point differences. Letter Speed offers Classic and four custom letter ranges. Completed sessions for all eight games are saved locally and visible by game and difficulty in Records. Sessions left after play starts are also recorded separately; Records include top scores, a personal-best chart, and accuracy or response-time averages when measurements are available; further statistics and device testing are in development. A failed save can be retried while the app remains open.

## Settings

Choose System, Light or Dark appearance. Settings also includes haptics, personal-best alerts and per-game difficulties. Each configurable game remembers its selected difficulty. Enable Fast Start to launch with that difficulty when you tap the game.

## Records and backups

Records shows completed, abandoned and invalid sessions, with details for each session and a daily practice summary. Only compatible completed scores contribute to rankings and charts. Response-time and accuracy statistics use available measurements. Recorded elapsed time starts when play begins and includes time spent away.

Open **Backups and reset** in Settings or **Export or import records** in Records. Import merges a JSON backup, skips duplicates and rejects conflicting IDs. To restore a backup in place of current records, choose **Replace from backup** and confirm. **Reset all records** also requires confirmation. Backup files are limited to 10 MB. Keep a JSON backup outside the app before reinstalling. The native file picker and LiveContainer persistence still need a physical iPhone check.

## Resuming work

Read [HANDOFF](docs/project-state/HANDOFF.md) first, then the [roadmap](docs/project-state/ROADMAP.md), inspect the repository and build status, and complete only the next milestone or a bounded subtask. Update the checkpoint and validate the work before stopping. The full requirements and acceptance criteria are preserved in [MASTER_BRIEF](docs/MASTER_BRIEF.md). Repository state takes precedence over stale checkpoint claims.

GitHub repository: https://github.com/zekromy123456789/MindSprint. The user explicitly approved using this public repository. See the handoff for current build status.

## Building on macOS

Requirements: Xcode with an iOS simulator runtime, XcodeGen and Python 3. The configured deployment target is iOS 17. Generate the project with `xcodegen generate`; open `MindSprint.xcodeproj` or run `xcodebuild` with the `MindSprint` scheme. The GitHub Actions workflow runs simulator tests and separately builds for `iphoneos` with signing disabled, verifies an arm64 binary and ZIP integrity, and uploads the unsigned IPA and logs. It can also be started manually. GitHub Actions run 46172348103 passed simulator tests, built an unsigned arm64 device app, verified ZIP integrity, and uploaded an IPA. Physical-device installation and LiveContainer compatibility remain unverified. An unsigned IPA is not directly installable as a normally signed application. No signing credentials are included.

The project is generated from `project.yml`; do not edit the generated Xcode project as the source of truth.



