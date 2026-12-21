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

    func testLiftFollowsLevelsAndHandEdits() {
        let reps = [
            SquatRep(end: 1, depth: 20, seconds: 1),
            SquatRep(end: 3, depth: 40, seconds: 1.5),
            SquatRep(end: 6, depth: 90, seconds: 2),
        ]
        let summary = SquatSummary(reps: reps)
        XCTAssertEqual(summary.total, 3)
        XCTAssertEqual(summary.liftMeters, 0.030 + 0.117 + 0.5, accuracy: 0.002)
        var held = HoldSession(
            start: start, end: start.addingTimeInterval(600), babyKg: 10, squats: 3, levels: summary
        )
        XCTAssertNotNil(held.matchingLevels)
        XCTAssertEqual(held.liftMeters ?? 0, summary.liftMeters, accuracy: 1e-9)
        held.squats = 6
        XCTAssertNil(held.matchingLevels)
        XCTAssertEqual(held.liftMeters ?? 0, summary.liftMeters * 2, accuracy: 1e-9)
    }

    func testOldSessionsDecodeWithoutLevels() throws {
        let json = #"{"id":"6E7D1C55-6B39-4A4E-9C53-6F7D2B0F1A11","start":0,"end":600,"babyKg":9,"squats":5}"#
        let old = try JSONDecoder().decode(HoldSession.self, from: Data(json.utf8))
        XCTAssertNil(old.levels)
        XCTAssertEqual(old.liftMeters ?? 0, 2.0, accuracy: 1e-9)
    }

    func testRecordsNeedHistoryAndCountBothEnds() {
        func held(_ day: Double, minutes: Double, squats: Int = 0) -> HoldSession {
            let begin = start.addingTimeInterval(day * 86_400)
            return HoldSession(start: begin, end: begin.addingTimeInterval(minutes * 60), babyKg: 10, squats: squats)
        }
        let history = [held(0, minutes: 30, squats: 10), held(1, minutes: 25), held(2, minutes: 40)]
        XCTAssertEqual(history.records(setBy: history[2]), [])  // Only two before it.

        let long = held(3, minutes: 50, squats: 12)
        XCTAssertEqual((history + [long]).records(setBy: long), [.longest, .mostSquats, .highestLift])
        let quick = held(3, minutes: 12)
        XCTAssertEqual((history + [quick]).records(setBy: quick), [.shortest])
        let mistake = held(3, minutes: 0.5, squats: 20)
        XCTAssertEqual((history + [mistake]).records(setBy: mistake), [.mostSquats])
    }

    func testWeekTrendAveragesDaysWithData() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = start
        let today = calendar.startOfDay(for: now)
        func held(daysAgo: Double, minutes: Double) -> HoldSession {
            let begin = today.addingTimeInterval(-daysAgo * 86_400 + 3600)
            return HoldSession(start: begin, end: begin.addingTimeInterval(minutes * 60), babyKg: 10)
        }
        let sessions = [
            held(daysAgo: 0, minutes: 20), held(daysAgo: 0, minutes: 10),
            held(daysAgo: 3, minutes: 60), held(daysAgo: 9, minutes: 500),
        ]
        let trend = Trend(sessions: sessions, metric: .time, range: .week, now: now, calendar: calendar)
        XCTAssertEqual(trend.bars.count, 7)
        XCTAssertEqual(trend.bars.last?.value, 30 * 60)
        XCTAssertEqual(trend.bars[3].value, 60 * 60)
        XCTAssertEqual(trend.dailyAverage ?? 0, 45 * 60, accuracy: 1e-9)

        let half = Trend(sessions: sessions, metric: .time, range: .sixMonths, now: now, calendar: calendar)
        XCTAssertEqual(half.bars.count, 26)
    }
}
