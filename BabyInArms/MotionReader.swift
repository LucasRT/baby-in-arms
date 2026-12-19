import BabyInArmsCore
import CoreMotion
import Foundation

/// Reads gravity at 25 Hz and feeds the squat detector.
@MainActor
final class MotionReader {
    private let manager = CMMotionManager()
    private var detector = SquatDetector()
    private var hasData = false
    private var onUpdate: ((Int) -> Void)?
    private var recording: [(time: TimeInterval, gravity: Vector3)] = []
    private var isRecording = false

    func start(onUpdate: @escaping (Int) -> Void) {
        detector = SquatDetector()
        hasData = false
        recording = []
        #if DEBUG
        isRecording = UserDefaults.standard.bool(forKey: SettingsKey.recordSensors)
        #endif
        self.onUpdate = onUpdate

        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 25
        // Delivered on the main queue, so it is safe to assume the main actor.
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let gravity = Vector3(motion.gravity.x, motion.gravity.y, motion.gravity.z)
            let time = motion.timestamp
            MainActor.assumeIsolated { self?.handle(gravity, at: time) }
        }
    }

    /// Returns the squat count, or nil when no motion data ever arrived.
    func stop() -> Int? {
        manager.stopDeviceMotionUpdates()
        onUpdate = nil
        return hasData ? detector.count : nil
    }

    private func handle(_ gravity: Vector3, at time: TimeInterval) {
        hasData = true
        detector.process(gravity: gravity, at: time)
        if isRecording { recording.append((time, gravity)) }
        onUpdate?(detector.count)
    }

    /// Writes the recording as CSV for tools/squat_detector.py.
    func exportRecording() -> URL? {
        guard let first = recording.first else { return nil }
        var csv = "t,gx,gy,gz\n"
        for row in recording {
            let g = row.gravity
            csv += String(format: "%.3f,%.4f,%.4f,%.4f\n", row.time - first.time, g.x, g.y, g.z)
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
