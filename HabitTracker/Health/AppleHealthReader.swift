import Foundation
import HealthKit

struct HealthDay {
    let steps: Int?
    let sleep: TimeInterval?
    let workouts: [HealthWorkout]?
}

struct HealthWorkout: Identifiable {
    let id: UUID
    let activity: HKWorkoutActivityType
    let start: Date
    let end: Date
    let duration: TimeInterval
    let indoors: Bool?
    let source: String

    var catalogSource: GoalSource? {
        switch activity {
        case .walking:
            if indoors == true { return .workout(.indoorWalk) }
            if indoors == false { return .workout(.outdoorWalk) }
            return .workout(.walk)
        case .cycling:
            if indoors == true { return .workout(.indoorCycling) }
            if indoors == false { return .workout(.outdoorCycling) }
            return .workout(.cycling)
        case .yoga:
            return .workout(.yoga)
        default:
            return nil
        }
    }

    var icon: String {
        if case .workout(let kind) = catalogSource { return kind.icon }
        switch activity {
        case .running: return "figure.run"
        case .hiking: return "figure.hiking"
        case .swimming: return "figure.pool.swim"
        default: return "figure.cooldown"
        }
    }

    var title: String {
        switch activity {
        case .walking:
            if indoors == true { return "Indoor walk" }
            if indoors == false { return "Outdoor walk" }
            return "Walk"
        case .running:
            if indoors == true { return "Indoor run" }
            if indoors == false { return "Outdoor run" }
            return "Run"
        case .yoga: return "Yoga"
        case .cycling:
            if indoors == true { return "Indoor cycling" }
            if indoors == false { return "Outdoor cycling" }
            return "Cycling"
        case .hiking: return "Hiking"
        case .swimming: return "Swimming"
        case .traditionalStrengthTraining, .functionalStrengthTraining: return "Strength training"
        case .highIntensityIntervalTraining: return "Interval training"
        case .mixedCardio: return "Mixed cardio"
        case .elliptical: return "Elliptical"
        default: return "Workout"
        }
    }
}

struct AppleHealthReader {
    private let store = HKHealthStore()
    private let stepType = HKQuantityType(.stepCount)
    private let sleepType = HKCategoryType(.sleepAnalysis)
    private let workoutType = HKWorkoutType.workoutType()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestReadAccess() async throws {
        try await store.requestAuthorization(toShare: [], read: [stepType, sleepType, workoutType])
    }

    func readDay(_ date: Date, calendar: Calendar = .current) async -> HealthDay {
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        async let steps = try? stepTotal(from: start, to: end)
        async let sleep = try? overnightSleep(on: start, calendar: calendar)
        async let workouts = try? readWorkouts(from: start, to: end)
        return await HealthDay(steps: steps, sleep: sleep, workouts: workouts)
    }

    private func stepTotal(from start: Date, to end: Date) async throws -> Int? {
        try await readStepDays(from: start, to: end)[start]
    }

    func readStepDays(from start: Date, to end: Date) async throws -> [Date: Int] {
        let dateRange = HKQuery.predicateForSamples(withStart: start, end: end)
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: stepType, predicate: dateRange),
            options: .cumulativeSum,
            anchorDate: start,
            intervalComponents: DateComponents(day: 1)
        )
        let results = try await query.result(for: store)
        var totals: [Date: Int] = [:]
        results.enumerateStatistics(from: start, to: end) { statistics, _ in
            if statistics.startDate < end, let quantity = statistics.sumQuantity() {
                totals[statistics.startDate] = Int(quantity.doubleValue(for: .count()).rounded())
            }
        }
        return totals
    }

    private func overnightSleep(on day: Date, calendar: Calendar) async throws -> TimeInterval? {
        try await readSleepDays(from: day, through: day, calendar: calendar)[day]
    }

    func readSleepDays(from start: Date, through end: Date, calendar: Calendar = .current) async throws -> [Date: TimeInterval] {
        let firstDay = calendar.startOfDay(for: start)
        let lastDay = calendar.startOfDay(for: end)
        guard let firstNoon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: firstDay),
              let previousNoon = calendar.date(byAdding: .day, value: -1, to: firstNoon),
              let lastNoon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: lastDay)
        else { return [:] }

        let range = HKQuery.predicateForSamples(withStart: previousNoon, end: lastNoon)
        let query = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: sleepType, predicate: range)],
            sortDescriptors: []
        )
        let samples = try await query.result(for: store)
        let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        let intervals = samples.filter { asleep.contains($0.value) }.map {
            DateInterval(start: $0.startDate, end: $0.endDate)
        }

        var durations: [Date: TimeInterval] = [:]
        var day = firstDay
        var windowStart = previousNoon
        while day <= lastDay,
              let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day),
              let nextDay = calendar.date(byAdding: .day, value: 1, to: day) {
            durations[day] = Self.asleepDuration(intervals, within: DateInterval(start: windowStart, end: noon))
            windowStart = noon
            day = nextDay
        }
        return durations
    }

    func readWorkoutSteps(_ workoutID: UUID) async throws -> Int? {
        let query = HKSampleQueryDescriptor(
            predicates: [.workout(HKQuery.predicateForObject(with: workoutID))],
            sortDescriptors: [], limit: 1
        )
        guard let workout = try await query.result(for: store).first else { return nil }
        let steps = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: stepType, predicate: HKQuery.predicateForObjects(from: workout)),
            options: .cumulativeSum
        )
        return try await steps.result(for: store)?.sumQuantity().map { Int($0.doubleValue(for: .count()).rounded()) }
    }

    static func asleepDuration(_ intervals: [DateInterval], within window: DateInterval) -> TimeInterval? {
        let clipped = intervals.compactMap { $0.intersection(with: window) }
            .filter { $0.duration > 0 }
            .sorted { $0.start < $1.start }
        guard let first = clipped.first else { return nil }

        var total: TimeInterval = 0
        var merged = first
        for interval in clipped.dropFirst() {
            if interval.start <= merged.end {
                merged.end = max(merged.end, interval.end)
            } else {
                total += merged.duration
                merged = interval
            }
        }
        return total + merged.duration
    }

    func readWorkouts(from start: Date, to end: Date) async throws -> [HealthWorkout] {
        let range = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let query = HKSampleQueryDescriptor(predicates: [.workout(range)], sortDescriptors: [
            SortDescriptor(\.startDate, order: .reverse)
        ])
        return try await query.result(for: store)
            .filter { $0.startDate >= start && $0.startDate < end }
            .map {
                HealthWorkout(
                    id: $0.uuid,
                    activity: $0.workoutActivityType,
                    start: $0.startDate,
                    end: $0.endDate,
                    duration: $0.duration,
                    indoors: $0.metadata?[HKMetadataKeyIndoorWorkout] as? Bool,
                    source: $0.sourceRevision.source.name
                )
            }
    }
}
