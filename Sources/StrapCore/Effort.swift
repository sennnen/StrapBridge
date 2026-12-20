import Foundation

public enum StepCounter {
  /// Steps taken in each minute. The counter restarts when the strap does, and skips ahead over time the
  /// strap was out of touch; neither is walking.
  public static func perMinute(_ readings: [Reading]) -> [UInt32: Int] {
    var minutes: [UInt32: Int] = [:]
    var before: (unix: UInt32, count: UInt16)?
    for reading in readings {
      guard let count = reading.stepCounter else { continue }
      if let before, count > before.count, reading.unix > before.unix {
        let taken = Int(count - before.count)
        let seconds = Int(reading.unix - before.unix)
        // The counter catches up in bursts, so allow ten seconds' worth of fast running.
        if seconds <= 60, taken <= 5 * max(seconds, 10) {
          minutes[reading.unix / 60 * 60, default: 0] += taken
        }
      }
      before = (reading.unix, count)
    }
    return minutes
  }
}

/// What the wearer's energy use and fitness depend on besides their heart.
public struct Profile: Equatable, Sendable {
  public enum Sex: Sendable { case female, male, unstated }
  public var age: Double
  public var sex: Sex
  public var kilograms: Double?
  public init(age: Double, sex: Sex, kilograms: Double?) {
    self.age = age
    self.sex = sex
    self.kilograms = kilograms
  }

  /// Tanaka et al. 2001.
  public var highestHeartRate: Double { 208 - 0.7 * age }

  /// Active kilocalories a minute at a heart rate: Keytel et al. 2005, less one MET of resting burn. The
  /// equation was fitted to exercise, so it is used only within workouts.
  public func activeKilocalories(atHeartRate rate: Double) -> Double? {
    guard let kilograms else { return nil }
    let male = -55.0969 + 0.6309 * rate + 0.1988 * kilograms + 0.2017 * age
    let female = -20.4022 + 0.4472 * rate - 0.1263 * kilograms + 0.074 * age
    let kilojoules =
      switch sex {
      case .male: male
      case .female: female
      case .unstated: (male + female) / 2
      }
    return max(0, kilojoules / 4.184 - kilograms / 60)
  }

  /// Uth et al. 2004: fitness from the ratio of highest to resting heart rate, in ml/kg/min.
  public func vo2Max(restingHeartRate: Double) -> Double {
    15.3 * highestHeartRate / restingHeartRate
  }
}

/// How hard the body worked in each minute, as a share of heart rate reserve: 0 at rest, 1 at the highest
/// heart rate. A minute with a still wrist is 0, because a racing heart in a still body is stress, heat or
/// coffee, not work.
public struct ActiveMinutes: Equatable, Sendable {
  /// By the start of the minute. Minutes without enough heart data are missing, not 0.
  public let levels: [UInt32: Double]

  /// The ACSM boundaries for moderate and for hard (it says vigorous).
  public static let moderateLevel = 0.4
  public static let hardLevel = 0.6

  public init(levels: [UInt32: Double]) { self.levels = levels }

  public init(readings: [Reading], restingHeartRate: Double, profile: Profile) {
    let reserve = profile.highestHeartRate - restingHeartRate
    guard reserve > 0, let first = readings.first?.unix, let last = readings.last?.unix else {
      levels = [:]
      return
    }
    let origin = first / 60 * 60
    let turns = SleepFinder.wristTurns(readings, from: origin, to: last)
    let perMinute = Int(60 / SleepFinder.slot)
    let steps = StepCounter.perMinute(readings)
    var found: [UInt32: Double] = [:]
    for (minute, group) in Dictionary(grouping: readings, by: { ($0.unix - origin) / 60 }) {
      let rates = group.compactMap { $0.heartRate.map(Double.init) }
      guard rates.count >= 30, let rate = rates.mean else { continue }
      let from = Int(minute) * perMinute
      let turned = turns[from..<min(from + perMinute, turns.count)].compactMap { $0 }
      let start = origin + minute * 60
      let isMoving = turned.reduce(0, +) >= 40 || steps[start, default: 0] >= 40
      found[start] = isMoving ? min(1, max(0, (rate - restingHeartRate) / reserve)) : 0
    }
    levels = found
  }

