import Foundation

/// Counts squats from the direction of gravity, with the phone in a front trouser pocket.
///
/// Standing, the thigh is vertical. In a squat it tips forward and comes back, so a squat is
/// "tilted far enough from standing, then returned, within a plausible time".
///
/// `tools/squat_detector.py` mirrors this file for tuning on recordings. Keep them in step.
public struct SquatDetector: Sendable {
    public struct Config: Sendable {
        /// The thigh must tilt at least this far, in degrees.
        public var downAngle = 40.0
        /// Back within this many degrees of standing means the rep is finished.
        public var upAngle = 22.0
        /// Shorter than this is a stair step or a bump, in seconds.
        public var minRep = 0.8
        /// Longer than this is sitting down, in seconds.
        public var maxRep = 8.0
        public var smoothing = 0.25
        public var slowSmoothing = 2.0
        /// How still counts as settled, in degrees. Walking still passes.
        public var settleAngle = 25.0
        public var firstSettle = 3.0
        /// Time in a new position before it becomes the standing reference.
        public var resettle = 10.0
        public var drift = 10.0
        /// A longer hole in the data resets the tracking.
        public var maxGap = 1.0

        public init() {}
    }

    public private(set) var count = 0

    private let config: Config
    private var baseline: Vector3?
    private var track: Track?

    private struct Track: Sendable {
        var time: TimeInterval
        var fast: Vector3
        var slow: Vector3
        var candidate: Vector3
        var settled = 0.0
        var repStart: TimeInterval?
        var peak = 0.0
    }

    public init(config: Config = Config()) {
        self.config = config
    }

    /// Feed one gravity sample. Returns true when a squat has just been completed.
    @discardableResult
    public mutating func process(gravity g: Vector3, at time: TimeInterval) -> Bool {
        guard var s = track, time - s.time <= config.maxGap else {
            track = Track(time: time, fast: g, slow: g, candidate: g)
            return false
        }
        let dt = time - s.time
        guard dt > 0 else { return false }
        defer { track = s }

        s.time = time
        s.fast = s.fast.eased(to: g, dt: dt, tau: config.smoothing)
        s.slow = s.slow.eased(to: g, dt: dt, tau: config.slowSmoothing)

        if s.fast.angle(to: s.candidate) < config.settleAngle {
            s.settled += dt
        } else {
            s.candidate = s.slow
            s.settled = 0
        }

        guard let standing = baseline else {
            if s.settled >= config.firstSettle { baseline = s.slow }
            return false
        }
        if s.settled >= config.resettle, s.slow.angle(to: standing) > config.upAngle {
            baseline = s.slow
            s.repStart = nil
            return false
        }

        let tilt = s.fast.angle(to: standing)
        guard tilt < config.upAngle else {
            if s.repStart == nil {
                s.repStart = time
                s.peak = tilt
            }
            s.peak = max(s.peak, tilt)
            return false
        }

        var finished = false
        if let start = s.repStart {
            let length = time - start
            finished = s.peak >= config.downAngle
                && length >= config.minRep && length <= config.maxRep
            s.repStart = nil
        }
        baseline = standing.eased(to: g, dt: dt, tau: config.drift)
        if finished { count += 1 }
        return finished
    }
}
