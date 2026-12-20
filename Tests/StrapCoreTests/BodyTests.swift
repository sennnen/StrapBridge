import Foundation
import Testing

@testable import StrapCore

private let origin: UInt32 = 1_800_000_000

/// Builds a stretch of seconds whose values depend on the second.
private func stretch(
  _ seconds: Range<UInt32>, rate: (UInt32) -> UInt8?, turning: Bool = false,
  beats: (UInt32) -> [UInt16] = { _ in [] }, steps: (UInt32) -> UInt16? = { _ in nil }
) -> [Reading] {
  seconds.map { second in
    // Turning means the wrist rolls 30° every five seconds.
    let angle = turning ? Float(second / 5 % 12) * .pi / 6 : 0
    return Reading(
      unix: origin + second, heartRate: rate(second), beats: beats(second),
      gravity: SIMD3(sin(angle), 0, cos(angle)), stepCounter: steps(second))
  }
}

@Suite struct ReadingTests {
  @Test func fieldsOutsideAnyPossibleRangeAreAbsent() throws {
    var payload = [UInt8](repeating: 0, count: 112)
    payload[0] = 47
    payload[1] = 18
    payload[15] = 182
    payload[74] = 0x88
    guard case .record(let record) = Packet(payload) else {
      Issue.record("not a record")
      return
    }
    #expect(Reading(record) == Reading(unix: 0, stepCounter: 0))
  }
}

@Suite struct BeatTests {
  /// Alternating 950 and 1050 ms: every step is 100 ms, and every beat sits 50 ms from the mean.
  @Test func variabilityMatchesAHandWorkedRhythm() throws {
    let readings = stretch(0..<300, rate: { _ in 60 }, beats: { [$0 % 2 == 0 ? 950 : 1_050] })
    let window = try #require(BeatWindow(start: origin, readings: readings))
    #expect(abs(window.rmssd! - 100) < 0.001)
    #expect(abs(window.sdnn! - 50) < 0.1)
    #expect(window.beats.filter(\.afterGap).count == 1)
  }

  @Test func aMissedBeatIsNotVariability() throws {
    let readings = stretch(
      0..<300, rate: { _ in 60 },
      beats: { second in second == 150 ? [] : [second == 151 ? 2_000 : 1_000] })
    let window = try #require(BeatWindow(start: origin, readings: readings))
    #expect(window.beats.filter { !$0.isClean }.map(\.interval) == [2_000])
    #expect(window.rmssd == 0)
    #expect(window.sdnn == 0)
  }

  @Test func beatsEitherSideOfAGapAreNeverCompared() throws {
    let readings = stretch(
      0..<300, rate: { _ in 60 },
      beats: { (100..<120).contains($0) ? [] : [$0 < 100 ? 990 : 1_010] })
    let window = try #require(BeatWindow(start: origin, readings: readings))
    #expect(window.beats.filter(\.afterGap).count == 2)
    #expect(window.rmssd == 0)
  }

  @Test func tooFewBeatsGiveNoFigure() throws {
    let readings = stretch(0..<100, rate: { _ in 60 }, beats: { _ in [1_000] })
    let window = try #require(BeatWindow(start: origin, readings: readings))
    #expect(window.sdnn == nil && window.rmssd == nil && window.breathing == nil)
    #expect(BeatWindow(start: origin, readings: stretch(0..<9, rate: { _ in 60 })) == nil)
  }

  /// Every third beat mistimed still leaves two thirds of the window covered, but nothing to trust.
  @Test func aNoisyWindowGivesNoFigure() throws {
    let readings = stretch(0..<300, rate: { _ in 60 }, beats: { [$0 % 3 == 0 ? 1_350 : 1_000] })
    let window = try #require(BeatWindow(start: origin, readings: readings))
    #expect(window.beats.filter(\.isClean).count >= 150)
    #expect(window.sdnn == nil && window.rmssd == nil)
  }

