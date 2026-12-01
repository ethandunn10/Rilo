import Foundation
import HealthKit

/// Apple Health, read only: today's workouts, so a workout / sport habit
/// ("gym", "basketball", "run") can be checked off on its own (Ethan,
/// Dec 1). Nothing is written to Health, nothing is kept but "verified"
/// on the habit, and nothing leaves the phone.
///
/// Only workouts are read (not exercise minutes): a workout is the proof
/// that you did THIS habit for its length; a day of walking around adds
/// exercise minutes too, and that shouldn't check off "basketball".
@MainActor
protocol HealthService: AnyObject {
    /// Health exists on this device (not on some iPads)
    var available: Bool { get }
    /// the iOS sheet, read workouts only. true = iOS showed / answered it.
    /// iOS never tells an app whether it may read, so a "no" just means no
    /// workouts come back.
    func requestWorkouts() async -> Bool
    /// how long (minutes) each of today's workouts lasted, between `from`
    /// and `to`. Workouts typed in by hand in the Health app don't count.
    func workoutMins(from: Date, to: Date) async -> [Double]
}

final class HealthKitService: HealthService {
    private let store = HKHealthStore()

    var available: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestWorkouts() async -> Bool {
        guard available else { return false }
        do {
            try await store.requestAuthorization(toShare: [], read: [HKObjectType.workoutType()])
            return true
        } catch { return false }
    }

    func workoutMins(from: Date, to: Date) async -> [Double] {
        guard available else { return [] }
        let when = HKQuery.predicateForSamples(withStart: from, end: to, options: .strictStartDate)
        let store = self.store
        let workouts: [HKWorkout] = await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: .workoutType(), predicate: when, limit: HKObjectQueryNoLimit,
                                  sortDescriptors: nil) { _, samples, _ in
                cont.resume(returning: (samples as? [HKWorkout]) ?? [])
            }
            store.execute(q)
        }
        var out: [Double] = []
        for w in workouts {
            /* added by hand in the Health app: not proof */
            if let typed = w.metadata?[HKMetadataKeyWasUserEntered] as? Bool, typed { continue }
            if w.endDate > to { continue }
            out.append(w.duration / 60)
        }
        return out
    }
}

/// checks and screenshots: workouts set by the test
final class FakeHealthService: HealthService {
    var available = true
    var asked = 0
    var workouts: [Double] = []
    func requestWorkouts() async -> Bool { asked += 1; return true }
    func workoutMins(from: Date, to: Date) async -> [Double] { workouts }
}

enum HealthServices {
    @MainActor static func make() -> any HealthService {
        #if DEBUG
        if DemoSeed.screenArg != nil || DemoSeed.flag("-selfcheck") || DemoSeed.flag("-flowcheck") {
            return FakeHealthService()
        }
        #endif
        return HealthKitService()
    }
}
