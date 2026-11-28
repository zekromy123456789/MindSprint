PROJECT: MindSprint

CURRENT MILESTONE: 17 — Local leaderboards and statistics (IN PROGRESS). Milestone 18 is also in progress. Milestones 0–16 are complete to simulator verification limits.
CURRENT SUBTASK: Persistent System, Light and Dark appearance passed both simulator sizes. Database version 1 → 2 migration and duplicate protection passed Actions run 46167242943. Countdown and backup picker still need device verification.

LAST COMPLETED WORK: All eight games are playable in the simulator and save completed sessions and sessions abandoned after play starts. Records shows personal bests, rankings, elapsed time, and measured accuracy and response-time trends. JSON backup export and safe merge are implemented. System, Light and Dark settings survive relaunch, verified in Actions run 41836484348.

FILES CREATED OR MODIFIED: MindSprint/Records/RecordStore.swift and MindSprintTests/RecordStoreTests.swift. The migration preserves existing record payloads, indexes history by finish date, and rolls back if any step fails.

LATEST COMMIT: Tested source 9b9f9d412976abe77731c0e01eec20954b349e67. Local Git history remains unsynchronized due to an ownership mismatch.

BUILD STATUS: GitHub Actions run 46167242943 passed both simulator suites and unsigned arm64 device app/IPA archive checks: https://github.com/zekromy123456789/MindSprint/actions/runs/46167242943 . IPA artifact 15273576623 expires 2027-02-26 UTC. Installation and LiveContainer compatibility are unverified.

TEST STATUS: 112 unit tests passed on iPhone 17 Pro; 15 UI tests passed on each of iPhone 17 Pro and Pro Max. Version 1 migration and rollback, appearance relaunch, rankings, compatible-session filtering, measured response times and trends, the backup model and import merge, backup screen navigation and personal-best chart are covered. A previous large-phone run failed an immediate Memory status assertion; another run passed. The test now waits for the expected update and passed on both simulators in run 41590428955; the original failure cause is unconfirmed. Unit tests cover all eight abandoned records, pre-play exits, expiry races, duplicate prevention and failure retry. UI tests cover Letter Speed abandoned filtering and app relaunch. Error-alert UI, other games' abandoned history UI, actual background/termination behavior, VoiceOver, dark mode, small phones, concurrent store use and physical-device persistence remain unverified.

KNOWN ISSUES: User reported the earlier IPA countdown stayed at 3 in all games while gameplay started on time; display fix passed CI run 41568379810 but awaits physical-device verification. Failed-save retry is held in memory only and can be lost on app termination. Force termination does not record an abandoned session. Response times are collected in seven games; Risk has no comparable single-answer metric. Session duration for all games passed simulator CI and includes time spent away. The native file picker and update persistence still need testing on a physical device. An older build cannot open the upgraded database. Invalid sessions can be stored but are not selectable in History. See KNOWN_ISSUES.md.

CURRENT BLOCKERS: Windows lacks Xcode and the iOS simulator; use GitHub Actions. Physical checks require a device.

NEXT EXACT TASK: Finish the remaining Records details by showing invalid sessions in History, then continue settings with per-game last-used difficulty. Final polish includes accessibility, layout, Reduce Motion and the original app icon. Phone checks include countdown, file picker, persistence across an update, and LiveContainer. Keep a JSON backup outside the app before a reinstall.

NEXT TASK ACCEPTANCE CRITERIA: Older records keep their scores, times and stable IDs across migration. Rankings exclude invalid sessions. Settings survive relaunch, and final delivery includes a verified unsigned IPA and installation instructions. Track physical-device and visual QA separately from automated tests.

IMPORTANT CONTEXT: Read HANDOFF then ROADMAP; verify main/build. Requirements in docs/MASTER_BRIEF.md and evidence in docs/OPENQUANT_GAME_MECHANICS.md. User approved public repository. Never copy protected Pro question pools or claim LiveContainer compatibility without evidence.
