import XCTest
@testable import BabyInArmsCore

final class SquatDetectorTests: XCTestCase {
    /// Phone upright in the pocket; `flex` is how far the thigh is tipped forward, in degrees.
    private func count(_ parts: [(seconds: Double, flex: (Double) -> Double)]) -> Int {
        var detector = SquatDetector()
        var time = 0.0
        for part in parts {
            for i in 0..<Int(part.seconds * 25) {
                let angle = part.flex(Double(i) / 25) * .pi / 180
                detector.process(gravity: Vector3(0, -cos(angle), sin(angle)), at: time)
                time += 1.0 / 25
            }
        }
        return detector.count
    }

    private let standing: (Double) -> Double = { _ in 0 }

    private func squats(every period: Double, depth: Double) -> (Double) -> Double {
        { time in
            let phase = time.truncatingRemainder(dividingBy: period) / period
            return phase < 0.75 ? depth * pow(sin(.pi * phase / 0.75), 2) : 0
        }
    }

    func testCountsSquats() {
        XCTAssertEqual(count([(6, standing), (40, squats(every: 4, depth: 80)), (5, standing)]), 10)
    }

    func testCountsShallowSquats() {
        XCTAssertEqual(count([(6, standing), (30, squats(every: 3, depth: 55)), (5, standing)]), 10)
    }

    func testIgnoresWalkingAndSwaying() {
        XCTAssertEqual(count([(6, standing), (300, { 5 + 20 * sin(2 * .pi * 0.8 * $0) })]), 0)
        XCTAssertEqual(count([(6, standing), (120, { 12 * sin(2 * .pi * 0.4 * $0) })]), 0)
    }

    func testIgnoresSittingDown() {
        let sit: (Double) -> Double = { 85 * min(1, $0 / 1.2, (30 - $0) / 1.2) }
        XCTAssertEqual(count([(15, standing), (30, sit), (15, standing), (30, sit), (10, standing)]), 0)
    }

    func testPhoneLyingStillCountsNothing() {
        XCTAssertEqual(count([(600, { _ in 90 })]), 0)
    }

    func testGapInDataDoesNotCount() {
        var detector = SquatDetector()
        for i in 0..<200 { detector.process(gravity: Vector3(0, -1, 0), at: Double(i) / 25) }
        detector.process(gravity: Vector3(0, 0, 1), at: 20)
        detector.process(gravity: Vector3(0, -1, 0), at: 40)
        XCTAssertEqual(detector.count, 0)
    }

    func testDiagnosticsExplainRejectedTilts() {
        var detector = SquatDetector()
        var time = 0.0
        func feed(_ seconds: Double, _ flex: (Double) -> Double) {
            for i in 0..<Int(seconds * 25) {
                let angle = flex(Double(i) / 25) * .pi / 180
                detector.process(gravity: Vector3(0, -cos(angle), sin(angle)), at: time)
                time += 1.0 / 25
            }
        }
        feed(6, standing)
        feed(12, squats(every: 3, depth: 32))
        feed(4, standing)
        let d = detector.diagnostics
        XCTAssertEqual(detector.count, 0)
        XCTAssertNotNil(d.standingFoundAfter)
        XCTAssertEqual(d.tooShallow, 4)
        XCTAssertEqual(d.excursions, 4)
        // Smoothing trims the peak a little.
        XCTAssertEqual(d.maxTilt, 29, accuracy: 4)
    }
}
