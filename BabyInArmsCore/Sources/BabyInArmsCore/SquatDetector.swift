import Foundation

/// Counts squats, shallow ones included, from the direction of gravity, with the phone in a
/// front trouser pocket.
///
/// Standing, the thigh is vertical. In a squat or a dip it tips forward and comes back, so a
/// rep is "tilted from standing, then returned, within a plausible time". How far it tipped is
/// the rep's depth. Footsteps are told apart by the jolt of a foot landing.
///
/// `tools/squat_detector.py` mirrors this file for tuning on recordings. Keep them in step.
public struct SquatDetector: Sendable {
    public struct Config: Sendable {
        /// A dip shallower than this is not a rep, in degrees.
        public var minDepth = 15.0
        /// Tilting past this starts a rep.
        public var startAngle = 12.0
        /// Back within this many degrees of standing means the rep is finished.
        public var upAngle = 8.0
        /// Reps closer together than this are steps, as on stairs, in seconds.
        public var minCycle = 1.5
        /// Shorter than this is a step or a bump, in seconds.
        public var minRep = 0.6
        /// Longer than this is sitting down, in seconds.
        public var maxRep = 8.0
        public var smoothing = 0.25
        public var slowSmoothing = 2.0
        /// How still counts as settled, in degrees. Walking still passes.
        public var settleAngle = 25.0
        public var firstSettle = 3.0
        /// Near "phone along the thigh" counts as standing, before standing has been learned.
        public var guessAngle = 22.0
        /// Moving less than this during `arm` counts as still, in degrees.
        public var stillAngle = 5.0
        /// Time in a new position before it becomes the standing reference.
        public var resettle = 10.0
        /// How far that new position must be from the old reference, in degrees.
        public var resettleAngle = 22.0
        public var drift = 10.0
        /// A longer hole in the data resets the tracking.
        public var maxGap = 1.0
        /// Time standing still before a rep can start, so pocketing the phone is not a rep.
        public var arm = 0.3
        /// Seconds before a rep in which to look for footsteps.
        public var walkWindow = 4.0
        /// This many footsteps in the window means walking.
        public var walkSteps = 2
        /// User acceleration, in g, of a foot landing. A squat, even a quick one, is smoother.
        public var impact = 0.3

        public init() {}
    }

    public private(set) var reps: [SquatRep] = []
    public var count: Int { reps.count }

    /// Why tilts did or did not count. For tuning only; never shown in release builds.
    public struct Diagnostics: Sendable, Equatable {
        /// Seconds from the first sample until a standing reference was found. Nil if never.
        public var standingFoundAfter: TimeInterval?
        /// Largest tilt from standing seen at any point, in degrees.
        public var maxTilt = 0.0
        /// Tilts that went past `startAngle` and came back.
        public var excursions = 0
        public var tooShallow = 0
        public var tooFast = 0
        public var tooSlow = 0
        /// Dips that landed like footsteps, or came right after them.
        public var walking = 0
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
    /// True once the baseline came from settling, not from a quick guess.
    private var learned = false
    private var steps: [TimeInterval] = []
    private var lastEnd: TimeInterval?
    private var track: Track?

    private struct Track: Sendable {
        var time: TimeInterval
        var fast: Vector3
        var slow: Vector3
        var candidate: Vector3
        var settled = 0.0
        var repStart: TimeInterval?
        var peak = 0.0
        var jolt = 0.0
        var standingFor = 0.0
        var anchor: Vector3?
        var armed = false
        var guessUp = 0.0
    }

    public init(config: Config = Config()) {
        self.config = config
    }

