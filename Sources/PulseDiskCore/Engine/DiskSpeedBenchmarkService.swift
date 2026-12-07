import Darwin
import Foundation

public enum BenchmarkStressSize: Int, CaseIterable, Identifiable, Codable, Sendable {
    case quick256MB = 256
    case standard1GB = 1024
    case sustained4GB = 4096

    public var id: Int { rawValue }

    public var displayTitle: String {
        switch self {
        case .quick256MB: return "256 MB (Quick)"
        case .standard1GB: return "1 GB (Standard)"
        case .sustained4GB: return "4 GB (Sustained)"
        }
    }

    public var totalBytes: UInt64 {
        UInt64(rawValue) * 1_048_576
    }

    public func wearImpactPercentText(ratedTBWBytes: UInt64) -> String {
        let denom = Double(max(ratedTBWBytes, 150_000_000_000_000))
        let pct = (Double(totalBytes) / denom) * 100.0
        if pct < 0.001 {
            return "< 0.001% of rated TBW"
        }
        return String(format: "%.4f%% of rated TBW", pct)
    }
}

public enum BenchmarkPhase: String, Sendable {
    case idle = "Ready"
    case writingSequential = "Sequential Write"
    case readingSequential = "Sequential Read"
    case random4K = "4K Random I/O"
    case cleaningUp = "Cleaning Temp File"
    case completed = "Completed"
    case cancelled = "Stopped"
    case failed = "Error"
}

public struct WorkloadReadinessItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let requirement: String
    public let passed: Bool

    public init(id: String, title: String, requirement: String, passed: Bool) {
        self.id = id
        self.title = title
        self.requirement = requirement
        self.passed = passed
    }
}

public struct DiskSpeedBenchmarkResult: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let targetVolumeName: String
    public let stressSizeMB: Int
    public let sequentialWriteMBps: Double
    public let sequentialReadMBps: Double
    public let random4KWriteMBps: Double
    public let random4KReadMBps: Double
    public let startTempCelsius: Int?
    public let endTempCelsius: Int?

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        targetVolumeName: String,
        stressSizeMB: Int,
        sequentialWriteMBps: Double,
        sequentialReadMBps: Double,
        random4KWriteMBps: Double,
        random4KReadMBps: Double,
        startTempCelsius: Int? = nil,
        endTempCelsius: Int? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.targetVolumeName = targetVolumeName
        self.stressSizeMB = stressSizeMB
        self.sequentialWriteMBps = sequentialWriteMBps
        self.sequentialReadMBps = sequentialReadMBps
        self.random4KWriteMBps = random4KWriteMBps
        self.random4KReadMBps = random4KReadMBps
        self.startTempCelsius = startTempCelsius
        self.endTempCelsius = endTempCelsius
    }

    public var workloadReadiness: [WorkloadReadinessItem] {
        [
            WorkloadReadinessItem(
                id: "4k-prores",
                title: "4K60 ProRes 422 HQ",
                requirement: "≥ 220 MB/s W/R",
                passed: sequentialWriteMBps >= 220 && sequentialReadMBps >= 220
            ),
            WorkloadReadinessItem(
                id: "8k-raw",
                title: "8K RAW 60fps Video",
                requirement: "≥ 900 MB/s W/R",
                passed: sequentialWriteMBps >= 900 && sequentialReadMBps >= 900
            ),
            WorkloadReadinessItem(
                id: "xcode-docker",
                title: "Xcode & Docker Parallel",
                requirement: "≥ 1,500 MB/s R · ≥ 60 MB/s 4K",
                passed: sequentialReadMBps >= 1500 && random4KReadMBps >= 60
            ),
            WorkloadReadinessItem(
                id: "llm-stream",
                title: "70B Local LLM Weights",
                requirement: "≥ 2,500 MB/s Read",
                passed: sequentialReadMBps >= 2500
            )
        ]
    }
}

public struct BenchmarkProgressUpdate: Sendable {
    public let phase: BenchmarkPhase
    public let progress: Double
    public let liveWriteMBps: Double
    public let liveReadMBps: Double
    public let liveRandom4KWriteMBps: Double
    public let liveRandom4KReadMBps: Double
}