  @Test(arguments: [9.0, 12, 15, 20]) func breathingIsReadFromTheHeart(rate: Double) throws {
    let readings = stretch(
      0..<300, rate: { _ in 60 },
      beats: { [UInt16(1_000 + 60 * sin(2 * .pi * rate / 60 * Double($0)))] })
    let window = try #require(BeatWindow(start: origin, readings: readings))
    #expect(abs(try #require(window.breathing) - rate) < 0.4)
  }

  /// At 40 beats a minute, 13 breaths also fit the beats as 27. Only the slower can be told apart.
  @Test(arguments: [10.0, 13, 16]) func aSlowHeartDoesNotDoubleTheBreathing(rate: Double) throws {
    var readings: [Reading] = []
    var clock = 0.0
    while clock < 298 {
      let interval = 1_500 + 60 * sin(2 * .pi * rate / 60 * clock)
      clock += interval / 1_000
      readings.append(
        Reading(unix: origin + UInt32(clock), heartRate: 40, beats: [UInt16(interval)]))
    }
    let window = try #require(BeatWindow(start: origin, readings: readings))
    #expect(abs(try #require(window.breathing) - rate) < 0.4)
  }

  @Test func aBeatOfNoLengthIsLeftOut() throws {
    let readings = stretch(0..<60, rate: { _ in 60 }, beats: { $0 == 0 ? [0, 1_000] : [1_000] })
    let window = try #require(BeatWindow(start: origin, readings: readings))
    #expect(window.beats.allSatisfy { $0.interval == 1_000 })
  }

  @Test func randomIntervalsClaimNoBreathing() throws {
    var seed: UInt64 = 7
    let readings = stretch(
      0..<300, rate: { _ in 60 },
      beats: { _ in
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return [UInt16(950 + (seed >> 33) % 100)]
      })
    #expect(try #require(BeatWindow(start: origin, readings: readings)).breathing == nil)
  }
}

@Suite struct SleepTests {
  /// Five waking hours that end two hours after `origin`, enough to compare a night against.
  private let evening = (0..<18_000).map { second -> Reading in
    let angle = Float(second / 5 % 12) * .pi / 6
    return Reading(
      unix: origin - 10_800 + UInt32(second), heartRate: 80,
      gravity: SIMD3(sin(angle), 0, cos(angle)))
  }

  @Test func aStillSlowHeartedNightIsFoundToTheMinute() throws {
    let night = stretch(7_200..<36_000, rate: { _ in 55 })
    let morning = stretch(36_000..<43_200, rate: { _ in 82 }, turning: true)
    let sessions = SleepFinder.sessions(in: evening + night + morning)
    let session = try #require(sessions.first)
    #expect(sessions.count == 1)
    #expect(abs(Int(session.start) - Int(origin + 7_200)) <= 60)
    #expect(abs(Int(session.end) - Int(origin + 36_000)) <= 60)
    #expect(session.spans.first?.start == session.start && session.spans.last?.end == session.end)
    #expect(zip(session.spans, session.spans.dropFirst()).allSatisfy { $0.end == $1.start })
  }

  @Test func sittingStillWithAnUnchangedHeartIsNotSleep() {
    let film = stretch(7_200..<14_400, rate: { _ in 79 })
    let after = stretch(14_400..<20_000, rate: { _ in 80 }, turning: true)
    #expect(SleepFinder.sessions(in: evening + film + after) == [])
  }

  @Test func aStrapOnTheBedsideTableIsNotSleep() {
    let table = stretch(7_200..<36_000, rate: { _ in nil })
    let morning = stretch(36_000..<43_200, rate: { _ in 82 }, turning: true)
    #expect(SleepFinder.sessions(in: evening + table + morning) == [])
  }

  @Test func aShortTripOutOfBedDoesNotSplitTheNight() throws {
    let readings =
      evening + stretch(7_200..<18_000, rate: { _ in 55 })
      + stretch(18_000..<19_200, rate: { _ in 75 }, turning: true)
      + stretch(19_200..<36_000, rate: { _ in 54 })
      + stretch(36_000..<40_000, rate: { _ in 80 }, turning: true)
    let sessions = SleepFinder.sessions(in: readings)
    #expect(sessions.count == 1)
    #expect(try #require(sessions.first).isAsleep(at: origin + 18_600) == false)
  }

