import HealthKit

/// Keeps the app running while the phone is locked in a pocket.
///
/// iOS only does this for apps with an active workout session (iPhone support: iOS 26).
/// This version attaches no data source and saves no workout, so nothing is written to Health.
@MainActor
final class BackgroundRuntime {
    private let store = HKHealthStore()
    private var session: HKWorkoutSession?

    func requestAuthorization() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        do {
            try await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [])
            return store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized
        } catch {
            return false
        }
    }

    /// Returns false when we cannot keep running with the phone locked.
    func start() async -> Bool {
        guard await requestAuthorization() else { return false }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .other
        configuration.locationType = .indoor
        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            session.startActivity(with: .now)
            self.session = session
            return true
        } catch {
            return false
        }
    }

    func stop() {
        session?.end()
        session = nil
    }
}
