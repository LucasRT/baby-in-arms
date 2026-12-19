import CoreMotion
import Foundation

/// The system counts steps on its own all day, so asking once at the end is enough.
enum PedometerReader {
    struct Walk: Sendable {
        let steps: Int
        let distance: Double?
    }

    static func read(from start: Date, to end: Date) async -> Walk? {
        guard CMPedometer.isStepCountingAvailable() else { return nil }
        let pedometer = CMPedometer()
        return await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: start, to: end) { data, _ in
                let walk = data.map {
                    Walk(steps: $0.numberOfSteps.intValue, distance: $0.distance?.doubleValue)
                }
                continuation.resume(returning: walk)
                withExtendedLifetime(pedometer) {}
            }
        }
    }
}
