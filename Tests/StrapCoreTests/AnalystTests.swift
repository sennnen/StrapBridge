import Foundation
import Testing

@testable import StrapCore

/// Stands in for Apple Health: writing the same thing again replaces it.
private final class FakeHealth: HealthSink, @unchecked Sendable {
  struct Broken: Error {}
  private let lock = NSLock()
  private var held: [String: String] = [:]
  private var starts: [String: UInt32] = [:]
  private var writes = 0
  var refused: Set<HealthKind> = []
  /// Every so many writes, one fails after half of it was saved.
  var failEvery = 0

  var contents: [String: String] { lock.withLock { held } }
  var writeCount: Int { lock.withLock { writes } }

  private func put(_ kind: HealthKind, _ items: [(UInt32, String)]) throws {
    try lock.withLock {
      writes += 1
      let fails = failEvery > 0 && writes % failEvery == 0
      for (start, value) in fails ? Array(items.prefix(items.count / 2)) : items {
        held["\(kind.rawValue) \(start)"] = value
        starts["\(kind.rawValue) \(start)"] = start
      }
      if fails { throw Broken() }
    }
  }

  func allows(_ kind: HealthKind) -> Bool { !refused.contains(kind) }
  func profile() async throws -> Profile? { Profile(age: 30, sex: .unstated, kilograms: 75) }
  func writeHeartRate(_ readings: [Reading], minute: UInt32) async throws {
    try put(.heart, readings.map { ($0.unix, "\($0.heartRate ?? 0)") })
  }
  func writeSteps(_ minutes: [UInt32: Int]) async throws {
    try put(.steps, minutes.map { ($0, "\($1)") })
  }
  func write(_ kind: HealthKind, _ window: BeatWindow) async throws {
    try put(kind, [(window.start, "\(window.beats.count) \(window.rmssd ?? 0)")])
  }
  func write(_ kind: HealthKind, _ night: Night) async throws {
    try put(
      kind, night.session.spans.map { ($0.start, "\($0.end) \(String(describing: $0.stage))") })
  }
  func writeFitness(_ value: Double, on end: UInt32) async throws {
    try put(.fitness, [(end, "\(value)")])
  }
  func write(_ workout: Workout, profile: Profile) async throws {
    try put(.workout, [(workout.start, "\(workout.end)")])
  }
  func erase(since unix: UInt32) async throws {
    lock.withLock {
      for (key, start) in starts where start >= unix {
        held[key] = nil
        starts[key] = nil
      }
    }
  }
}

@Suite struct AnalystTests {
  private static let begin: UInt32 = 1_800_000_000 / 60 * 60 + 17
  private static let count = 28_000

  /// Over four waking hours with a run in them, two hours asleep and an hour and a half up again.
  private static let day: [HistoryRecord] = (0..<count).map { second in
    let asleep = (15_600..<22_800).contains(second)
    let running = (3_600..<5_400).contains(second)
    let angle = asleep ? 0 : Float(second / 5 % 12) * .pi / 6
    var payload = [UInt8](repeating: 0, count: 112)
    func put<T>(_ value: T, _ at: Int) {
      withUnsafeBytes(of: value) { payload.replaceSubrange(at..<at + $0.count, with: $0) }
    }
    let unix = begin + UInt32(second)
    payload[0] = 47
    payload[1] = 18
    put(UInt32(second), 3)
    put(unix, 7)
    let rate: UInt8 = asleep ? 55 : running ? 155 : 80
    payload[14] = rate
    payload[15] = 1
    put(UInt16(60_000 / Int(rate)), 16)
    put(sin(angle), 37)
    put(Float(0), 41)
    put(cos(angle), 45)
    put(UInt16(min(second, 15_600)), 49)
    put(Int16(3_400), 65)
    return HistoryRecord(version: 18, index: UInt32(second), unixSeconds: unix, payload: payload)
  }

  /// One phone: a store being filled, and an analyst passing it on.
  private final class Phone {
    let health = FakeHealth()
    let store: Store
    let analyst: Analyst
    let defaults: UserDefaults
    private let suite = "test.\(UUID().uuidString)"
    private let path: String
    /// Midnight falls four hours in, before the sleep.
    private static func analyst(_ path: String, _ health: FakeHealth, _ suite: String) throws
      -> Analyst
    {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = TimeZone(secondsFromGMT: 12 * 3_600)!
      return try Analyst(path: path, health: health, suite: suite, calendar: calendar)
    }
    func relaunched() throws -> Analyst { try Self.analyst(path, health, suite) }
    func spoilJournal() throws { try Data("{".utf8).write(to: URL(filePath: path + ".journal")) }
    init() throws {
      let path = FileManager.default.temporaryDirectory.appending(path: "\(suite).db").path
      store = try Store(path: path)
      self.path = path
      analyst = try Self.analyst(path, health, suite)
      defaults = try #require(UserDefaults(suiteName: suite))
    }
    deinit { UserDefaults.standard.removePersistentDomain(forName: suite) }

