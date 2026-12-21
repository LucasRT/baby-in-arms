import Foundation

/// One time of holding the baby. Time is always known; steps and squats only when the phone
/// was on the body and motion access was allowed.
public struct HoldSession: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var start: Date
    public var end: Date
    public var babyKg: Double
    public var steps: Int?
    public var squats: Int?
    public var distanceMeters: Double?
    /// How deep the squats were. Nil for sessions saved before levels existed.
    public var levels: SquatSummary?

    public init(
        id: UUID = UUID(), start: Date, end: Date, babyKg: Double,
        steps: Int? = nil, squats: Int? = nil, distanceMeters: Double? = nil,
        levels: SquatSummary? = nil
    ) {
        self.id = id
        self.start = start
        self.end = end
        self.babyKg = babyKg
        self.steps = steps
        self.squats = squats
        self.distanceMeters = distanceMeters
        self.levels = levels
    }

    public var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }

    /// False when the phone was probably on the nightstand: only the time is worth showing.
    public var hasMovement: Bool { (steps ?? 0) > 0 || (squats ?? 0) > 0 }

    /// The level breakdown, only while it still adds up to `squats` (the parent can edit that).
    public var matchingLevels: SquatSummary? {
        guard let levels, levels.total == (squats ?? 0) else { return nil }
        return levels
    }

    /// How far the baby was lifted in total, in metres.
    public var liftMeters: Double? {
        guard let squats else { return nil }
        guard squats > 0 else { return 0 }
        if let levels, levels.total > 0 {
            // Scaled when the parent corrected the count by hand.
            return levels.liftMeters * Double(squats) / Double(levels.total)
        }
        // Sessions from before levels only counted proper squats.
        return Double(squats) * Self.oldSquatLift
    }

    static let oldSquatLift = 0.4
}

extension Sequence where Element == HoldSession {
    public var totalDuration: TimeInterval { reduce(0) { $0 + $1.duration } }

    /// Sessions that started in the same calendar month as `date`.
    public func inMonth(of date: Date, calendar: Calendar = .current) -> [HoldSession] {
        filter { calendar.isDate($0.start, equalTo: date, toGranularity: .month) }
    }
}
