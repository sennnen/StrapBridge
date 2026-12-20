import Foundation

/// Everything this app can put into a health record.
public enum HealthKind: String, CaseIterable, Sendable {
  case heart, steps, beats, sdnn, rmssd
  case sleep, resting, breathing, oxygen, fitness
  case workout, energy, recovery, effort
}

/// A finished sleep with all that was measured during it.
public struct Night: Sendable {
  public let session: SleepSession
  public let vitals: NightVitals
  public let windows: [BeatWindow]
  public let readings: [Reading]

  public init(session: SleepSession, from readings: [Reading]) {
    self.session = session
    self.readings = readings.filter { $0.unix >= session.start && $0.unix < session.end }
    let length = BeatWindow.length
    windows = Dictionary(grouping: self.readings) { $0.unix / length * length }
      .compactMap { BeatWindow(start: $0, readings: $1) }.sorted { $0.start < $1.start }
    vitals = NightVitals(session: session, readings: self.readings, windows: windows)
  }
}

/// Where derived figures go. Writing the same thing again must replace it, because an export that fails
/// halfway is repeated.
public protocol HealthSink: Sendable {
  func allows(_ kind: HealthKind) -> Bool
  /// Nil until enough is known about the wearer to judge effort.
  func profile() async throws -> Profile?
  func writeHeartRate(_ readings: [Reading], minute: UInt32) async throws
  func writeSteps(_ minutes: [UInt32: Int]) async throws
  func write(_ kind: HealthKind, _ window: BeatWindow) async throws
  func write(_ kind: HealthKind, _ night: Night) async throws
  func writeFitness(_ value: Double, on end: UInt32) async throws
  func write(_ workout: Workout, profile: Profile) async throws
  /// Takes back everything this app wrote that starts at or after a moment.
  func erase(since unix: UInt32) async throws
}

/// What the screen shows, worked out from the stored records.
public struct Dashboard: Sendable {
  public struct HeartPoint: Identifiable, Sendable {
    public let minute: Date
    public let average: Double
    public var id: Date { minute }
  }
  /// Today's heart rate, minute by minute.
  public var heart: [HeartPoint] = []
  public var stepsToday = 0
  /// Today's.
  public var workouts: [Workout] = []
  /// Today's effort. Nil until the wearer's age is known.
  public var active: ActiveMinutes?
  /// Every night and finished day so far, the newest sleep included even while it may still go on.
  public var journal = Journal()
  public var hasProfile: Bool { active != nil }

  /// The newest full night, or a nap when there has been nothing longer in the last day and a half.
  public var night: Journal.Night? {
    let recent = journal.nights.filter { $0.id + 36 * 3_600 >= newest }
    return recent.last { !$0.session.isNap } ?? recent.last
  }
  public var recovery: Recovery? { night.flatMap { Recovery($0, after: journal.nights) } }
  public var verdict: DayVerdict? { active.flatMap { DayVerdict($0.total, after: journal.days) } }
  var newest: UInt32 = 0
  public init() {}
}

