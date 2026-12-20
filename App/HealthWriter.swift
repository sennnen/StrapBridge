import Foundation
import HealthKit
import ObjCGuard
import StrapCore

extension HealthKind {
  /// Nil where this version of iOS has no such type.
  var type: HKSampleType? {
    switch self {
    case .heart: HKQuantityType(.heartRate)
    case .steps: HKQuantityType(.stepCount)
    case .beats: HKSeriesType.heartbeat()
    case .sdnn: HKQuantityType(.heartRateVariabilitySDNN)
    case .rmssd:
      if #available(iOS 27.0, *) { HKQuantityType(.heartRateVariabilityRMSSD) } else { nil }
    case .sleep: HKCategoryType(.sleepAnalysis)
    case .resting: HKQuantityType(.restingHeartRate)
    case .breathing: HKQuantityType(.respiratoryRate)
    case .oxygen: HKQuantityType(.oxygenSaturation)
    case .fitness: HKQuantityType(.vo2Max)
    case .workout: HKObjectType.workoutType()
    case .energy: HKQuantityType(.activeEnergyBurned)
    case .recovery: HKQuantityType(.heartRateRecoveryOneMinute)
    case .effort: HKQuantityType(.physicalEffort)
    }
  }
  /// Types whose documentation does not say whether apps may write them.
  static let uncertain: Set<HealthKind> = [.rmssd, .recovery, .effort]
}

/// Turns readings into Apple Health samples. Every sample carries an identifier built from what it is and when,
/// and the time of writing as its version, so writing the same thing again replaces it.
struct HealthWriter: HealthSink {
  private let health = HKHealthStore()

  private static let perMinute = HKUnit.count().unitDivided(by: .minute())
  private static let milliseconds = HKUnit.secondUnit(with: .milli)
  private static let metabolic = HKUnit(from: "kcal/(kg*hr)")
  private static let fitness = HKUnit(from: "ml/(kg*min)")
  private static let device = HKDevice(
    name: "WHOOP MG", manufacturer: "WHOOP", model: "MG", hardwareVersion: nil,
    firmwareVersion: nil, softwareVersion: nil, localIdentifier: nil, udiDeviceIdentifier: nil)

  struct Refused: LocalizedError { let errorDescription: String? }

  enum Access { case unasked, refused, allowed }
  var access: Access {
    switch health.authorizationStatus(for: HKQuantityType(.heartRate)) {
    case .sharingAuthorized: .allowed
    case .sharingDenied: .refused
    default: .unasked
    }
  }

  /// Health is sealed while the phone is locked. The export simply resumes later.
  static func isLocked(_ error: Error) -> Bool {
    (error as? HKError)?.code == .errorDatabaseInaccessible
  }

  func allows(_ kind: HealthKind) -> Bool {
    if kind == .oxygen, !UserDefaults.standard.bool(forKey: "saveOxygen") { return false }
    return kind.type.map { health.authorizationStatus(for: $0) == .sharingAuthorized } ?? false
  }

  func requestAccess() async throws {
    let every = HealthKind.allCases
    let certain = every.filter { !HealthKind.uncertain.contains($0) }
    // If the system refuses the uncertain types outright, ask again without them.
    if try await request(Set(every.compactMap(\.type))) != nil,
      let reason = try await request(Set(certain.compactMap(\.type)))
    {
      throw Refused(errorDescription: reason)
    }
  }

  private func request(_ share: Set<HKSampleType>) async throws -> String? {
    let read: Set<HKObjectType> = [
      HKCharacteristicType(.dateOfBirth), HKCharacteristicType(.biologicalSex),
      HKQuantityType(.bodyMass),
    ]
    return try await withCheckedThrowingContinuation { done in
      let refused = SBRequestHealthAccess(health, share, read) { _, error in
        if let error { done.resume(throwing: error) } else { done.resume(returning: nil) }
      }
      if let refused { done.resume(returning: refused) }
    }
  }

  /// Nil until Health knows a date of birth, without which effort cannot be judged.
  func profile() async throws -> Profile? {
    guard let born = try? health.dateOfBirthComponents().date else { return nil }
    let age = Date().timeIntervalSince(born) / (365.25 * 86_400)
    guard (10...110).contains(age) else { return nil }
    let sex: Profile.Sex =
      switch try? health.biologicalSex().biologicalSex {
      case .female: .female
      case .male: .male
      default: .unstated
      }
    let query = HKSampleQueryDescriptor(
      predicates: [.quantitySample(type: HKQuantityType(.bodyMass))],
      sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1)
    let mass = try await query.result(for: health).first?.quantity
    return Profile(
      age: age, sex: sex, kilograms: mass?.doubleValue(for: .gramUnit(with: .kilo)))
  }

  // MARK: Writing

  func writeHeartRate(_ readings: [Reading], minute: UInt32) async throws {
    let rates = readings.compactMap { reading in reading.heartRate.map { (reading.unix, $0) } }
    guard !rates.isEmpty else { return }
    let builder = HKQuantitySeriesSampleBuilder(
      healthStore: health, quantityType: HKQuantityType(.heartRate), startDate: Self.date(minute),
      device: Self.device)
    for (unix, rate) in rates {
      try builder.insert(
        HKQuantity(unit: Self.perMinute, doubleValue: Double(rate)),
        for: DateInterval(start: Self.date(unix), duration: 1))
    }
    _ = try await builder.finishSeries(metadata: Self.metadata(.heart, minute))
  }

  func writeSteps(_ minutes: [UInt32: Int]) async throws {
    try await save(
      minutes.compactMap { minute, count in
        quantity(.steps, Double(count), .count(), minute, minute + 60)
      })
  }

