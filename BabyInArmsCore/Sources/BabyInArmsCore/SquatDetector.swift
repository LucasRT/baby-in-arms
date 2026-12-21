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
        /// Time standing still before a squat can start, so pocketing the phone is not a rep.
        public var arm = 0.3

        public init() {}
    }

    public private(set) var count = 0

    /// Why tilts did or did not count. For tuning only; never shown in release builds.
    public struct Diagnostics: Sendable, Equatable {
        /// Seconds from the first sample until a standing reference was found. Nil if never.
        public var standingFoundAfter: TimeInterval?
        /// Largest tilt from standing seen at any point, in degrees.
        public var maxTilt = 0.0
        /// Tilts that went past `upAngle` and came back.
        public var excursions = 0
        public var tooShallow = 0
        public var tooFast = 0
        public var tooSlow = 0
        /// Times a new position became the standing reference.
        public var resettles = 0
        /// Peak tilt of the last few excursions, in degrees, newest last.
        public var recentPeaks: [Double] = []
        /// Length of the last few excursions, in seconds, newest last.
        public var recentLengths: [Double] = []
    }

    public private(set) var diagnostics = Diagnostics()
    private var firstTime: TimeInterval?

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
        var standingFor = 0.0
        var armed = false
        var guessUp = 0.0
    }

    public init(config: Config = Config()) {
        self.config = config
    }

    /// Feed one gravity sample. Returns true when a squat has just been completed.
    @discardableResult
    public mutating func process(gravity g: Vector3, at time: TimeInterval) -> Bool {
        if firstTime == nil { firstTime = time }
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

        // Until the phone has settled long enough to learn the real standing pose, guess it:
        // in a front pocket the phone lies along the thigh, so standing puts gravity along its
        // long axis. Real squats often start within a second of pocketing the phone.
        let up = s.fast.y >= 0 ? 1.0 : -1.0
        if baseline == nil, s.settled >= config.firstSettle {
            baseline = s.slow
            diagnostics.standingFoundAfter = time - (firstTime ?? time)
        }
        if baseline == nil, up != s.guessUp {
            s.guessUp = up
            disarm(&s)
        }
        let standing = baseline ?? Vector3(0, up, 0)
        if baseline != nil, s.settled >= config.resettle, s.slow.angle(to: standing) > config.upAngle {
            baseline = s.slow
            disarm(&s)
            diagnostics.resettles += 1
            return false
        }

        let tilt = s.fast.angle(to: standing)
        diagnostics.maxTilt = max(diagnostics.maxTilt, tilt)
        guard tilt < config.upAngle else {
            s.standingFor = 0
            guard s.armed else { return false }
            if s.repStart == nil {
                s.repStart = time
                s.peak = tilt
            }
            s.peak = max(s.peak, tilt)
            return false
        }
        s.standingFor += dt
        if s.standingFor >= config.arm { s.armed = true }

        var finished = false
        if let start = s.repStart {
            let length = time - start
            finished = s.peak >= config.downAngle
                && length >= config.minRep && length <= config.maxRep
            s.repStart = nil
            note(peak: s.peak, length: length)
        }
        if baseline != nil { baseline = standing.eased(to: g, dt: dt, tau: config.drift) }
        if finished { count += 1 }
        return finished
    }

    private func disarm(_ s: inout Track) {
        s.repStart = nil
        s.armed = false
        s.standingFor = 0
    }

    private mutating func note(peak: Double, length: TimeInterval) {
        diagnostics.excursions += 1
        if peak < config.downAngle {
            diagnostics.tooShallow += 1
        } else if length < config.minRep {
            diagnostics.tooFast += 1
        } else if length > config.maxRep {
            diagnostics.tooSlow += 1
        }
        diagnostics.recentPeaks = Array((diagnostics.recentPeaks + [peak]).suffix(12))
        diagnostics.recentLengths = Array((diagnostics.recentLengths + [length]).suffix(12))
    }
}
