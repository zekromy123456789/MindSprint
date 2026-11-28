PROJECT: MindSprint

CURRENT MILESTONE: 18 — Settings and polish (IN PROGRESS). Milestone 17 Records and the Settings implementation are complete to simulator verification limits. Release polish and physical-device QA remain.
CURRENT SUBTASK: Records and Settings passed simulator acceptance in run 46172348103. The unsigned IPA is available.

LAST COMPLETED WORK: All eight games play in the simulator and save results. Records supports completed, abandoned and invalid history, historical rule formats, session details, compatible rankings, accuracy and speed trends, daily practice totals, and personal-best alerts. Settings includes appearance, haptics, remembered difficulty per configurable game, Fast Start, alert preference, version/build and data management. JSON backups support merge, confirmed replacement and a confirmed reset.

FILES CREATED OR MODIFIED: Records store, analytics and views; catalog preparation and Settings; records and settings tests; app version and build settings.

LATEST COMMIT: Tested source 2be0f0fc9489b22ba47f060e5d0aee5d9edd01ff. Local Git history remains unsynchronized due to an ownership mismatch.

BUILD STATUS: GitHub Actions run 46172348103 passed both simulator suites and unsigned arm64 device app/IPA archive checks: https://github.com/zekromy123456789/MindSprint/actions/runs/46172348103 . IPA artifact 15274714423 expires 2027-02-26 UTC. Installation and LiveContainer compatibility are unverified.

TEST STATUS: 114 unit tests passed on iPhone 17 Pro and 17 interface tests passed on each of iPhone 17 Pro and Pro Max. These covered migration, backup merge and replacement rollback, reset cancellation and persistence, invalid-session details, personal-best eligibility, saved difficulty, Fast Start and appearance after relaunch. The arm64 IPA and archive passed validation.

KNOWN ISSUES: User reported the earlier IPA countdown stayed at 3 in all games while gameplay started on time; display fix passed CI run 41568379810 but awaits physical-device verification. Failed-save retry is held in memory only and can be lost on app termination. Force termination does not record an abandoned session. Response times are collected in seven games; Risk has no comparable single-answer metric. Session duration for all games passed simulator CI and includes time spent away. The native file picker and update persistence still need testing on a physical device. An older build cannot open the upgraded database. See KNOWN_ISSUES.md.

CURRENT BLOCKERS: Windows lacks Xcode and the iOS simulator; use GitHub Actions. Physical checks require a device.

NEXT EXACT TASK: Continue with release polish and QA: accessibility, small screens, dark-mode contrast, Reduce Motion, the original app icon and offline use. Use a physical iPhone to check countdowns, the file picker, and keeping records across a LiveContainer update. Produce final IPA and installation instructions during release QA.

NEXT TASK ACCEPTANCE CRITERIA: Check VoiceOver, larger text, small-screen layouts and dark-mode contrast on key screens. Verify Reduce Motion and offline play. Keep physical-device observations separate from simulator tests.

IMPORTANT CONTEXT: Read HANDOFF then ROADMAP; verify main/build. Requirements in docs/MASTER_BRIEF.md and evidence in docs/OPENQUANT_GAME_MECHANICS.md. User approved public repository. Never copy protected Pro question pools or claim LiveContainer compatibility without evidence.
