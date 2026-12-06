import Foundation
import SwiftUI
import UIKit

/// Single extraction job that lives for the whole process (port of Engine.kt).
final class ExtractEngine: ObservableObject {
    enum State { case idle, running, done, failed, cancelled }

    @Published var state: State = .idle
    @Published var phase = ""
    @Published var file = ""
    @Published var fileSize: Int64 = 0
    @Published var index = 0
    @Published var count = 0
    @Published var doneBytes: Int64 = 0
    @Published var totalBytes: Int64 = 0
    @Published var percent = 0
    @Published var elapsed: TimeInterval = 0
    @Published var errorText = ""
    @Published var resultPath = ""

    private var cancelFlag = false
    private let lock = NSLock()
    private var startDate = Date()
    private var timer: Timer?
    private var bgTask: UIBackgroundTaskIdentifier = .invalid
    private var lowStorage = false

    var isRunning: Bool { state == .running }

    func cancel() {
        lock.lock(); cancelFlag = true; lock.unlock()
    }

    private var isCancelled: Bool {
        lock.lock(); defer { lock.unlock() }
        return cancelFlag
    }

    func reset() {
        guard !isRunning else { return }
        state = .idle
        phase = ""; file = ""; fileSize = 0; index = 0; count = 0
        doneBytes = 0; totalBytes = 0; percent = 0; elapsed = 0
        errorText = ""; resultPath = ""
    }

    /// ETA text based on average speed so far.
    var etaText: String {
        guard totalBytes > 0, doneBytes > 0, elapsed > 1 else { return "" }
        let speed = Double(doneBytes) / elapsed
        let left = Double(totalBytes - doneBytes) / max(speed, 1)
        return "\(Format.bytes(Int64(speed)))/s · about \(Format.clock(left)) left"
    }

    /// - Parameters:
    ///   - pkgURL: security-scoped URL of the .pkg (access must already be started by the caller).
    ///   - outDir: base output directory (a security-scoped access must already be started if custom).
    func start(pkgURL: URL, outDir: URL) {
        guard !isRunning else { return }
        reset()
        lock.lock(); cancelFlag = false; lock.unlock()
        lowStorage = false
        state = .running
        startDate = Date()
        phase = "Reading package…"

        UIApplication.shared.isIdleTimerDisabled = true
        bgTask = UIApplication.shared.beginBackgroundTask(withName: "pkg-extract") { [weak self] in
            // iOS gives only a short grace period in the background; nothing to do but let it expire.
            guard let self = self else { return }
            UIApplication.shared.endBackgroundTask(self.bgTask)
            self.bgTask = .invalid
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self, self.isRunning else { return }
            self.elapsed = Date().timeIntervalSince(self.startDate)
        }

        let pkgPath = pkgURL.path
        let outPath = outDir.path

        // Big stack, like the Android version (64 MB).
        let thread = Thread { [weak self] in
            guard let self = self else { return }
            try? FileManager.default.createDirectory(atPath: outPath, withIntermediateDirectories: true)

            let watchdog = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
            watchdog.schedule(deadline: .now() + 2, repeating: 2)
            watchdog.setEventHandler { [weak self] in
                guard let self = self else { return }
                if let free = Format.freeBytes(at: URL(fileURLWithPath: outPath)),
                   free < 300 * 1024 * 1024, !self.isCancelled {
                    self.lowStorage = true
                    self.cancel()
                }
            }
            watchdog.resume()

            var err = PKGExtractor.extractPackage(atPath: pkgPath, toDirectory: outPath) { pct, msg in
                self.handle(percent: Int(pct), message: msg)
                return !self.isCancelled
            }
            watchdog.cancel()
            if self.lowStorage && err == "Cancelled" { err = "Stopped: storage almost full" }

            DispatchQueue.main.async {
                self.finish(error: err)
            }
        }
        thread.stackSize = 64 * 1024 * 1024
        thread.qualityOfService = .userInitiated
        thread.name = "extract"
        thread.start()
    }

    private var lastPublish = Date.distantPast

    private func handle(percent p: Int, message msg: String) {
        if msg.hasPrefix("F\t") {
            let a = msg.components(separatedBy: "\t")
            guard a.count >= 7 else { return }
            let name = a[1]
            let size = Int64(a[2]) ?? 0
            let idx = Int(a[3]) ?? 0, cnt = Int(a[4]) ?? 0
            let done = Int64(a[5]) ?? 0, total = Int64(a[6]) ?? 0
            let pct = total > 0 ? Int(done * 100 / total) : p
            // The native side calls this once per file; publish at most ~10x per second.
            let now = Date()
            if now.timeIntervalSince(lastPublish) < 0.1 && idx != cnt { return }
            lastPublish = now
            DispatchQueue.main.async {
                self.file = name; self.fileSize = size
                self.index = idx; self.count = cnt
                self.doneBytes = done; self.totalBytes = total
                self.percent = pct
            }
        } else if msg.hasPrefix("D\t") {
            let path = String(msg.dropFirst(2))
            DispatchQueue.main.async { self.resultPath = path }
        } else {
            DispatchQueue.main.async { self.phase = msg }
        }
    }

    private func finish(error err: String) {
        timer?.invalidate(); timer = nil
        elapsed = Date().timeIntervalSince(startDate)
        UIApplication.shared.isIdleTimerDisabled = false
        if bgTask != .invalid {
            UIApplication.shared.endBackgroundTask(bgTask)
            bgTask = .invalid
        }
        if err.isEmpty {
            percent = 100
            doneBytes = totalBytes
            state = .done
        } else if err == "Cancelled" {
            state = .cancelled
        } else {
            errorText = err
            state = .failed
        }
    }
}

enum Format {
    static func bytes(_ n: Int64) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f.string(fromByteCount: n)
    }

    static func clock(_ seconds: TimeInterval) -> String {
        let s = Int(max(0, seconds))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }

    static func freeBytes(at url: URL) -> Int64? {
        var u = url
        while !FileManager.default.fileExists(atPath: u.path), u.pathComponents.count > 1 {
            u.deleteLastPathComponent()
        }
        if let v = try? u.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let c = v.volumeAvailableCapacityForImportantUsage {
            return c
        }
        if let a = try? FileManager.default.attributesOfFileSystem(forPath: u.path),
           let n = a[.systemFreeSize] as? NSNumber {
            return n.int64Value
        }
        return nil
    }

    static func totalBytes(at url: URL) -> Int64? {
        if let a = try? FileManager.default.attributesOfFileSystem(forPath: url.path),
           let n = a[.systemSize] as? NSNumber {
            return n.int64Value
        }
        return nil
    }
}
