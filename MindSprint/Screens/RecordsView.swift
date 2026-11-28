import SwiftUI
import Charts

struct RecordsView: View {
    @EnvironmentObject private var records: RecordsManager
    @State private var game: GameID = .letterSpeed
    @State private var difficulty: Difficulty = .classic
    @State private var historyFilter: RecordOutcome = .completed
    @State private var selectedConfiguration: RecordConfiguration?

    private var currentConfiguration: RecordConfiguration {
        switch game {
        case .arithmetic, .arithmeticPro, .sequence:
            return RecordConfiguration(game: game, difficulty: difficulty, mode: "timed", rulesVersion: 1, durationLimit: 120)
        case .memory:
            return RecordConfiguration(game: .memory, difficulty: difficulty, mode: "three-stage", rulesVersion: 1, durationLimit: nil)
        case .risk:
            return RecordConfiguration(game: .risk, difficulty: difficulty, mode: "20-balloon", rulesVersion: 1, durationLimit: nil)
        case .flexibility:
            return RecordConfiguration(game: .flexibility, difficulty: difficulty, mode: "timed", rulesVersion: 1, durationLimit: 60)
        case .optiver:
            return RecordConfiguration(game: .optiver, difficulty: difficulty, mode: "timed-80", rulesVersion: 1, durationLimit: 480)
        default:
            return RecordConfiguration(game: .letterSpeed, difficulty: difficulty, mode: "ten-round", rulesVersion: 1, durationLimit: 30)
        }
    }
    private var configurations: [RecordConfiguration] {
        let current = currentConfiguration
        let others = Set(records.records.map(\.configuration).filter {
            $0.game == game && $0.difficulty == difficulty && $0 != current
        })
        return [current] + others.sorted {
            if $0.mode != $1.mode { return $0.mode < $1.mode }
            if $0.rulesVersion != $1.rulesVersion { return $0.rulesVersion < $1.rulesVersion }
            return ($0.durationLimit ?? 0) < ($1.durationLimit ?? 0)
        }
    }
    private var configuration: RecordConfiguration {
        guard let selectedConfiguration, configurations.contains(selectedConfiguration) else { return currentConfiguration }
        return selectedConfiguration
    }
    private var attempts: [SessionRecord] {
        records.records.filter { $0.configuration == configuration && $0.outcome == historyFilter }
    }
    private var summary: RecordSummary { RecordSummary(records: records.records, configuration: configuration) }
    private var analytics: RecordAnalytics { RecordAnalytics(records: records.records, configuration: configuration) }

