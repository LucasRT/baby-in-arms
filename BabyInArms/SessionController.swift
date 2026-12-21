import BabyInArmsCore
import Observation
import UIKit

/// The session in progress. Saved to disk as it runs, so a crash or a dead battery loses little.
struct ActiveSession: Codable, Equatable {
    var start: Date
    var babyKg: Double
    var squats: Int?
    var lastSeen: Date
    var levels: SquatSummary?
}

@MainActor
@Observable
final class SessionController {
    static let shared = SessionController()

    private(set) var active: ActiveSession?
    private(set) var sessions: [HoldSession] = []
    /// Nil until known. False means iOS will pause us when the phone locks.
    private(set) var runsWhenLocked: Bool?
    /// The session whose summary is on screen.
    var finished: HoldSession?
    /// CSV of the last session, only when sensor recording is switched on (debug builds).
    private(set) var recordingURL: URL?
    /// What the sensors and the squat detector saw in the last session (debug builds).
    private(set) var diagnostics: String?

    private let store = SessionStore()
    private let motion = MotionReader()
    private let runtime = BackgroundRuntime()

    private init() {
        sessions = store.loadSessions()
        recoverInterruptedSession()
    }

    /// Asks for both permissions up front, with the lights on, not at the first bedtime.
    func requestPermissions() async {
        _ = await PedometerReader.read(from: .now.addingTimeInterval(-60), to: .now)
        _ = await runtime.requestAuthorization()
    }

    func start() async {
        guard active == nil, AppSettings.babyKg > 0 else { return }
        let now = Date.now
        active = ActiveSession(start: now, babyKg: AppSettings.babyKg, squats: nil, lastSeen: now)
        finished = nil
        recordingURL = nil
        diagnostics = nil
        runsWhenLocked = nil
        saveCheckpoint()

        motion.start { [weak self] squats in self?.update(squats: squats) }
        // Turns the screen off in the pocket, which also prevents stray touches.
        UIDevice.current.isProximityMonitoringEnabled = true

        let ready = await runtime.start()
        guard active != nil else {
            // Ended while the permission sheet was still open.
            runtime.stop()
            return
        }
        runsWhenLocked = ready
        // Without background time, at least stay awake while the app is in front.
        UIApplication.shared.isIdleTimerDisabled = !ready
    }

    func stop() async {
        guard let current = active else { return }
        let end = Date.now
        let levels = motion.stop()
        runtime.stop()
        UIDevice.current.isProximityMonitoringEnabled = false
        UIApplication.shared.isIdleTimerDisabled = false
        recordingURL = motion.exportRecording()
        #if DEBUG
        diagnostics = "locked-run ready: \(runsWhenLocked.map { "\($0)" } ?? "unknown")\n"
            + motion.diagnosticsReport()
        #endif
        active = nil
        store.saveActive(nil)

        let walk = await PedometerReader.read(from: current.start, to: end)
        let session = HoldSession(
            start: current.start, end: end, babyKg: current.babyKg,
            steps: walk?.steps, squats: levels?.total, distanceMeters: walk?.distance,
            levels: levels
        )
        save(session)
        finished = session
    }

    /// Adds the session, or replaces the one with the same id.
    func save(_ session: HoldSession) {
        sessions.removeAll { $0.id == session.id }
        sessions.append(session)
        sessions.sort { $0.start > $1.start }
        store.saveSessions(sessions)
    }

    /// Records the session set when it happened.
    func records(of session: HoldSession) -> [HoldRecord] {
        sessions.records(setBy: session)
    }

    func delete(_ session: HoldSession) {
        sessions.removeAll { $0.id == session.id }
        store.saveSessions(sessions)
    }

    private func update(squats levels: SquatSummary) {
        guard var current = active else { return }
        let now = Date.now
        let changed = current.levels != levels
        guard changed || now.timeIntervalSince(current.lastSeen) >= 30 else { return }
        current.squats = levels.total
        current.levels = levels
        current.lastSeen = now
        active = current
        saveCheckpoint()
    }

    private func saveCheckpoint() {
        store.saveActive(active)
    }

    private func recoverInterruptedSession() {
        guard let old = store.loadActive() else { return }
        store.saveActive(nil)
        // Too short to be worth keeping.
        guard old.lastSeen.timeIntervalSince(old.start) >= 60 else { return }
        save(HoldSession(
            start: old.start, end: old.lastSeen, babyKg: old.babyKg, squats: old.squats, levels: old.levels
        ))
    }
}
