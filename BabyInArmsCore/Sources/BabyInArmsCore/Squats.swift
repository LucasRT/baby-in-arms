import Foundation

/// One squat or dip, however shallow.
public struct SquatRep: Equatable, Sendable {
    /// Time it finished, on the motion clock.
    public var end: TimeInterval
    /// How far the thigh tipped from standing, in degrees.
    public var depth: Double
    public var seconds: TimeInterval

    public init(end: TimeInterval, depth: Double, seconds: TimeInterval) {
        self.end = end
        self.depth = depth
        self.seconds = seconds
    }

    public var level: SquatLevel { SquatLevel(depth: depth) }

    /// How far the parent's hips, and so the baby, went down and back up, in metres.
    ///
    /// Our own rough model: hips drop about 0.5 m × (1 − cos thigh angle). A parallel squat
    /// (90°) drops them 50 cm, a 30° dip about 7 cm.
    public var liftMeters: Double { Self.hipDrop * (1 - cos(depth * .pi / 180)) }

    static let hipDrop = 0.5
}

public enum SquatLevel: String, CaseIterable, Codable, Sendable {
    /// A bounce or a bend of the knees while rocking.
    case light
    /// Bending to lay the baby down or pick something up.
    case half
    case deep

    public init(depth: Double) {
        switch depth {
        case ..<30: self = .light
        case ..<55: self = .half
        default: self = .deep
        }
    }
}

/// What a session's squats added up to. Saved with the session; the reps themselves are not.
public struct SquatSummary: Codable, Equatable, Hashable, Sendable {
    public var light: Int
    public var half: Int
    public var deep: Int
    /// Deepest rep, in degrees.
    public var deepest: Double
    /// Total distance the baby was lifted, in metres.
    public var liftMeters: Double

    public init(light: Int = 0, half: Int = 0, deep: Int = 0, deepest: Double = 0, liftMeters: Double = 0) {
        self.light = light
        self.half = half
        self.deep = deep
        self.deepest = deepest
        self.liftMeters = liftMeters
    }

    public init(reps: [SquatRep]) {
        self.init()
        for rep in reps {
            switch rep.level {
            case .light: light += 1
            case .half: half += 1
            case .deep: deep += 1
            }
            deepest = max(deepest, rep.depth)
            liftMeters += rep.liftMeters
        }
    }

    public var total: Int { light + half + deep }

    public func count(_ level: SquatLevel) -> Int {
        switch level {
        case .light: light
        case .half: half
        case .deep: deep
        }
    }
}
