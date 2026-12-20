import Foundation
import Testing

@testable import StrapCore

@Suite struct RecoveryTests {
  private func night(
    _ day: UInt32, hrv: Double?, resting: Double?, hours: Double = 7
  ) -> Journal.Night {
    let start = 1_800_000_000 + day * 86_400
    let end = start + UInt32(hours * 3_600)
    return .init(
      session: SleepSession(
        start: start, end: end, spans: [.init(start: start, end: end, stage: .light)]),
      vitals: NightVitals(restingHeartRate: resting, rmssd: hrv))
  }
  /// Ten nights that swing evenly about 50 ms, 55 bpm and 7 hours.
  private var usual: [Journal.Night] {
    (0..<10 as Range<UInt32>).map { day in
      let sign = day % 2 == 0 ? 1.0 : -1.0
      return night(day, hrv: exp(log(50) + 0.2 * sign), resting: 55 + 3 * sign, hours: 7 + sign)
    }
  }

  @Test func anOrdinaryNightScoresFifty() throws {
    #expect(try #require(Recovery(night(10, hrv: 50, resting: 55), after: usual)).score == 50)
  }

  @Test func eachPartPullsItsOwnWay() throws {
    func score(_ hrv: Double, _ resting: Double, _ hours: Double) throws -> Recovery {
      try #require(Recovery(night(10, hrv: hrv, resting: resting, hours: hours), after: usual))
    }
    #expect(try score(65, 55, 7).score > 60)
    #expect(try score(38, 55, 7).score < 40)
    #expect(try score(50, 51, 7).score > 60)
    #expect(try score(50, 59, 7).score < 40)
    #expect(try score(50, 55, 5).score < 40)
    // One swing better in everything lies above about 84% of nights. The swing here is a sample deviation,
    // which for ten alternating nights is a little over the step: sqrt(10 / 9).
    let better = try score(
      exp(log(50) + 0.2 * (10.0 / 9).squareRoot()), 55 - 3 * (10.0 / 9).squareRoot(),
      7 + (10.0 / 9).squareRoot())
    #expect(better.score == 84)
  }

  @Test func itWaitsForEnoughFullNights() {
    let tonight = night(10, hrv: 50, resting: 55)
    let nap = night(9, hrv: 50, resting: 55, hours: 1)
    #expect(Recovery(tonight, after: Array(usual.prefix(4)) + [nap]) == nil)
    #expect(Recovery(tonight, after: Array(usual.prefix(5))) != nil)
    // Nights from two months back say nothing about now, and later ones must not leak in.
    #expect(Recovery(night(70, hrv: 50, resting: 55), after: usual) == nil)
    #expect(Recovery(night(0, hrv: 50, resting: 55), after: usual) == nil)
  }

  @Test func aNightWithoutHeartFiguresIsNotScored() throws {
    #expect(Recovery(night(10, hrv: nil, resting: nil), after: usual) == nil)
    let partial = try #require(Recovery(night(10, hrv: nil, resting: 55), after: usual))
    #expect(partial.score == 50)
    #expect(partial.parts[.variability] == nil)
  }

  @Test func nearlyIdenticalNightsDoNotExaggerate() throws {
    let steady = (0..<8 as Range<UInt32>).map { night($0, hrv: 50, resting: 55) }
    let score = try #require(Recovery(night(8, hrv: 51, resting: 55), after: steady)).score
    #expect((50...58).contains(score))
  }
}

@Suite struct DayVerdictTests {
  private func days(_ totals: [Int], worn: Int = 700) -> [Journal.Day] {
    totals.enumerated().map { index, total in
      let levels = (0..<worn).map { minute in
        (UInt32(minute) * 60, minute < total ? ActiveMinutes.moderateLevel : 0)
      }
      return Journal.Day(
        start: UInt32(index) * 86_400, steps: 0,
        active: ActiveMinutes(levels: Dictionary(uniqueKeysWithValues: levels)), workouts: [])
    }
  }

  /// The middle half of 0, 10, 20, 30 and 40 runs from 10 to 30.
  @Test(arguments: [(9, DayVerdict.lighter), (10, .usual), (30, .usual), (31, .harder)])
  func comparesWithTheMiddleHalf(total: Int, verdict: DayVerdict) {
    #expect(DayVerdict(total, after: days([40, 0, 30, 10, 20])) == verdict)
  }

  @Test func usualIsTheMiddleHalf() {
    #expect(DayVerdict.usual(after: days([40, 0, 30, 10, 20])) == 10...30)
    #expect(DayVerdict.usual(after: days([0, 10, 20, 30])) == nil)
  }

  @Test func needsFiveDaysWornLongEnough() {
    #expect(DayVerdict(20, after: days([0, 10, 20, 30])) == nil)
    #expect(DayVerdict(20, after: days([0, 10, 20, 30, 40], worn: 599)) == nil)
  }
}