  public var moderate: Int {
    levels.values.count { $0 >= Self.moderateLevel && $0 < Self.hardLevel }
  }
  public var hard: Int { levels.values.count { $0 >= Self.hardLevel } }
  /// A hard minute counts as two moderate ones, as in the WHO's 2020 targets.
  public var total: Int { moderate + 2 * hard }
}

public struct Workout: Codable, Hashable, Sendable {
  public let start: UInt32
  public let end: UInt32
  public let averageHeartRate: Double
  public let highestHeartRate: Double
  public let activeKilocalories: Double?
  public let steps: Int
  /// Beats a minute shed in the minute after the hardest moment near the end.
  public let recovery: Double?

  /// At least ten minutes at moderate effort or above (40% of heart rate reserve, the ACSM boundary) with
  /// the wrist moving. A racing heart in a still body is not exercise.
  public static func find(
    in readings: [Reading], restingHeartRate: Double, profile: Profile
  ) -> [Workout] {
    let reserve = profile.highestHeartRate - restingHeartRate
    guard reserve > 0, let first = readings.first?.unix, let last = readings.last?.unix else {
      return []
    }
    let origin = first / 60 * 60
    let byMinute = Dictionary(grouping: readings) { ($0.unix - origin) / 60 }
    let steps = StepCounter.perMinute(readings)
    let active = ActiveMinutes(
      readings: readings, restingHeartRate: restingHeartRate, profile: profile)
    let effort = (0...(last - origin) / 60).map {
      active.levels[origin + $0 * 60, default: 0] >= ActiveMinutes.moderateLevel
    }
    var bouts: [Range<Int>] = []
    for at in effort.indices where effort[at] {
      // A pause of up to three minutes, for a set or a crossing, does not end a workout.
      if let bout = bouts.last, at - bout.upperBound <= 3 {
        bouts[bouts.count - 1] = bout.lowerBound..<at + 1
      } else {
        bouts.append(at..<at + 1)
      }
    }
    return bouts.filter { $0.count >= 10 }.compactMap { bout in
      let start = origin + UInt32(bout.lowerBound) * 60
      let end = origin + UInt32(bout.upperBound) * 60
      let during = readings.filter { $0.unix >= start && $0.unix < end }
      let rates = during.compactMap { $0.heartRate.map(Double.init) }
      guard let average = rates.mean, let highest = rates.max() else { return nil }
      let energy = bout.reduce(0.0 as Double?) { sum, minute in
        guard let sum else { return nil }
        let rate = byMinute[UInt32(minute), default: []].compactMap {
          $0.heartRate.map(Double.init)
        }
        guard let rate = rate.mean else { return sum }
        return profile.activeKilocalories(atHeartRate: rate).map { sum + $0 }
      }
      return Workout(
        start: start, end: end, averageHeartRate: average, highestHeartRate: highest,
        activeKilocalories: energy,
        steps: bout.reduce(0) { $0 + steps[origin + UInt32($1) * 60, default: 0] },
        recovery: recovery(
          readings.filter { $0.unix + 180 >= end && $0.unix < end + 90 }, before: end,
          hardEnough: restingHeartRate + 0.6 * reserve))
    }
  }

  private static func recovery(
    _ readings: [Reading], before end: UInt32, hardEnough: Double
  ) -> Double? {
    func rate(around unix: UInt32) -> Double? {
      let near = readings.filter { $0.unix + 5 >= unix && $0.unix <= unix + 5 }
        .compactMap { $0.heartRate.map(Double.init) }
      return near.count >= 6 ? near.mean : nil
    }
    // The last of equal peaks: recovery starts when the effort stops, not when it plateaued.
    let peak = readings.filter { $0.unix < end }
      .compactMap { reading in rate(around: reading.unix).map { (reading.unix, $0) } }
      .max { ($0.1, $0.0) < ($1.1, $1.0) }
    guard let peak, peak.1 >= hardEnough, let after = rate(around: peak.0 + 60) else { return nil }
    return peak.1 > after ? peak.1 - after : nil
  }
}