/// Reads the store, derives everything and passes it on. Each kind of data remembers how far it has got. It
/// moves on only once its data has been accepted, and stands still while it is not allowed, so a kind
/// switched on later starts from the beginning.
public actor Analyst {
  private static let day: UInt32 = 86_400
  private static let arrivalKey = "arrival"
  private static let nightsKey = "nights"
  private static let daysKey = "days"

  private let store: Store
  private let health: any HealthSink
  private let defaults: UserDefaults
  private var busy = false
  private var latest = Dashboard()
  private let journalFile: URL
  private var journal: Journal
  private let calendar: Calendar

  public init(
    path: String, health: any HealthSink, suite: String? = nil, calendar: Calendar = .current
  ) throws {
    store = try Store(path: path)
    self.calendar = calendar
    journalFile = URL(filePath: path + ".journal")
    self.health = health
    defaults = suite.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    if let kept = try? JSONDecoder().decode(Journal.self, from: Data(contentsOf: journalFile)) {
      journal = kept
    } else {
      // Missing or unreadable: write it again from the records, which hold everything in it.
      journal = Journal()
      for key in [Self.nightsKey, Self.daysKey] { defaults.removeObject(forKey: "progress.\(key)") }
    }
  }

  /// Note the oldest of some newly stored records. Anything already exported past it will be redone.
  public static func recordsArrived(oldest: UInt32, defaults: UserDefaults = .standard) {
    let known = defaults.object(forKey: arrivalKey) as? Int
    defaults.set(min(known ?? .max, Int(oldest)), forKey: arrivalKey)
  }

  /// Pass false for `trustingClock` while the strap's clock is known to be wrong: the screen is brought up to
  /// date but nothing is written down.
  public func update(trustingClock: Bool = true, now: Date = Date()) async throws -> Dashboard {
    guard !busy, let span = try store.recordSpan(now: now) else { return latest }
    busy = true
    defer { busy = false }
    let profile = try await health.profile()
    if trustingClock {
      try await redoIfRecordsCameLate()
      try journalNights(span)
      if let profile { try journalDays(span, profile: profile) }
    }
    try describe(through: span.upperBound, profile: profile, now: now)
    guard trustingClock else { return latest }
    try await exportMinutes(span)
    try await exportBeats(span)
    try await exportNights()
    if let profile {
      try await exportFitness(profile)
      try await exportWorkouts(span, profile: profile)
    }
    return latest
  }

  // MARK: The screen

  private func describe(through newest: UInt32, profile: Profile?, now: Date) throws {
    let readings = try store.readings(in: newest - min(newest, 36 * 3_600)..<newest + 1)
    var dashboard = Dashboard()
    dashboard.newest = newest
    dashboard.journal = journal
    for session in SleepFinder.sessions(in: readings)
    where session.start >= (journal.nights.last?.id ?? 0) {
      let vitals = Night(session: session, from: readings).vitals
      dashboard.journal.add(.init(session: session, vitals: vitals))
    }
    let midnight = UInt32(calendar.startOfDay(for: now).timeIntervalSince1970)
    let today = readings.filter { $0.unix >= midnight }
    dashboard.heart = Dictionary(grouping: today) { $0.unix / 60 }
      .compactMap { slot, group in
        guard let average = group.compactMap({ $0.heartRate.map(Double.init) }).mean else {
          return nil
        }
        return .init(minute: Date(timeIntervalSince1970: Double(slot * 60)), average: average)
      }.sorted { $0.minute < $1.minute }
    dashboard.stepsToday = StepCounter.perMinute(today).values.reduce(0, +)
    if let profile {
      let resting = restingHeartRate(readings, through: newest)
      dashboard.active = ActiveMinutes(
        readings: today, restingHeartRate: resting, profile: profile)
      dashboard.workouts = Workout.find(in: today, restingHeartRate: resting, profile: profile)
    }
    latest = dashboard
  }

  // MARK: The journal

  private func journalNights(_ span: ClosedRange<UInt32>) throws {
    let reach: UInt32 = 36 * 3_600
    while let from = try store.firstRecord(from: progress(Self.nightsKey) ?? span.lowerBound),
      from < span.upperBound
    {
      let limit = min(from + reach, span.upperBound)
      let readings = try store.readings(in: from..<limit + 1)
      let finished = SleepFinder.sessions(in: readings)
        .filter { $0.end + SleepFinder.settled <= limit }
      for session in finished {
        let vitals = Night(session: session, from: readings).vitals
        journal.add(.init(session: session, vitals: vitals))
      }
      if let last = finished.last {
        try saveJournal()
        advance(Self.nightsKey, to: last.end)
      } else {
        guard limit < span.upperBound else { return }
        // Nothing finished in a day and a half: move on, keeping a day so no night is cut in two.
        advance(Self.nightsKey, to: from + reach - Self.day)
      }
    }
  }

  private func journalDays(_ span: ClosedRange<UInt32>, profile: Profile) throws {
    while let from = try store.firstRecord(from: progress(Self.daysKey) ?? span.lowerBound) {
      // Asking the calendar, because a day is not always 24 hours long.
      let date = Date(timeIntervalSince1970: Double(from))
      guard let day = calendar.dateInterval(of: .day, for: date) else { return }
      let start = UInt32(day.start.timeIntervalSince1970)
      let end = UInt32(day.end.timeIntervalSince1970)
      guard end <= span.upperBound else { return }
      let readings = try store.readings(in: start..<end)
      let resting = restingHeartRate(readings, through: end)
      journal.add(
        .init(
          start: start, steps: StepCounter.perMinute(readings).values.reduce(0, +),
          active: ActiveMinutes(readings: readings, restingHeartRate: resting, profile: profile),
          workouts: Workout.find(in: readings, restingHeartRate: resting, profile: profile)))
      try saveJournal()
      advance(Self.daysKey, to: end)
    }
  }

  private func saveJournal() throws {
    try JSONEncoder().encode(journal).write(to: journalFile, options: .atomic)
  }

  // MARK: Exporting

  private func exportMinutes(_ span: ClosedRange<UInt32>) async throws {
    try await exportWindows(.heart, length: 3_600, unit: 60, span) { hour in
      let readings = try store.readings(in: hour)
      for (minute, group) in Dictionary(grouping: readings, by: { $0.unix / 60 * 60 }) {
        try await health.writeHeartRate(group, minute: minute)
      }
    }
    try await exportWindows(.steps, length: 3_600, unit: 60, span) { hour in
      // Counting needs the reading before the hour, which may be up to a minute back.
      let readings = try store.readings(in: hour.lowerBound - 60..<hour.upperBound)
      let minutes = StepCounter.perMinute(readings).filter { hour.contains($0.key) }
      if !minutes.isEmpty { try await health.writeSteps(minutes) }
    }
  }

  private func exportBeats(_ span: ClosedRange<UInt32>) async throws {
    let length = BeatWindow.length
    for kind in [HealthKind.beats, .sdnn, .rmssd] {
      try await exportWindows(kind, length: length, unit: length, span) { range in
        let readings = try store.readings(in: range)
        if let window = BeatWindow(start: range.lowerBound, readings: readings) {
          try await health.write(kind, window)
        }
      }
    }
  }

  /// Walks over the stretches holding records. The last one is left until it can no longer be filling.
  private func exportWindows(
    _ kind: HealthKind, length: UInt32, unit: UInt32, _ span: ClosedRange<UInt32>,
    write: (Range<UInt32>) async throws -> Void
  ) async throws {
    guard health.allows(kind) else { return }
    while let next = try store.firstRecord(from: progress(kind.rawValue) ?? span.lowerBound) {
      let start = next / unit * unit
      let end = min(start + length, span.upperBound / unit * unit)
      guard end > start else { return }
      try await write(start..<end)
      advance(kind.rawValue, to: end)
    }
  }

  private func exportNights() async throws {
    for kind in [HealthKind.sleep, .resting, .breathing, .oxygen] where health.allows(kind) {
      for entry in journal.nights where entry.id > progress(kind.rawValue) ?? 0 {
        let session = entry.session
        let readings = try store.readings(in: session.start..<session.end)
        try await health.write(kind, Night(session: session, from: readings))
        advance(kind.rawValue, to: session.end)
      }
    }
  }

  /// Weekly, from a week's typical resting rate: a single night is too noisy to call fitness.
  private func exportFitness(_ profile: Profile) async throws {
    let key = HealthKind.fitness.rawValue
    guard health.allows(.fitness) else { return }
    let nights = journal.nights.filter { !$0.session.isNap }
    for end in nights.map(\.id) where end >= (progress(key) ?? 0) + 7 * Self.day {
      let week = nights.filter { $0.id <= end && $0.id + 7 * Self.day >= end }
        .compactMap(\.vitals.restingHeartRate)
      guard week.count >= 4, let typical = week.median else { continue }
      try await health.writeFitness(profile.vo2Max(restingHeartRate: typical), on: end)
      advance(key, to: end)
    }
  }

  private func exportWorkouts(_ span: ClosedRange<UInt32>, profile: Profile) async throws {
    let settled: UInt32 = 5 * 60
    let key = HealthKind.workout.rawValue
    guard health.allows(.workout) else { return }
    while let from = try store.firstRecord(from: progress(key) ?? span.lowerBound),
      from < span.upperBound
    {
      let limit = min(from + 12 * 3_600, span.upperBound)
      let readings = try store.readings(in: from..<limit + 1)
      let found = Workout.find(
        in: readings, restingHeartRate: restingHeartRate(readings, through: limit), profile: profile
      )
      let finished = found.filter { $0.end + settled <= limit }
      for workout in finished {
        try await health.write(workout, profile: profile)
        advance(key, to: workout.end)
      }
      guard limit < span.upperBound else { return }
      // Resume from a workout still under way, or just before the edge in case one was starting.
      let resume = found.first { $0.end + settled > limit }?.start ?? limit - 900
      advance(key, to: max(resume, from + 3_600))
    }
  }

  // MARK: Progress

  /// A strap whose clock was wrong can deliver old records after newer ones. Everything since the last night
  /// that ended before them is taken back and written again.
  private func redoIfRecordsCameLate() async throws {
    guard let noted = defaults.object(forKey: Self.arrivalKey) as? Int else { return }
    let arrived = UInt32(clamping: noted)
    let keys = HealthKind.allCases.map(\.rawValue) + [Self.nightsKey, Self.daysKey]
    if arrived >= Store.earliest, keys.contains(where: { (progress($0) ?? 0) > arrived }) {
      let safe = journal.nights.last { $0.id <= arrived }?.id ?? 0
      try await health.erase(since: safe)
      journal.nights.removeAll { $0.id > safe }
      journal.days.removeAll { $0.start + Self.day > safe }
      try saveJournal()
      for key in keys where (progress(key) ?? 0) > safe {
        defaults.set(Int(safe), forKey: "progress.\(key)")
      }
    }
    // Still older records may have been noted while erasing.
    if defaults.integer(forKey: Self.arrivalKey) == noted {
      defaults.removeObject(forKey: Self.arrivalKey)
    }
  }

  private func progress(_ key: String) -> UInt32? {
    (defaults.object(forKey: "progress.\(key)") as? Int).map { UInt32(clamping: $0) }
  }

  private func advance(_ key: String, to unix: UInt32) {
    defaults.set(Int(max(unix, progress(key) ?? 0)), forKey: "progress.\(key)")
  }

  /// The last night measured by then, or the slowest heart rate around until there has been one.
  private func restingHeartRate(_ readings: [Reading], through unix: UInt32) -> Double {
    journal.nights.last { $0.id <= unix && $0.vitals.restingHeartRate != nil }?.vitals
      .restingHeartRate
      ?? readings.compactMap { $0.heartRate.map(Double.init) }.quantile(0.05) ?? 60
  }
}
