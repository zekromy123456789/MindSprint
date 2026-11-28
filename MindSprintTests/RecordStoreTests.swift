import XCTest
import SQLite3
@testable import MindSprint

final class RecordStoreTests: XCTestCase {
    private func temporaryDatabase() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        return directory.appendingPathComponent("records.sqlite")
    }

    private func config(_ difficulty: Difficulty = .classic, mode: String = "standard", duration: TimeInterval? = 30) -> RecordConfiguration {
        RecordConfiguration(game: .letterSpeed, difficulty: difficulty, mode: mode, rulesVersion: 1, durationLimit: duration)
    }

    func testRecordsSurviveReopeningAndRemainSorted() throws {
        let url = try temporaryDatabase()
        let older = SessionRecord(configuration: config(), outcome: .completed,
                                  finishedAt: Date(timeIntervalSince1970: 100), score: 20,
                                  elapsed: 12, correct: 3, incorrect: 1, responseTimes: [1.5, 2])
        let newer = SessionRecord(configuration: config(.expert), outcome: .abandoned,
                                  finishedAt: Date(timeIntervalSince1970: 200), score: 50)
        do {
            let store = try RecordStore(url: url)
            try store.insert(older)
            try store.insert(newer)
        }
        let reopened = try RecordStore(url: url)
        XCTAssertEqual(try reopened.allRecords(), [newer, older])
    }

    func testSummarySeparatesDifficultyModeAndDurationAndExcludesNonCompleted() {
        let base = config()
        let records = [
            SessionRecord(configuration: base, outcome: .completed, score: 10),
            SessionRecord(configuration: base, outcome: .completed, score: 30),
            SessionRecord(configuration: base, outcome: .abandoned, score: 300),
            SessionRecord(configuration: base, outcome: .invalid, score: 400),
            SessionRecord(configuration: config(.expert), outcome: .completed, score: 200),
            SessionRecord(configuration: config(mode: "practice"), outcome: .completed, score: 250),
            SessionRecord(configuration: config(duration: 60), outcome: .completed, score: 275)
        ]
        let summary = RecordSummary(records: records, configuration: base)
        XCTAssertEqual(summary.completedCount, 2)
        XCTAssertEqual(summary.bestScore, 30)
        XCTAssertEqual(summary.averageScore, 20)
        let empty = RecordSummary(records: [], configuration: base)
        XCTAssertNil(empty.bestScore)
        XCTAssertNil(empty.averageScore)
    }

    func testRejectsInvalidAndDuplicateWithoutOverwriting() throws {
        let store = try RecordStore(url: temporaryDatabase())
        let id = UUID()
        let original = SessionRecord(id: id, configuration: config(), outcome: .completed, score: 42)
        try store.insert(original)
        XCTAssertThrowsError(try store.insert(SessionRecord(id: id, configuration: config(), outcome: .completed, score: 99)))
        XCTAssertThrowsError(try store.insert(SessionRecord(configuration: config(), outcome: .completed, score: 0, elapsed: -1)))
        XCTAssertThrowsError(try store.insert(SessionRecord(configuration: config(), outcome: .completed, score: 0, responseTimes: [.infinity])))
        XCTAssertEqual(try store.allRecords(), [original])
    }

    func testVersionOneUpgradePreservesHistoryAndAcceptsNewRecords() throws {
        let url = try temporaryDatabase()
        let date = Date(timeIntervalSince1970: 100)
        let legacy = SessionRecord(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            configuration: config(), outcome: .completed, finishedAt: date, score: 12)
        let measured = SessionRecord(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
            configuration: config(.expert), outcome: .abandoned, finishedAt: date, score: -3,
            elapsed: 15, correct: 1, incorrect: 2, responseTimes: [1.25, 2.5])
        try createVersionOneDatabase(at: url, records: [measured, legacy])
        let newest = SessionRecord(configuration: config(), outcome: .completed,
            finishedAt: date.addingTimeInterval(1), score: 22)
        do {
            let store = try RecordStore(url: url)
            XCTAssertEqual(try store.allRecords(), [legacy, measured])
            XCTAssertFalse(try store.insertOnce(legacy))
            XCTAssertTrue(try store.insertOnce(newest))
            let conflict = SessionRecord(id: legacy.id, configuration: config(), outcome: .completed,
                finishedAt: date, score: 99)
            XCTAssertThrowsError(try store.insertOnce(conflict))
        }
        XCTAssertEqual(try RecordStore(url: url).allRecords(), [newest, legacy, measured])
        try withDatabase(at: url) { db in
            XCTAssertEqual(try integer(db, "PRAGMA user_version"), 2)
            XCTAssertEqual(try integer(db, "SELECT count(*) FROM pragma_index_list('session_records') WHERE name = 'session_records_history'"), 1)
        }
    }

    func testFailedUpgradeRollsBackSchemaAndLeavesOriginalRecords() throws {
        let url = try temporaryDatabase()
        let legacy = SessionRecord(configuration: config(), outcome: .completed, score: 42)
        try createVersionOneDatabase(at: url, records: [legacy])
        try withDatabase(at: url) { db in
            // An index name collision fails the migration after the new column has been populated.
            XCTAssertEqual(sqlite3_exec(db, "CREATE INDEX session_records_history ON session_records (id)", nil, nil, nil), SQLITE_OK)
        }
        XCTAssertThrowsError(try RecordStore(url: url))
        try withDatabase(at: url) { db in
            XCTAssertEqual(try integer(db, "PRAGMA user_version"), 1)
            XCTAssertEqual(try integer(db, "SELECT count(*) FROM pragma_table_info('session_records') WHERE name = 'finished_at'"), 0)
            XCTAssertEqual(try integer(db, "SELECT count(*) FROM session_records"), 1)
            XCTAssertEqual(sqlite3_exec(db, "DROP INDEX session_records_history", nil, nil, nil), SQLITE_OK)
        }
        XCTAssertEqual(try RecordStore(url: url).allRecords(), [legacy])
    }

    private func createVersionOneDatabase(at url: URL, records: [SessionRecord]) throws {
        try withDatabase(at: url) { db in
            XCTAssertEqual(sqlite3_exec(db, "CREATE TABLE session_records (id TEXT PRIMARY KEY NOT NULL, payload BLOB NOT NULL)", nil, nil, nil), SQLITE_OK)
            XCTAssertEqual(sqlite3_exec(db, "PRAGMA user_version = 1", nil, nil, nil), SQLITE_OK)
            for record in records {
                let payload = try JSONEncoder().encode(record).map { String(format: "%02x", $0) }.joined()
                let sql = "INSERT INTO session_records (id, payload) VALUES ('\(record.id.uuidString)', X'\(payload)')"
                XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK)
            }
        }
    }

    private func withDatabase(at url: URL, _ run: (OpaquePointer) throws -> Void) throws {
        var db: OpaquePointer?
        let result = sqlite3_open(url.path, &db)
        XCTAssertEqual(result, SQLITE_OK)
        defer { if let db { sqlite3_close(db) } }
        try run(XCTUnwrap(db))
    }

    private func integer(_ db: OpaquePointer, _ sql: String) throws -> Int32 {
        var statement: OpaquePointer?
        let result = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
        defer { sqlite3_finalize(statement) }
        XCTAssertEqual(result, SQLITE_OK)
        let query = try XCTUnwrap(statement)
        XCTAssertEqual(sqlite3_step(query), SQLITE_ROW)
        return sqlite3_column_int(query, 0)
    }

    func testFutureSchemaIsRejectedWithoutChangingVersion() throws {
        let url = try temporaryDatabase()
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(db, "PRAGMA user_version = 99", nil, nil, nil), SQLITE_OK)
        XCTAssertEqual(sqlite3_close(db), SQLITE_OK)
        XCTAssertThrowsError(try RecordStore(url: url)) { error in
            guard let storeError = error as? RecordStoreError, case .unsupportedSchema(99) = storeError else {
                XCTFail("Unexpected error: \(error)"); return
            }
        }
        db = nil
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        var stmt: OpaquePointer?
        XCTAssertEqual(sqlite3_prepare_v2(db, "PRAGMA user_version", -1, &stmt, nil), SQLITE_OK)
        XCTAssertEqual(sqlite3_step(stmt), SQLITE_ROW)
        XCTAssertEqual(sqlite3_column_int(stmt, 0), 99)
        sqlite3_finalize(stmt)
        sqlite3_close(db)
    }
}
