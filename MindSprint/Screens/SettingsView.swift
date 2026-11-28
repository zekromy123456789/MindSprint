import SwiftUI

struct SettingsView: View {
    @Binding var appearance: AppearancePreference
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("keypressHapticsEnabled") private var keypressHapticsEnabled = true
    @AppStorage("personalBestAlertsEnabled") private var personalBestAlertsEnabled = true
    @AppStorage("fastStartEnabled") private var fastStartEnabled = false

    var body: some View {
        List {
            Section("Appearance") {
                Picker("Appearance", selection: $appearance) {
                    ForEach(AppearancePreference.allCases, id: \.self) { option in
                        Text(option.label).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("appearance-picker")
            }
            Section {
                Toggle("Fast Start", isOn: $fastStartEnabled)
                NavigationLink("Game difficulties") { GameDifficultiesView() }
            } header: {
                Text("Play")
            } footer: {
                Text("Fast Start opens a game with its saved difficulty when you tap it.")
            }
            Section("Feedback") {
                Toggle("Haptics", isOn: $hapticsEnabled)
                Toggle("Keypress haptics", isOn: $keypressHapticsEnabled)
                    .disabled(!hapticsEnabled)
                Toggle("Personal best alerts", isOn: $personalBestAlertsEnabled)
            }
            Section("Data") {
                NavigationLink("Backups and reset") { RecordsBackupView() }
            }
            Section("MindSprint") {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Development")
                if let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String {
                    LabeledContent("Build", value: build)
                }
            }
        }
        .navigationTitle("Settings")
    }
}

private struct GameDifficultiesView: View {
    var body: some View {
        List(GameDescriptor.all.filter { $0.id.availableDifficulties.count > 1 }) { game in
            SavedDifficultyPicker(game: game)
        }
        .navigationTitle("Game difficulties")
    }
}

private struct SavedDifficultyPicker: View {
    let game: GameDescriptor
    @AppStorage private var difficulty: Difficulty

    init(game: GameDescriptor) {
        self.game = game
        _difficulty = AppStorage(wrappedValue: game.id.defaultDifficulty, game.id.difficultyPreferenceKey)
    }

    var body: some View {
        Picker(game.title, selection: $difficulty) {
            ForEach(game.id.availableDifficulties, id: \.self) { level in
                Text(level.rawValue.capitalized).tag(level)
            }
        }
        .accessibilityIdentifier("saved-difficulty-\(game.id.rawValue)")
    }
}
