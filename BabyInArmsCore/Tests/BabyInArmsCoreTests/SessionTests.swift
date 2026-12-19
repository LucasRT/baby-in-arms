import XCTest
@testable import BabyInArmsCore

final class SessionTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func session(minutes: Double, steps: Int? = nil, squats: Int? = nil) -> HoldSession {
        HoldSession(
            start: start, end: start.addingTimeInterval(minutes * 60),
            babyKg: 10, steps: steps, squats: squats
        )
    }

    func testThirtyMinutesOfWalking() throws {
        let estimate = try XCTUnwrap(EnergyEstimate(session: session(minutes: 30, steps: 2400), parentKg: 70))
        XCTAssertEqual(estimate.kcal, 54.8, accuracy: 0.1)
        XCTAssertEqual(estimate.roundedKcal, 55)
        XCTAssertEqual(estimate.briskWalkMinutes, 16.8, accuracy: 0.1)
    }

    func testFiftySquatsAddAboutTwentyKcal() throws {
        let without = try XCTUnwrap(EnergyEstimate(session: session(minutes: 10), parentKg: 70))
        let with = try XCTUnwrap(EnergyEstimate(session: session(minutes: 10, squats: 50), parentKg: 70))
        XCTAssertEqual(with.kcal - without.kcal, 21.8, accuracy: 0.2)
    }

    func testNoEstimateWithoutParentWeight() {
        XCTAssertNil(EnergyEstimate(session: session(minutes: 30), parentKg: 0))
    }

    func testMonthTotalsOnlyCountThatMonth() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let older = HoldSession(
            start: start.addingTimeInterval(-40 * 86_400),
            end: start.addingTimeInterval(-40 * 86_400 + 600), babyKg: 10
        )
        let all = [session(minutes: 20), session(minutes: 25), older]
        XCTAssertEqual(all.inMonth(of: start, calendar: calendar).totalDuration, 45 * 60)
    }

    func testMovementFlag() {
        XCTAssertFalse(session(minutes: 5, steps: 0, squats: 0).hasMovement)
        XCTAssertTrue(session(minutes: 5, steps: 12).hasMovement)
    }
}