  func write(_ kind: HealthKind, _ window: BeatWindow) async throws {
    let end = window.start + BeatWindow.length
    switch kind {
    case .beats: try await writeBeats(window)
    case .sdnn:
      try await save([
        window.sdnn.flatMap { quantity(kind, $0, Self.milliseconds, window.start, end) }
      ])
    case .rmssd:
      try await save([
        window.rmssd.flatMap { quantity(kind, $0, Self.milliseconds, window.start, end) }
      ])
    default: break
    }
  }

  private func writeBeats(_ window: BeatWindow) async throws {
    let builder = HKHeartbeatSeriesBuilder(
      healthStore: health, device: Self.device, start: Self.date(window.start))
    for beat in window.beats.prefix(HKHeartbeatSeriesBuilder.maximumCount) {
      try await builder.addHeartbeat(at: beat.time, precededByGap: beat.afterGap || !beat.isClean)
    }
    try await builder.addMetadata(Self.metadata(.beats, window.start))
    _ = try await builder.finishSeries()
  }

  func write(_ kind: HealthKind, _ night: Night) async throws {
    let session = night.session
    switch kind {
    case .sleep:
      try await save(
        session.spans.map { span in
          let value: HKCategoryValueSleepAnalysis =
            switch span.stage {
            case .awake: .awake
            case .light: .asleepCore
            case .deep: .asleepDeep
            case .rem: .asleepREM
            case nil: .asleepUnspecified
            }
          return HKCategorySample(
            type: HKCategoryType(.sleepAnalysis), value: value.rawValue,
            start: Self.date(span.start), end: Self.date(span.end), device: Self.device,
            metadata: Self.metadata(.sleep, span.start))
        })
    case .resting where !session.isNap:
      try await save([
        night.vitals.restingHeartRate.flatMap {
          quantity(kind, $0, Self.perMinute, session.start, session.end)
        }
      ])
    case .breathing:
      try await save(
        night.windows.map { window in
          guard let rate = window.breathing, session.isAsleep(at: window.start + 150) else {
            return nil
          }
          return quantity(
            kind, rate, Self.perMinute, window.start, window.start + BeatWindow.length)
        })
    case .oxygen:
      try await save(
        night.readings.map { reading in
          guard let oxygen = reading.oxygen, session.isAsleep(at: reading.unix) else { return nil }
          return quantity(kind, Double(oxygen) / 100, .percent(), reading.unix, reading.unix + 1)
        })
    default: break
    }
  }

  func writeFitness(_ value: Double, on end: UInt32) async throws {
    let sample = quantity(
      .fitness, value, Self.fitness, end, end,
      extra: [
        HKMetadataKeyVO2MaxTestType: HKVO2MaxTestType.predictionNonExercise.rawValue
      ])
    try await save([sample])
  }

  func write(_ workout: Workout, profile: Profile) async throws {
    // First the samples that can safely be repeated, so a failure here never leaves a workout to repeat.
    var samples = [
      workout.recovery.flatMap {
        quantity(.recovery, $0, Self.perMinute, workout.end, workout.end)
      }
    ]
    if let burned = workout.activeKilocalories, let mass = profile.kilograms {
      let hours = Double(workout.end - workout.start) / 3_600
      samples.append(
        quantity(
          .effort, burned / mass / hours + 1, Self.metabolic, workout.start, workout.end))
    }
    try await save(samples)

    let configuration = HKWorkoutConfiguration()
    // The strap says how hard, not which sport.
    configuration.activityType = .other
    let builder = HKWorkoutBuilder(
      healthStore: health, configuration: configuration, device: Self.device)
    try await builder.beginCollection(at: Self.date(workout.start))
    if let burned = workout.activeKilocalories,
      let energy = quantity(.energy, burned, .kilocalorie(), workout.start, workout.end)
    {
      try await builder.addSamples([energy])
    }
    try await builder.addMetadata(Self.metadata(.workout, workout.start))
    try await builder.endCollection(at: Self.date(workout.end))
    _ = try await builder.finishWorkout()
  }

  func erase(since unix: UInt32) async throws {
    let later = HKQuery.predicateForSamples(
      withStart: Self.date(unix), end: nil, options: .strictStartDate)
    for type in HealthKind.allCases.compactMap(\.type)
    where health.authorizationStatus(for: type) == .sharingAuthorized {
      do {
        // Health only ever lets an app delete what it wrote itself.
        _ = try await health.deleteObjects(of: type, predicate: later)
      } catch let error as HKError where error.code == .errorNoData {}
    }
  }

  private func quantity(
    _ kind: HealthKind, _ value: Double, _ unit: HKUnit, _ start: UInt32, _ end: UInt32,
    extra: [String: Any] = [:]
  ) -> HKQuantitySample? {
    guard allows(kind), let type = kind.type as? HKQuantityType else { return nil }
    return HKQuantitySample(
      type: type, quantity: HKQuantity(unit: unit, doubleValue: value), start: Self.date(start),
      end: Self.date(end), device: Self.device,
      metadata: Self.metadata(kind, start).merging(extra) { $1 })
  }

  private func save(_ samples: [HKSample?]) async throws {
    let samples = samples.compactMap { $0 }
    if !samples.isEmpty { try await health.save(samples) }
  }

  private static func date(_ unix: UInt32) -> Date { Date(timeIntervalSince1970: Double(unix)) }

  private static func metadata(_ kind: HealthKind, _ start: UInt32) -> [String: Any] {
    [
      HKMetadataKeySyncIdentifier: "strapbridge.\(kind.rawValue).\(start)",
      HKMetadataKeySyncVersion: Int(Date().timeIntervalSince1970),
    ]
  }
}