public enum DiskBenchmarkError: Error, LocalizedError {
    case unsafeTargetDirectory(String)
    case insufficientFreeSpace(requiredBytes: UInt64, availableBytes: UInt64)
    case fileOpenFailed(Int32)
    case ioFailed(Int32)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .unsafeTargetDirectory(let p):
            return "Refused unsafe benchmark target directory: \(p)"
        case .insufficientFreeSpace(let req, let avail):
            return "Insufficient free space: need \(StorageFormatter.bytes(req)), only \(StorageFormatter.bytes(avail)) available."
        case .fileOpenFailed(let err):
            return "Could not create temporary benchmark file (errno \(err))."
        case .ioFailed(let err):
            return "Disk I/O error during benchmark (errno \(err))."
        case .cancelled:
            return "Benchmark stopped by user."
        }
    }
}

/// User-initiated, uncached (`F_NOCACHE`) Blackmagic-style sequential & 4K random disk speed benchmark.
/// Strictly isolated to an ordinary temporary file with guaranteed atomic cleanup on finish, stop, or quit.
public enum DiskSpeedBenchmarkService {
    private static let tempPrefix = "pulsedisk-bench-"

    /// Folder used when testing a drive by its mount point (e.g. "/Volumes/T7/.PulseDiskBenchmark").
    public static func benchmarkDirectory(onVolumeAt mountPath: String) -> URL {
        if mountPath == "/" { return defaultCacheDirectory() }
        return URL(fileURLWithPath: mountPath, isDirectory: true).appendingPathComponent(".PulseDiskBenchmark", isDirectory: true)
    }

    /// Name of the volume that actually holds `directory` (what the result is labelled with).
    public static func volumeName(containing directory: URL) -> String? {
        (try? directory.resourceValues(forKeys: [.volumeNameKey]))?.volumeName
    }

    public static func defaultCacheDirectory() -> URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = caches.appendingPathComponent("PulseDisk/Benchmark", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static func validateTargetDirectory(_ url: URL) throws {
        let path = url.standardizedFileURL.path
        let forbiddenPrefixes = ["/dev", "/System", "/usr", "/bin", "/sbin", "/private/etc"]
        for bad in forbiddenPrefixes {
            if path == bad || path.hasPrefix(bad + "/") {
                throw DiskBenchmarkError.unsafeTargetDirectory(path)
            }
        }
    }

    /// Crash-recovery and quit cleanup: removes any leftover `pulsedisk-bench-*.tmp` files.
    public static func cleanupStaleBenchmarkFiles(in directory: URL? = nil) {
        let dir = directory ?? defaultCacheDirectory()
        guard let items = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return
        }
        for item in items where item.lastPathComponent.hasPrefix(tempPrefix) && item.pathExtension == "tmp" {
            try? FileManager.default.removeItem(at: item)
        }
    }

