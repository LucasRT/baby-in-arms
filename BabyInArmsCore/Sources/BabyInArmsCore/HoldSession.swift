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

    public init(
        id: UUID = UUID(), start: Date, end: Date, babyKg: Double,
        steps: Int? = nil, squats: Int? = nil, distanceMeters: Double? = nil
    ) {
        self.id = id
        self.start = start
        self.end = end
        self.babyKg = babyKg
        self.steps = steps
        self.squats = squats
        self.distanceMeters = distanceMeters
    }

    public var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }

    /// False when the phone was probably on the nightstand: only the time is worth showing.
    public var hasMovement: Bool { (steps ?? 0) > 0 || (squats ?? 0) > 0 }
}

extension Sequence where Element == HoldSession {
    public var totalDuration: TimeInterval { reduce(0) { $0 + $1.duration } }

    /// Sessions that started in the same calendar month as `date`.
    public func inMonth(of date: Date, calendar: Calendar = .current) -> [HoldSession] {
        filter { calendar.isDate($0.start, equalTo: date, toGranularity: .month) }
    }
}
