import Foundation

/// Writes the store's files on one background queue, so a click or keystroke never waits for the disk.
///
/// Saves coalesce: if several changes land while a write is waiting, only the newest state is written
/// (older states are already out of date). Every file write the app makes (saves and daily backups)
/// goes through the same serial queue, so they happen in the order they were asked for.
final class FileSaver: @unchecked Sendable {
    static let queue = DispatchQueue(label: "com.amalmehta.SuperSimpleTodo.files", qos: .userInitiated)

    private let lock = NSLock()
    private var pending: (write: () throws -> Void, done: (Error?) -> Void)?

    /// Queues a write. A write still waiting its turn is replaced by this one.
    func save(_ write: @escaping () throws -> Void, done: @escaping (Error?) -> Void) {
        lock.lock()
        let alreadyQueued = pending != nil
        pending = (write, done)
        lock.unlock()
        guard !alreadyQueued else { return }
        Self.queue.async { [self] in
            lock.lock()
            let job = pending
            pending = nil
            lock.unlock()
            guard let job else { return }
            do {
                try job.write()
                job.done(nil)
            } catch {
                job.done(error)
            }
        }
    }

    /// Waits until every queued write has finished: before quitting, before reading the files again,
    /// and in tests.
    static func flush() { queue.sync {} }
}

/// A copy of everything, once a day, in a Backups folder next to the data: the same file File ▸ Export…
/// writes, so File ▸ Import… (Replace) restores it. The newest `keep` are kept.
enum DailyBackup {
    static let keep = 14
    static let prefix = "Super Simple Todo "

    static func folder(for dataFile: URL) -> URL {
        dataFile.deletingLastPathComponent().appendingPathComponent("Backups", isDirectory: true)
    }

    /// "Super Simple Todo 2026-12-02.json" for the day key "2026-12-02".
    static func fileName(forDay day: String) -> String { prefix + day + ".json" }

    /// The day key in a backup's name, or nil for any other file (which is never touched).
    static func day(inFileName name: String) -> String? {
        guard name.hasPrefix(prefix), name.hasSuffix(".json") else { return nil }
        let day = name.dropFirst(prefix.count).dropLast(5)
        let parts = day.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.map(\.count) == [4, 2, 2], parts.allSatisfy({ $0.allSatisfy(\.isNumber) }) else { return nil }
        return String(day)
    }

    /// Backup files in the folder, oldest first (the date in the name sorts them).
    static func files(in folder: URL) -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { day(inFileName: $0) != nil }.sorted().map { folder.appendingPathComponent($0) }
    }

    /// Writes the day's backup unless one exists, then deletes all but the newest `keep`.
    /// Returns true if it wrote one. Call on `FileSaver.queue`.
    @discardableResult
    static func write(_ backup: Backup, day: String, to folder: URL) throws -> Bool {
        let url = folder.appendingPathComponent(fileName(forDay: day))
        guard !FileManager.default.fileExists(atPath: url.path) else { return false }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try backup.encoded().write(to: url, options: .atomic)
        for old in files(in: folder).dropLast(keep) {
            try? FileManager.default.removeItem(at: old)
        }
        return true
    }
}
