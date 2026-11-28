import SwiftUI
import UniformTypeIdentifiers

private struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct RecordsBackupView: View {
    private enum ImportMode { case merge, replace }

    private struct Replacement {
        let data: Data
        let count: Int
    }

    @EnvironmentObject private var records: RecordsManager
    @State private var document: BackupDocument?
    @State private var exporting = false
    @State private var importing = false
    @State private var importMode: ImportMode = .merge
    @State private var confirmReplacement = false
    @State private var replacement: Replacement?
    @State private var confirmReset = false
    @State private var message: String?

    var body: some View {
        Form {
            Section("Your records") {
                Text("Export a JSON copy of your saved sessions. Import adds new sessions and keeps existing ones. If an ID conflicts, nothing is imported. Backup files are limited to 10 MB.")
                Button("Export backup") {
                    do {
                        document = BackupDocument(data: try records.exportBackup())
                        exporting = true
                    } catch { message = "Could not prepare the backup. Check that your records are saved and try again." }
                }
                Button("Import backup") {
                    importMode = .merge
                    importing = true
                }
            }
            Section("Manage history") {
                Button("Replace from backup", role: .destructive) {
                    importMode = .replace
                    importing = true
                }
                Button("Reset all records", role: .destructive) { confirmReset = true }
                    .disabled(records.records.isEmpty || records.loadError != nil)
            }
            if let message { Section { Text(message) } }
        }
        .navigationTitle("Records backup")
        .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                      defaultFilename: "MindSprint-records") { result in
            switch result {
            case .success: message = "Backup exported."
            case .failure: message = "Could not export the backup. Please try again."
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let data = try RecordBackup.readFile(at: url)
                if importMode == .replace {
                    guard records.loadError == nil, records.pendingCount == 0 else { throw RecordBackupError.unsavedRecords }
                    let sessions = try RecordBackup.decode(data)
                    replacement = Replacement(data: data, count: Set(sessions.map(\.id)).count)
                    confirmReplacement = true
                } else {
                    let count = try records.importBackup(data)
                    message = "Imported \(count) new \(count == 1 ? "session" : "sessions"). Existing sessions were kept."
                }
            } catch {
                message = "Import could not be completed. Check the file and your records, save any pending results, and try again."
            }
        }
        .alert("Replace all records?", isPresented: $confirmReplacement, presenting: replacement) { staged in
            Button("Replace records", role: .destructive) {
                defer { replacement = nil }
                do {
                    let count = try records.importBackup(staged.data, replacingExisting: true)
                    message = "Restored \(count) \(count == 1 ? "session" : "sessions") from the backup."
                } catch {
                    message = "Records could not be replaced. Check that pending results are saved and try again."
                }
            }
            Button("Cancel", role: .cancel) { replacement = nil }
        } message: { staged in
            Text("This deletes all current sessions and restores \(staged.count) from the chosen backup.")
        }
        .confirmationDialog("Delete all saved sessions?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Delete all records", role: .destructive) {
                do {
                    try records.resetHistory()
                    message = "All records were deleted."
                } catch {
                    message = "Records could not be deleted. Check that pending results are saved and try again."
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This removes your scores and session history for every game. Export a backup first if you want to keep a copy.")
        }
    }
}