    var body: some View {
        let summary = self.summary
        let analytics = self.analytics
        let attempts = self.attempts
        List {
            Section("Game and difficulty") {
                Picker("Game", selection: $game) {
                    Text("Letter Speed").tag(GameID.letterSpeed)
                    Text("Arithmetic").tag(GameID.arithmetic)
                    Text("Arithmetic Pro").tag(GameID.arithmeticPro)
                    Text("Sequence").tag(GameID.sequence)
                    Text("Optiver 80 in 8").tag(GameID.optiver)
                    Text("Memory").tag(GameID.memory)
                    Text("Risk").tag(GameID.risk)
                    Text("Flexibility").tag(GameID.flexibility)
                }.accessibilityIdentifier("records-game")
                Picker("Difficulty", selection: $difficulty) {
                    ForEach(game.availableDifficulties, id: \.self) { level in
                        Text(level.rawValue.capitalized).tag(level)
                    }
                }.accessibilityIdentifier("records-difficulty")
                if configurations.count > 1 {
                    Picker("Format", selection: Binding(get: { configuration }, set: { selectedConfiguration = $0 })) {
                        ForEach(configurations, id: \.self) { option in
                            Text(option == currentConfiguration ? "Current rules" : option.historyTitle).tag(option)
                        }
                    }
                }
                if let error = records.loadError {
                    Text(error).foregroundStyle(.red)
                    if records.pendingCount > 0 {
                        Button("Retry saving") { records.retryPending() }
                    } else {
                        Button("Try again") { records.reload() }
                    }
                } else if summary.completedCount == 0 {
                    Text("No completed sessions at this difficulty yet.").foregroundStyle(.secondary)
                        .accessibilityIdentifier("records-empty")
                } else {
                    LabeledContent("Personal best", value: "\(summary.bestScore ?? 0)")
                        .accessibilityIdentifier("records-best")
                    LabeledContent("Completed sessions", value: "\(summary.completedCount)")
                        .accessibilityIdentifier("records-count")
                    if let average = summary.averageScore {
                        LabeledContent("Average score", value: average.formatted(.number.precision(.fractionLength(1))))
                    }
                    if let accuracy = analytics.accuracy {
                        LabeledContent("Accuracy", value: accuracy.formatted(.percent.precision(.fractionLength(1))))
                        Text("Based on answered questions from \(analytics.accuracySessionCount) measured sessions.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    if let responseTime = analytics.averageResponseTime {
                        LabeledContent("Average response", value: "\(responseTime.formatted(.number.precision(.fractionLength(2)))) s")
                        Text("Based on \(analytics.responseCount) recorded answers. Timeouts are excluded; time spent away may be included.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            Section("History") {
                Picker("Show", selection: $historyFilter) {
                    ForEach(RecordOutcome.allCases, id: \.self) { filter in
                        Text(filter.title).tag(filter)
                    }
                }.accessibilityIdentifier("records-outcome")
                if attempts.isEmpty {
                    Text("No \(historyFilter.rawValue) sessions to show.")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("records-history-empty")
                }
            }
            if !attempts.isEmpty {
                Section("Recent sessions") {
                    ForEach(attempts) { record in
                        NavigationLink {
                            RecordDetailView(record: record)
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(record.finishedAt, style: .date)
                                    if let elapsed = record.elapsed {
                                        Text("Elapsed \(elapsed.formatted(.number.precision(.fractionLength(1)))) s")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    if record.outcome != .completed {
                                        Text(record.outcome.title).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Text("\(record.score) points").bold().monospacedDigit()
                            }
                        }
                        .accessibilityIdentifier("record-\(record.id.uuidString)")
                    }
                }
            }
            if !analytics.ranked.isEmpty {
                Section("Top scores") {
                    ForEach(Array(analytics.ranked.prefix(5).enumerated()), id: \.element.id) { index, entry in
                        HStack {
                            Text("#\(entry.rank)").bold().frame(width: 32, alignment: .leading)
                            Text(entry.record.finishedAt, style: .date).foregroundStyle(.secondary)
                            Spacer()
                            Text("\(entry.record.score)").bold().monospacedDigit()
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("top-score-\(index)")
                    }
                    Text("Tied scores share a rank; earlier sessions appear first.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Personal best over time") {
                    if analytics.progress.count > 1 {
                        Chart(analytics.progress) { point in
                            LineMark(x: .value("Date", point.record.finishedAt), y: .value("Best score", point.bestScore))
                            PointMark(x: .value("Date", point.record.finishedAt), y: .value("Best score", point.bestScore))
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 160)
                        .accessibilityLabel("Personal best over time")
                        .accessibilityIdentifier("records-progress-chart")
                    } else {
                        Text("Complete another session to see your progress.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if analytics.accuracyProgress.count > 1 {
                Section("Accuracy over time") {
                    Chart(analytics.accuracyProgress) { point in
                        LineMark(x: .value("Date", point.record.finishedAt), y: .value("Accuracy", point.value))
                        PointMark(x: .value("Date", point.record.finishedAt), y: .value("Accuracy", point.value))
                    }
                    .chartYScale(domain: 0...1)
                    .chartYAxis {
                        AxisMarks { value in
                            AxisValueLabel {
                                if let number = value.as(Double.self) { Text(number, format: .percent) }
                            }
                        }
                    }
                    .frame(height: 160)
                    .accessibilityLabel("Accuracy over time")
                    .accessibilityIdentifier("records-accuracy-chart")
                    Text("Sessions with measured answers only.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            if analytics.responseProgress.count > 1 {
                Section("Response time over time") {
                    Chart(analytics.responseProgress) { point in
                        LineMark(x: .value("Date", point.record.finishedAt), y: .value("Seconds", point.value))
                        PointMark(x: .value("Date", point.record.finishedAt), y: .value("Seconds", point.value))
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 160)
                    .accessibilityLabel("Average response time over time, in seconds")
                    .accessibilityIdentifier("records-response-chart")
                    Text("Average recorded answer time in each measured session. Lower is faster.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            if let completedToday = completedToday {
                Section("Today across all games") {
                    LabeledContent("Completed sessions", value: completedToday.count.formatted())
                    if completedToday.contains(where: { $0.elapsed != nil }) {
                        let duration = completedToday.compactMap(\.elapsed).reduce(0, +)
                        if duration.isFinite {
                            LabeledContent("Recorded time", value: "\((duration / 60).formatted(.number.precision(.fractionLength(1)))) min")
                        }
                    }
                }
            }
            Section("Backups") {
                NavigationLink("Export or import records") { RecordsBackupView() }
            }
        }
        .navigationTitle("Records")
        .onAppear { records.reload() }
        .onChange(of: game) { _, selected in
            difficulty = selected.defaultDifficulty
            selectedConfiguration = nil
        }
        .onChange(of: difficulty) { selectedConfiguration = nil }
    }

    private var completedToday: [SessionRecord]? {
        guard records.loadError == nil else { return nil }
        return records.records.filter { $0.outcome == .completed && Calendar.current.isDateInToday($0.finishedAt) }
    }
}

private extension RecordConfiguration {
    var historyTitle: String {
        let limit = durationLimit.map { " · \($0.formatted(.number)) s" } ?? ""
        return "\(mode)\(limit) · Rules \(rulesVersion)"
    }
}

private struct RecordDetailView: View {
    let record: SessionRecord

    var body: some View {
        List {
            Section("Session") {
                LabeledContent("Game", value: GameDescriptor.all.first { $0.id == record.configuration.game }?.title ?? "")
                LabeledContent("Difficulty", value: record.configuration.difficulty.rawValue.capitalized)
                LabeledContent("Finished", value: record.finishedAt.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("Outcome", value: record.outcome.title)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Outcome")
                    .accessibilityValue(record.outcome.title)
                    .accessibilityIdentifier("record-detail-outcome")
                LabeledContent("Score", value: record.score.formatted())
                if let elapsed = record.elapsed { LabeledContent("Elapsed", value: seconds(elapsed)) }
            }
            if record.correct != nil || record.incorrect != nil || record.averageResponseTime != nil {
                Section("Answer statistics") {
                    if let correct = record.correct { LabeledContent("Correct", value: correct.formatted()) }
                    if let incorrect = record.incorrect { LabeledContent("Incorrect", value: incorrect.formatted()) }
                    if let accuracy = record.accuracy {
                        LabeledContent("Accuracy", value: accuracy.formatted(.percent.precision(.fractionLength(1))))
                    }
                    if let responseTime = record.averageResponseTime {
                        LabeledContent("Average response", value: seconds(responseTime))
                    }
                }
            }
        }
        .navigationTitle("Session details")
    }

    private func seconds(_ time: TimeInterval) -> String {
        "\(time.formatted(.number.precision(.fractionLength(2)))) s"
    }
}
