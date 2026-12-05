import Foundation

public struct SnapshotArchiveEnvelope: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var snapshots: [DriveSnapshot]

    public init(schemaVersion: Int = 1, snapshots: [DriveSnapshot]) {
        self.schemaVersion = schemaVersion
        self.snapshots = snapshots
    }
}

public final class SnapshotHistoryStore {
    public let storageURL: URL
    private let maxSnapshotsPerDrive: Int

    public init(customURL: URL? = nil, maxSnapshotsPerDrive: Int = 180) {
        self.maxSnapshotsPerDrive = maxSnapshotsPerDrive
        if let customURL {
            self.storageURL = customURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            let folder = appSupport.appendingPathComponent("PulseDisk", isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            self.storageURL = folder.appendingPathComponent("snapshots.json")
        }
    }

    public func loadSnapshots() -> [DriveSnapshot] {
        guard let data = try? Data(contentsOf: storageURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let envelope = try? decoder.decode(SnapshotArchiveEnvelope.self, from: data) {
            return envelope.snapshots
        }
        if let legacyArray = try? decoder.decode([DriveSnapshot].self, from: data) {
            return legacyArray
        }
        return []
    }

    public func latestSnapshotsByIdentity() -> [String: DriveSnapshot] {
        var map: [String: DriveSnapshot] = [:]
        for snap in loadSnapshots() where !snap.isReferenceProfile {
            if let existing = map[snap.diskIdentity] {
                if snap.capturedAt > existing.capturedAt {
                    map[snap.diskIdentity] = snap
                }
            } else {
                map[snap.diskIdentity] = snap
            }
        }
        return map
    }

    @discardableResult
    public func recordSnapshots(_ incoming: [DriveSnapshot], forceAppend: Bool = false) -> [DriveSnapshot] {
        var existing = loadSnapshots()
        for snap in incoming where !snap.isReferenceProfile {
            let historyForDisk = existing
                .filter { $0.diskIdentity == snap.diskIdentity }
                .sorted { $0.capturedAt < $1.capturedAt }

            if !forceAppend, let last = historyForDisk.last {
                let elapsed = snap.capturedAt.timeIntervalSince(last.capturedAt)
                let bytesChanged = (snap.totalBytesWritten ?? 0) != (last.totalBytesWritten ?? 0)
                // Avoid spamming identical snapshots within 10 minutes unless user explicitly clicked "Save Snapshot"
                if elapsed < 600 && !bytesChanged && snap.overallHealthTier == last.overallHealthTier {
                    continue
                }
            }
            existing.append(snap)
        }

        // Trim per-drive history cap cleanly
        let grouped = Dictionary(grouping: existing, by: \.diskIdentity)
        var compacted: [DriveSnapshot] = []
        for (_, list) in grouped {
            let sorted = list.sorted { $0.capturedAt < $1.capturedAt }
            compacted.append(contentsOf: sorted.suffix(maxSnapshotsPerDrive))
        }
        compacted.sort { $0.capturedAt < $1.capturedAt }

        saveSnapshots(compacted)
        return compacted
    }

    public func saveSnapshots(_ snapshots: [DriveSnapshot]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let envelope = SnapshotArchiveEnvelope(schemaVersion: 1, snapshots: snapshots)
        guard let data = try? encoder.encode(envelope) else { return }
        let folder = storageURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: storageURL, options: .atomic)
    }
}