    func receive(_ records: ArraySlice<HistoryRecord>) throws {
      for record in records { try store.save(record) }
      try store.commit()
      if let oldest = records.first {
        Analyst.recordsArrived(oldest: oldest.unixSeconds, defaults: defaults)
      }
    }
    @discardableResult func update(_ other: Analyst? = nil) async throws -> Dashboard {
      try await (other ?? analyst).update(now: Date(timeIntervalSince1970: Double(begin) + 86_400))
    }
  }

  private static func wholeDay() async throws -> [String: String] {
    let phone = try Phone()
    try phone.receive(day[...])
    try await phone.update()
    return phone.health.contents
  }

  @Test func everythingIsExportedOnceFinished() async throws {
    let health = try await Self.wholeDay()
    func starts(_ kind: HealthKind) -> [UInt32] {
      health.keys.filter { $0.hasPrefix("\(kind.rawValue) ") }
        .compactMap { UInt32($0.split(separator: " ")[1]) }.sorted()
    }
    let last = Self.begin + UInt32(Self.count) - 1
    #expect(starts(.heart) == Array(Self.begin..<last / 60 * 60))
    #expect(starts(.beats).count == Int(last / 300 - Self.begin / 300))
    #expect(starts(.workout).count == 1)
    let steps = health.filter { $0.key.hasPrefix("steps ") }.compactMap { Int($0.value) }
    #expect(steps.reduce(0, +) == 15_600)
    let asleep = try #require(starts(.sleep).first)
    #expect(abs(Int(asleep) - Int(Self.begin) - 15_600) <= 600)
  }

  @Test func smallSyncsGiveTheSameAsOneLargeOne() async throws {
    let phone = try Phone()
    var at = 0
    for size in [1, 59, 61, 700, 3_541, 8_000, 2_222, 9_999, Self.count] {
      try phone.receive(Self.day[at..<min(at + size, Self.count)])
      at = min(at + size, Self.count)
      try await phone.update()
    }
    #expect(try await phone.health.contents == Self.wholeDay())
  }

  @Test func failuresHalfwayLoseNothing() async throws {
    let phone = try Phone()
    phone.health.failEvery = 150
    try phone.receive(Self.day[...])
    var failures = 0
    while true {
      do {
        try await phone.update()
        break
      } catch is FakeHealth.Broken { failures += 1 }
      try #require(failures < 100)
    }
    #expect(failures > 2)
    #expect(try await phone.health.contents == Self.wholeDay())
  }

  @Test func aKindAllowedLaterStartsFromTheBeginning() async throws {
    let phone = try Phone()
    phone.health.refused = [.steps, .sleep, .workout, .sdnn]
    try phone.receive(Self.day[...])
    try await phone.update()
    #expect(
      !phone.health.contents.keys.contains { $0.hasPrefix("sleep ") || $0.hasPrefix("steps ") })
    let before = phone.health.writeCount
    phone.health.refused = []
    try await phone.update()
    #expect(try await phone.health.contents == Self.wholeDay())
    // Heart rate was already there and is not sent again.
    #expect(phone.health.writeCount - before < 200)
  }

  @Test func theJournalKeepsTheNightAndTheFinishedDay() async throws {
    let phone = try Phone()
    try phone.receive(Self.day[...])
    let journal = try await phone.update().journal
    let night = try #require(journal.nights.first)
    #expect(journal.nights.count == 1)
    #expect(abs(Int(night.session.asleepSeconds) - 7_200) <= 900)
    #expect(night.vitals.restingHeartRate == 55)
    // Half an hour at 155, with 55 at rest and 187 at most, is 76% of the reserve. It starts 17 seconds into
    // a minute, so the first and last minutes are part rest. Steps after midnight are the next day's.
    let day = try #require(journal.days.first)
    #expect(journal.days.count == 1)
    #expect(day.start == Self.begin - 17 - 14_400 + 2 * 14_400 - 86_400)
    #expect(day.steps == 14_382)
    #expect(day.moderate == 1)
    #expect(day.hard == 29)
    #expect(day.total == 59)
    #expect(day.workouts.count == 1)
    #expect(try await phone.update(phone.relaunched()).journal == journal)
    try phone.spoilJournal()
    #expect(try await phone.update(phone.relaunched()).journal == journal)
  }

  @Test func recordsThatComeLateAreNotSkipped() async throws {
    let phone = try Phone()
    try phone.receive(Self.day[12_000...])
    try await phone.update()
    try phone.receive(Self.day[..<12_000])
    let journal = try await phone.update().journal
    #expect(try await phone.health.contents == Self.wholeDay())
    #expect(journal.days.map(\.total) == [59])
  }
}
