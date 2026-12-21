import Foundation

/// Detects when the main thread stops responding and saves a stack sample of the whole app to
/// ~/Library/Logs/NinetyEight/hang-<time>.txt (once per freeze), so hangs can be diagnosed.
final class StallWatchdog: @unchecked Sendable {
    static let shared = StallWatchdog()
    private let queue = DispatchQueue(label: "ninetyeight.watchdog", qos: .utility)
    private var lastPong = Date()
    private var reported = false
    private let lock = NSLock()

    static var logDirectory: URL {
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Logs/NinetyEight", isDirectory: true)
    }

    func start(threshold: TimeInterval = 3) {
        try? FileManager.default.createDirectory(at: Self.logDirectory, withIntermediateDirectories: true)
        tick(threshold)
    }

    private func tick(_ threshold: TimeInterval) {
        DispatchQueue.main.async { [self] in lock.lock(); lastPong = Date(); lock.unlock() }
        queue.asyncAfter(deadline: .now() + 1) { [self] in
            lock.lock(); let silent = Date().timeIntervalSince(lastPong); lock.unlock()
            if silent > threshold, !reported {
                reported = true
                report(seconds: silent)
            } else if silent < 1.5 {
                reported = false
            }
            tick(threshold)
        }
    }

    private func report(seconds: TimeInterval) {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let url = Self.logDirectory.appendingPathComponent("hang-\(f.string(from: Date())).txt")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/sample")
        p.arguments = [String(ProcessInfo.processInfo.processIdentifier), "2", "-file", url.path]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
        log.error("main thread unresponsive for \(Int(seconds)) s; sampling to \(url.path, privacy: .public)")
    }
}
