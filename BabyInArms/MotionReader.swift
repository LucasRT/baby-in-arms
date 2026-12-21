import BabyInArmsCore
import CoreMotion
import Foundation

/// Reads gravity and user acceleration at 25 Hz and feeds the squat detector.
@MainActor
final class MotionReader {
    private let manager = CMMotionManager()
    private var detector = SquatDetector()
    private var hasData = false
    private var onUpdate: ((SquatSummary) -> Void)?
    private var recording: [(time: TimeInterval, gravity: Vector3, accel: Vector3)] = []
    private var isRecording = false
    private var samples = 0
    private var firstTime: TimeInterval?
    private var lastTime: TimeInterval?
    private var longestGap: TimeInterval = 0
    private var gapTotal: TimeInterval = 0
    private var startedAt = Date.now

    func start(onUpdate: @escaping (SquatSummary) -> Void) {
        detector = SquatDetector()
        hasData = false
        recording = []
        samples = 0
        firstTime = nil
        lastTime = nil
        longestGap = 0
        gapTotal = 0
        startedAt = .now
        #if DEBUG
        isRecording = UserDefaults.standard.object(forKey: SettingsKey.recordSensors) as? Bool ?? true
        #endif
        self.onUpdate = onUpdate

        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 25
        // Delivered on the main queue, so it is safe to assume the main actor.
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let gravity = Vector3(motion.gravity.x, motion.gravity.y, motion.gravity.z)
            let a = motion.userAcceleration
            let accel = Vector3(a.x, a.y, a.z)
            let time = motion.timestamp
            MainActor.assumeIsolated { self?.handle(gravity, accel, at: time) }
        }
    }

    /// Returns what the squats added up to, or nil when no motion data ever arrived.
    func stop() -> SquatSummary? {
        manager.stopDeviceMotionUpdates()
        onUpdate = nil
        return hasData ? SquatSummary(reps: detector.reps) : nil
    }

    private func handle(_ gravity: Vector3, _ accel: Vector3, at time: TimeInterval) {
        hasData = true
        samples += 1
        if firstTime == nil { firstTime = time }
        if let last = lastTime, time - last > 1 {
            longestGap = max(longestGap, time - last)
            gapTotal += time - last
        }
        lastTime = time
        let before = detector.count
        detector.process(gravity: gravity, userAcceleration: accel.length, at: time)
        if isRecording { recording.append((time, gravity, accel)) }
        if detector.count != before || samples % 750 == 0 {
            onUpdate?(SquatSummary(reps: detector.reps))
        }
    }

    /// Plain-text report of what the sensors and the detector saw. Developer builds only.
    func diagnosticsReport() -> String {
        let d = detector.diagnostics
        let wall = Date.now.timeIntervalSince(startedAt)
        let span = (lastTime ?? 0) - (firstTime ?? 0)
        func f(_ x: Double) -> String { String(format: "%.0f", x) }
        func f1(_ x: Double) -> String { String(format: "%.1f", x) }
        var lines = [
            "motion available: \(manager.isDeviceMotionAvailable)",
            "samples: \(samples) (expected ~\(Int(wall * 25)))",
            "data span: \(f(span))s of \(f(wall))s",
            "gaps >1s: total \(f(gapTotal))s, longest \(f(longestGap))s",
            "standing found after: \(d.standingFoundAfter.map { f1($0) + "s" } ?? "never")",
            "max tilt: \(f(d.maxTilt))°",
            "tilts: \(d.excursions), counted \(detector.count)",
            "rejected: shallow \(d.tooShallow), fast \(d.tooFast), slow \(d.tooSlow), walking \(d.walking)",
            "re-standing: \(d.resettles)",
        ]
        if !d.recentPeaks.isEmpty {
            lines.append("last peaks°: " + d.recentPeaks.map(f).joined(separator: " "))
            lines.append("last lengths s: " + d.recentLengths.map(f1).joined(separator: " "))
        }
        return lines.joined(separator: "\n")
    }

    /// Writes the recording as CSV for tools/squat_detector.py.
    func exportRecording() -> URL? {
        guard let first = recording.first else { return nil }
        var csv = "t,gx,gy,gz,ax,ay,az\n"
        for row in recording {
            let g = row.gravity
            let a = row.accel
            csv += String(
                format: "%.3f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f\n",
                row.time - first.time, g.x, g.y, g.z, a.x, a.y, a.z
            )
        }
        recording = []
        let url = URL.temporaryDirectory
            .appending(path: "baby-in-arms-\(Int(Date.now.timeIntervalSince1970)).csv")
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}