    /// Feed one sample: gravity, and the size of user acceleration in g when known.
    /// Returns the rep that has just finished, if any.
    @discardableResult
    public mutating func process(
        gravity g: Vector3, userAcceleration accel: Double = 0, at time: TimeInterval
    ) -> SquatRep? {
        if firstTime == nil { firstTime = time }
        guard var s = track, time - s.time <= config.maxGap else {
            track = Track(time: time, fast: g, slow: g, candidate: g)
            return nil
        }
        let dt = time - s.time
        guard dt > 0 else { return nil }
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

        if !learned, s.settled >= config.firstSettle {
            baseline = s.slow
            learned = true
            noteStanding(at: time)
        }
        guard let standing = baseline else {
            // Not learned yet. In a front pocket the phone lies along the thigh, so standing
            // puts gravity along its long axis. Real squats often start within a second of
            // pocketing the phone, too soon to learn standing by waiting.
            let up = s.fast.y >= 0 ? 1.0 : -1.0
            if up != s.guessUp {
                s.guessUp = up
                disarm(&s)
            }
            // Only while still: walking passes through this pose without stopping.
            if s.fast.angle(to: Vector3(0, up, 0)) >= config.guessAngle {
                s.standingFor = 0
            } else if s.standingFor == 0 || s.fast.angle(to: s.anchor ?? s.fast) > config.stillAngle {
                s.anchor = s.fast
                s.standingFor = dt
            } else {
                s.standingFor += dt
                if s.standingFor >= config.arm {
                    baseline = s.fast
                    s.armed = true
                    noteStanding(at: time)
                }
            }
            return nil
        }
        if s.settled >= config.resettle, s.slow.angle(to: standing) > config.resettleAngle {
            baseline = s.slow
            disarm(&s)
            diagnostics.resettles += 1
            return nil
        }

        let tilt = s.fast.angle(to: standing)
        diagnostics.maxTilt = max(diagnostics.maxTilt, tilt)
        guard tilt < config.upAngle else {
            s.standingFor = 0
            guard s.armed else { return nil }
            if s.repStart == nil {
                guard tilt >= config.startAngle else { return nil }
                s.repStart = time
                s.peak = 0
                s.jolt = 0
            }
            s.jolt = max(s.jolt, accel)
            s.peak = max(s.peak, tilt)
            return nil
        }

        s.standingFor += dt
        if s.standingFor >= config.arm { s.armed = true }
        baseline = standing.eased(to: g, dt: dt, tau: config.drift)
        guard let start = s.repStart else { return nil }
        s.repStart = nil
        let depth = s.peak
        let length = time - start
        note(peak: depth, length: length)

        if length < config.minRep || s.jolt >= config.impact {
            if depth >= config.minDepth {
                // A footstep. A wobble shallower than a rep is not one.
                steps = steps.filter { $0 > time - config.walkWindow } + [time]
                if s.jolt >= config.impact { diagnostics.walking += 1 } else { diagnostics.tooFast += 1 }
            } else {
                diagnostics.tooShallow += 1
            }
            return nil
        }
        let previous = lastEnd
        lastEnd = time
        s.settled = 0  // A real dip: the phone is not resting in a new position.
        guard depth >= config.minDepth else {
            diagnostics.tooShallow += 1
            return nil
        }
        guard length <= config.maxRep else {
            diagnostics.tooSlow += 1
            return nil
        }
        if let previous, time - previous < config.minCycle {
            diagnostics.tooFast += 1
            return nil
        }
        if steps.filter({ $0 > start - config.walkWindow }).count >= config.walkSteps {
            diagnostics.walking += 1
            return nil
        }
        let rep = SquatRep(end: time, depth: depth, seconds: length)
        reps.append(rep)
        return rep
    }

    private func disarm(_ s: inout Track) {
        s.repStart = nil
        s.armed = false
        s.standingFor = 0
        s.anchor = nil
    }

    private mutating func noteStanding(at time: TimeInterval) {
        if diagnostics.standingFoundAfter == nil {
            diagnostics.standingFoundAfter = time - (firstTime ?? time)
        }
    }

    private mutating func note(peak: Double, length: TimeInterval) {
        diagnostics.excursions += 1
        diagnostics.recentPeaks = Array((diagnostics.recentPeaks + [peak]).suffix(12))
        diagnostics.recentLengths = Array((diagnostics.recentLengths + [length]).suffix(12))
    }
}
