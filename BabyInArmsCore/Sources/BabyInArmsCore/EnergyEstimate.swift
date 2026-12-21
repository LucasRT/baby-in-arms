import Foundation

/// A rough, deliberately modest estimate of the energy a session took above resting.
///
/// Sources and assumptions:
/// - Standing and holding a child 1.92 METs, carrying an infant 2.37 METs (PMC4882460).
/// - Brisk walking 3.8 METs (2024 Adult Compendium, code 21045).
/// - METs are applied to parent plus baby. That is our simplification, not from the paper.
/// - Squats: lifting 88% of body mass plus the baby by the session's `liftMeters` (0.4 m for a
///   full squat) at 20% efficiency, plus 30% for the way down. Our own estimate.
public struct EnergyEstimate: Equatable, Sendable {
    public let kcal: Double
    /// Minutes of brisk walking, without a baby, that take the same energy above resting.
    public let briskWalkMinutes: Double

    static let standingMET = 1.92
    static let carryingMET = 2.37
    static let briskWalkMET = 3.8
    /// Slow indoor steps per minute, used to split walking from standing.
    static let stepsPerMinute = 80.0

    public init?(session: HoldSession, parentKg: Double) {
        guard parentKg > 0, session.duration > 0 else { return nil }
        let mass = parentKg + session.babyKg
        let minutes = session.duration / 60
        let walking = min(minutes, Double(session.steps ?? 0) / Self.stepsPerMinute)
        let standing = minutes - walking

        let holding = mass / 60 * (
            walking * (Self.carryingMET - 1) + standing * (Self.standingMET - 1)
        )
        let lifted = session.liftMeters ?? 0
        let squatting = (0.88 * parentKg + session.babyKg) * 9.81 * lifted / 0.20 * 1.3 / 4184

        kcal = holding + squatting
        briskWalkMinutes = kcal / ((Self.briskWalkMET - 1) * parentKg / 60)
    }

    /// Rounded to the nearest 5, because the estimate is no better than that.
    public var roundedKcal: Int { Int((kcal / 5).rounded()) * 5 }
}
