import Foundation
import SQLite3

enum RecordStoreError: Error {
    case database(String)
    case unsupportedSchema(Int32)
    case invalidRecord
}

// One instance is used on one thread at a time. Callers handle failures rather
// than silently losing records or replacing a database from a newer version.
final class RecordStore {
    private var database: OpaquePointer?
    private let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    private static let schemaVersion: Int32 = 2

    init(url: URL) throws {
        let result = sqlite3_open_v2(url.path, &database, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil)
        guard result == SQLITE_OK else {
            let message = database.map { String(cString: sqlite3_errmsg($0)) } ?? "Unable to open database"
            if let database { sqlite3_close(database) }
            database = nil
            throw RecordStoreError.database(message)
        }
        do { try prepareSchema() } catch {
            if let database { sqlite3_close(database) }
            database = nil
            throw error
        }
    }

    deinit { if let database { sqlite3_close(database) } }

    private func prepareSchema() throws {
        guard try readSchemaVersion() != Self.schemaVersion else { return }
        try execute("BEGIN IMMEDIATE TRANSACTION")
        do {
            // Read again while holding the write lock. Another connection may have migrated it.
            switch try readSchemaVersion() {
            case 0:
                try execute("CREATE TABLE session_records (id TEXT PRIMARY KEY NOT NULL, payload BLOB NOT NULL, finished_at REAL NOT NULL)")
                try createHistoryIndex()
            case 1:
                try migrateHistoryIndex()
            default:
                break
            }
            try execute("PRAGMA user_version = \(Self.schemaVersion)")
            try execute("COMMIT")
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    private func readSchemaVersion() throws -> Int32 {
        guard let database else { throw RecordStoreError.database("Database is closed") }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, "PRAGMA user_version", -1, &statement, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { throw failure() }
        let version = sqlite3_column_int(statement, 0)
        guard version >= 0, version <= Self.schemaVersion else { throw RecordStoreError.unsupportedSchema(version) }
        return version
    }

    private func migrateHistoryIndex() throws {
        guard let database else { throw RecordStoreError.database("Database is closed") }
        let records = try readRecords("SELECT id, payload FROM session_records")
        try execute("ALTER TABLE session_records ADD COLUMN finished_at REAL NOT NULL DEFAULT 0")
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, "UPDATE session_records SET finished_at = ? WHERE id = ?", -1, &statement, nil) == SQLITE_OK else {
            throw failure()
        }
        defer { sqlite3_finalize(statement) }
        for record in records {
            guard sqlite3_bind_double(statement, 1, record.finishedAt.timeIntervalSinceReferenceDate) == SQLITE_OK,
                  sqlite3_bind_text(statement, 2, record.id.uuidString, -1, transient) == SQLITE_OK,
                  sqlite3_step(statement) == SQLITE_DONE,
                  sqlite3_changes(database) == 1,
                  sqlite3_reset(statement) == SQLITE_OK else { throw failure() }
        }
        try createHistoryIndex()
    }

    private func createHistoryIndex() throws {
        try execute("CREATE INDEX session_records_history ON session_records (finished_at DESC, id ASC)")
    }

    func insert(_ record: SessionRecord) throws {
        _ = try write(record, ignoringDuplicateID: false)
    }

    private func write(_ record: SessionRecord, ignoringDuplicateID: Bool) throws -> Bool {
        guard record.isValid else { throw RecordStoreError.invalidRecord }
        guard let database else { throw RecordStoreError.database("Database is closed") }
        let payload = try JSONEncoder().encode(record)
        var statement: OpaquePointer?
        let insert = "INSERT INTO session_records (id, payload, finished_at) VALUES (?, ?, ?)"
        let sql = ignoringDuplicateID ? insert + " ON CONFLICT(id) DO NOTHING" : insert
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(statement) }
        guard sqlite3_bind_text(statement, 1, record.id.uuidString, -1, transient) == SQLITE_OK else { throw failure() }
        let bound = payload.withUnsafeBytes { buffer in
            sqlite3_bind_blob(statement, 2, buffer.baseAddress, Int32(buffer.count), transient)
        }
        guard bound == SQLITE_OK,
              sqlite3_bind_double(statement, 3, record.finishedAt.timeIntervalSinceReferenceDate) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_DONE else { throw failure() }
        return sqlite3_changes(database) == 1
    }

    // Retrying the same finished session is harmless; a conflicting payload
    // with the same identifier is never silently substituted.
    @discardableResult
    func insertOnce(_ record: SessionRecord) throws -> Bool {
        if try write(record, ignoringDuplicateID: true) { return true }
        let existing = try readRecords("SELECT id, payload FROM session_records WHERE id = ?", id: record.id).first
        guard existing == record else { throw RecordStoreError.invalidRecord }
        return false
    }

    // Merge or replace atomically. Identical IDs are skipped and conflicting
    // IDs reject the entire import.
    func importRecords(_ imported: [SessionRecord], replacingExisting: Bool = false) throws -> (added: Int, records: [SessionRecord]) {
        try execute("BEGIN IMMEDIATE TRANSACTION")
        do {
            if replacingExisting { try execute("DELETE FROM session_records") }
            var existing = Dictionary(uniqueKeysWithValues: try allRecords().map { ($0.id, $0) })
            var count = 0
            for record in imported {
                guard record.isValid else { throw RecordStoreError.invalidRecord }
                if let prior = existing[record.id] {
                    guard prior == record else { throw RecordBackupError.conflictingRecord }
                    continue
                }
                try insert(record)
                existing[record.id] = record
                count += 1
            }
            let records = try allRecords()
            try execute("COMMIT")
            return (count, records)
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    func allRecords() throws -> [SessionRecord] {
        try readRecords("SELECT id, payload FROM session_records ORDER BY finished_at DESC, id ASC")
    }

    private func readRecords(_ sql: String, id: UUID? = nil) throws -> [SessionRecord] {
        guard let database else { throw RecordStoreError.database("Database is closed") }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(statement) }
        if let id, sqlite3_bind_text(statement, 1, id.uuidString, -1, transient) != SQLITE_OK { throw failure() }
        var records: [SessionRecord] = []
        while true {
            let step = sqlite3_step(statement)
            if step == SQLITE_DONE { break }
            guard step == SQLITE_ROW, let storedID = sqlite3_column_text(statement, 0),
                  let bytes = sqlite3_column_blob(statement, 1) else { throw failure() }
            let length = Int(sqlite3_column_bytes(statement, 1))
            let record = try JSONDecoder().decode(SessionRecord.self, from: Data(bytes: bytes, count: length))
            guard record.isValid, String(cString: storedID) == record.id.uuidString else { throw RecordStoreError.invalidRecord }
            records.append(record)
        }
        return records
    }

    private func execute(_ sql: String) throws {
        guard let database else { throw RecordStoreError.database("Database is closed") }
        guard sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK else { throw failure() }
    }

    private func failure() -> RecordStoreError {
        .database(database.map { String(cString: sqlite3_errmsg($0)) } ?? "Database is closed")
    }
}