  @Test func restingHeartRateIsTheSlowestHalfHour() {
    let readings =
      stretch(0..<3_600, rate: { _ in 60 }) + stretch(3_600..<5_400, rate: { _ in 48 })
      + stretch(5_400..<9_000, rate: { _ in 58 })
    #expect(NightVitals.slowestHalfHour(readings) == 48)
    #expect(NightVitals.slowestHalfHour(Array(readings.prefix(1_000))) == nil)
  }
}

@Suite struct EffortTests {
  private let profile = Profile(age: 30, sex: .male, kilograms: 75)

  @Test func stepsSurviveARestartAndIgnoreAJump() {
    let counts: [UInt16] = [100, 102, 104, 0, 2, 4, 900, 902]
    let readings = counts.enumerated().map {
      Reading(unix: origin + UInt32($0.offset), stepCounter: $0.element)
    }
    #expect(StepCounter.perMinute(readings).values.reduce(0, +) == 10)
  }

  /// Worked by hand from Keytel's published equation at 150 bpm, less one MET.
  @Test func energyMatchesThePublishedEquation() throws {
    let kilojoules = -55.0969 + 94.635 + 14.91 + 6.051
    let expected = kilojoules / 4.184 - 1.25
    #expect(abs(try #require(profile.activeKilocalories(atHeartRate: 150)) - expected) < 0.001)
    #expect(
      Profile(age: 30, sex: .male, kilograms: nil).activeKilocalories(atHeartRate: 150) == nil)
    #expect(abs(profile.vo2Max(restingHeartRate: 60) - 15.3 * 187 / 60) < 0.001)
  }

  @Test func aRunIsFoundAndAPanicIsNot() throws {
    let before = stretch(0..<1_200, rate: { _ in 70 }, turning: true)
    func after(_ second: UInt32) -> UInt8 { UInt8(max(90, 150 - Int(second - 3_000) / 2)) }
    let run =
      before + stretch(1_200..<3_000, rate: { _ in 150 }, turning: true)
      + stretch(3_000..<4_200, rate: after, turning: false)
    let found = Workout.find(in: run, restingHeartRate: 55, profile: profile)
    let workout = try #require(found.first)
    #expect(found.count == 1)
    #expect(abs(Int(workout.end - workout.start) - 1_800) <= 120)
    #expect(workout.highestHeartRate == 150)
    #expect(abs(try #require(workout.recovery) - 30) < 4)
    let still = before + stretch(1_200..<3_000, rate: { _ in 150 })
    #expect(Workout.find(in: still, restingHeartRate: 55, profile: profile) == [])
  }

  /// Age 40 and a resting rate of 60 leave a reserve of 120: moderate starts at 108 and hard at 132.
  @Test(arguments: [(107.0, 0, 0), (108, 10, 0), (131, 10, 0), (132, 0, 10)])
  func countsAMinuteByItsShareOfTheReserve(rate: Double, moderate: Int, hard: Int) {
    let profile = Profile(age: 40, sex: .unstated, kilograms: nil)
    func minutes(moving: Bool) -> ActiveMinutes {
      let readings = (0..<600).map { second -> Reading in
        let angle = moving ? Float(second / 5 % 12) * .pi / 6 : 0
        return Reading(
          unix: 60_000 + UInt32(second), heartRate: UInt8(rate),
          gravity: SIMD3(sin(angle), 0, cos(angle)))
      }
      return ActiveMinutes(readings: readings, restingHeartRate: 60, profile: profile)
    }
    let found = minutes(moving: true)
    #expect(found.moderate == moderate)
    #expect(found.hard == hard)
    #expect(found.total == moderate + 2 * hard)
    #expect(found.levels.count == 10)
    #expect(found.levels.values.allSatisfy { abs($0 - (rate - 60) / 120) < 0.001 })
    let still = minutes(moving: false)
    #expect(still.levels.count == 10)
    #expect(still.levels.values.allSatisfy { $0 == 0 })
  }
}