    /// Runs an uncached sequential write, sequential read, and 4K random I/O benchmark.
    public static func runBenchmark(
        targetDirectory: URL? = nil,
        targetVolumeName: String = "Macintosh HD",
        stressSize: BenchmarkStressSize,
        startTempCelsius: Int? = nil,
        previousReadMBps: Double = 0,
        readCurrentTemp: (@Sendable () -> Int?)? = nil,
        shouldCancel: @escaping @Sendable () -> Bool,
        onProgress: @escaping @Sendable (BenchmarkProgressUpdate) -> Void
    ) throws -> DiskSpeedBenchmarkResult {
        let dir = targetDirectory ?? defaultCacheDirectory()
        try validateTargetDirectory(dir)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        // Ensure comfortable free space headroom (at least 2x stress size + 512 MB safety buffer)
        let requiredFree = stressSize.totalBytes * 2 + 512_000_000
        if let vals = try? dir.resourceValues(forKeys: [.volumeAvailableCapacityKey]) {
            let avail = UInt64(max(0, vals.volumeAvailableCapacity ?? 0))
            if avail > 0 && avail < requiredFree {
                throw DiskBenchmarkError.insufficientFreeSpace(requiredBytes: requiredFree, availableBytes: avail)
            }
        }

        let fileURL = dir.appendingPathComponent("\(tempPrefix)\(UUID().uuidString).tmp")
        let cPath = fileURL.path

        defer {
            _ = Darwin.unlink(cPath)
            if dir.lastPathComponent == ".PulseDiskBenchmark" {
                _ = Darwin.rmdir(dir.path) // only succeeds if empty; never removes user files
            }
        }

        let fd = Darwin.open(cPath, O_CREAT | O_RDWR | O_TRUNC, S_IRUSR | S_IWUSR)
        guard fd >= 0 else {
            throw DiskBenchmarkError.fileOpenFailed(errno)
        }
        defer {
            Darwin.close(fd)
        }

        // Disable macOS unified buffer cache so speeds reflect true physical NAND throughput!
        _ = fcntl(fd, F_NOCACHE, 1)

        // Use non-compressible deterministic pattern buffer (4 MB chunks) so APFS compression can't inflate speeds
        let chunkSize = 4 * 1_048_576
        let totalChunks = max(1, Int(stressSize.totalBytes / UInt64(chunkSize)))
        let writeBuf = UnsafeMutableRawPointer.allocate(byteCount: chunkSize, alignment: 4096)
        defer { writeBuf.deallocate() }

        let u64Ptr = writeBuf.bindMemory(to: UInt64.self, capacity: chunkSize / 8)
        var seed: UInt64 = 0x9E3779B97F4A7C15
        for i in 0..<(chunkSize / 8) {
            seed ^= seed << 13
            seed ^= seed >> 7
            seed ^= seed << 17
            u64Ptr[i] = seed
        }

        // Phase 1: Sequential Write (0.0 -> 0.45)
        let writeStart = CFAbsoluteTimeGetCurrent()
        var lastWriteEmit: CFAbsoluteTime = 0
        var writtenBytes: UInt64 = 0
        var seqWriteMBps = 0.0

        for idx in 0..<totalChunks {
            if shouldCancel() { throw DiskBenchmarkError.cancelled }
            // Stamp every 4 KiB block with its chunk index so no two blocks repeat
            // (controllers that compress or de-duplicate would otherwise report inflated speeds).
            for block in 0..<(chunkSize / 4096) {
                u64Ptr[block * 512] = UInt64(idx) &* 0x9E3779B97F4A7C15 ^ UInt64(block)
            }
            var remaining = chunkSize
            var offset = 0
            while remaining > 0 {
                let n = Darwin.write(fd, writeBuf.advanced(by: offset), remaining)
                if n <= 0 { throw DiskBenchmarkError.ioFailed(errno) }
                remaining -= n
                offset += n
            }
            writtenBytes += UInt64(chunkSize)
            let now = CFAbsoluteTimeGetCurrent()
            let elapsed = max(0.001, now - writeStart)
            seqWriteMBps = (Double(writtenBytes) / 1_000_000.0) / elapsed
            if idx == 0 || idx == totalChunks - 1 || (now - lastWriteEmit) >= 0.033 {
                lastWriteEmit = now
                onProgress(BenchmarkProgressUpdate(
                    phase: .writingSequential,
                    progress: 0.45 * Double(idx + 1) / Double(totalChunks),
                    liveWriteMBps: seqWriteMBps,
                    liveReadMBps: previousReadMBps,
                    liveRandom4KWriteMBps: 0,
                    liveRandom4KReadMBps: 0
                ))
            }
        }
        _ = Darwin.fsync(fd)
        let writeElapsed = max(0.001, CFAbsoluteTimeGetCurrent() - writeStart)
        seqWriteMBps = (Double(writtenBytes) / 1_000_000.0) / writeElapsed

        // Clean visual WRITE -> READ handshake (outside both timers so measured MB/s is 100% pure):
        // Lock final WRITE reading, illuminate READ dial at 0.0 MB/s, then sweep READ up from zero.
        onProgress(BenchmarkProgressUpdate(
            phase: .readingSequential,
            progress: 0.45,
            liveWriteMBps: seqWriteMBps,
            liveReadMBps: 0,
            liveRandom4KWriteMBps: 0,
            liveRandom4KReadMBps: 0
        ))
        if shouldCancel() { throw DiskBenchmarkError.cancelled }
        Thread.sleep(forTimeInterval: 0.22)
        if shouldCancel() { throw DiskBenchmarkError.cancelled }

        // Phase 2: Sequential Read (0.45 -> 0.85)
        _ = Darwin.lseek(fd, 0, SEEK_SET)
        let readBuf = UnsafeMutableRawPointer.allocate(byteCount: chunkSize, alignment: 4096)
        defer { readBuf.deallocate() }

        let readStart = CFAbsoluteTimeGetCurrent()
        var lastReadEmit: CFAbsoluteTime = 0
        var readBytes: UInt64 = 0
        var seqReadMBps = 0.0

        for idx in 0..<totalChunks {
            if shouldCancel() { throw DiskBenchmarkError.cancelled }
            var remaining = chunkSize
            var offset = 0
            while remaining > 0 {
                let n = Darwin.read(fd, readBuf.advanced(by: offset), remaining)
                if n <= 0 { throw DiskBenchmarkError.ioFailed(errno) }
                remaining -= n
                offset += n
            }
            readBytes += UInt64(chunkSize)
            let now = CFAbsoluteTimeGetCurrent()
            let elapsed = max(0.001, now - readStart)
            seqReadMBps = (Double(readBytes) / 1_000_000.0) / elapsed
            if idx == 0 || idx == totalChunks - 1 || (now - lastReadEmit) >= 0.033 {
                lastReadEmit = now
                onProgress(BenchmarkProgressUpdate(
                    phase: .readingSequential,
                    progress: 0.45 + 0.40 * Double(idx + 1) / Double(totalChunks),
                    liveWriteMBps: seqWriteMBps,
                    liveReadMBps: seqReadMBps,
                    liveRandom4KWriteMBps: 0,
                    liveRandom4KReadMBps: 0
                ))
            }
        }
        let readElapsed = max(0.001, CFAbsoluteTimeGetCurrent() - readStart)
        seqReadMBps = (Double(readBytes) / 1_000_000.0) / readElapsed

        // Phase 3: 4K random read & write at queue depth 1 (0.85 -> 0.98).
        // Time-boxed so fast and slow drives both get a stable sample; every I/O result is checked.
        let block4K = 4096
        let maxOffsetBlocks = max(1, Int(writtenBytes / UInt64(block4K)) - 1)
        let phaseBudget: CFAbsoluteTime = 1.5
        let minOps = 500
        let maxOps = 50_000
        var rng: UInt64 = 0x123456789ABCDEF1
        func nextOffset() -> off_t {
            rng = rng &* 6364136223846793005 &+ 1442695040888963407
            return off_t(Int((rng >> 11) % UInt64(maxOffsetBlocks)) * block4K)
        }

        var readOps = 0
        let randReadStart = CFAbsoluteTimeGetCurrent()
        while readOps < maxOps && (readOps < minOps || CFAbsoluteTimeGetCurrent() - randReadStart < phaseBudget) {
            if readOps % 250 == 0 && shouldCancel() { throw DiskBenchmarkError.cancelled }
            let n = Darwin.pread(fd, readBuf, block4K, nextOffset())
            if n != block4K { throw DiskBenchmarkError.ioFailed(n < 0 ? errno : EIO) }
            readOps += 1
        }
        let randReadElapsed = max(0.001, CFAbsoluteTimeGetCurrent() - randReadStart)
        let rand4KReadMBps = (Double(readOps * block4K) / 1_000_000.0) / randReadElapsed

        onProgress(BenchmarkProgressUpdate(
            phase: .random4K,
            progress: 0.92,
            liveWriteMBps: seqWriteMBps,
            liveReadMBps: seqReadMBps,
            liveRandom4KWriteMBps: 0,
            liveRandom4KReadMBps: rand4KReadMBps
        ))

        var writeOps = 0
        let randWriteStart = CFAbsoluteTimeGetCurrent()
        while writeOps < maxOps && (writeOps < minOps || CFAbsoluteTimeGetCurrent() - randWriteStart < phaseBudget) {
            if writeOps % 250 == 0 && shouldCancel() { throw DiskBenchmarkError.cancelled }
            let n = Darwin.pwrite(fd, writeBuf, block4K, nextOffset())
            if n != block4K { throw DiskBenchmarkError.ioFailed(n < 0 ? errno : EIO) }
            writeOps += 1
        }
        _ = Darwin.fsync(fd) // count the flush, like the sequential write phase
        let randWriteElapsed = max(0.001, CFAbsoluteTimeGetCurrent() - randWriteStart)
        let rand4KWriteMBps = (Double(writeOps * block4K) / 1_000_000.0) / randWriteElapsed

        onProgress(BenchmarkProgressUpdate(
            phase: .cleaningUp,
            progress: 0.98,
            liveWriteMBps: seqWriteMBps,
            liveReadMBps: seqReadMBps,
            liveRandom4KWriteMBps: rand4KWriteMBps,
            liveRandom4KReadMBps: rand4KReadMBps
        ))

        let endTemp = readCurrentTemp?()
        return DiskSpeedBenchmarkResult(
            targetVolumeName: volumeName(containing: dir) ?? targetVolumeName,
            stressSizeMB: stressSize.rawValue,
            sequentialWriteMBps: seqWriteMBps,
            sequentialReadMBps: seqReadMBps,
            random4KWriteMBps: rand4KWriteMBps,
            random4KReadMBps: rand4KReadMBps,
            startTempCelsius: startTempCelsius,
            endTempCelsius: endTemp
        )
    }
}
