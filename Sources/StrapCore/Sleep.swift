import Foundation

public enum SleepStage: Int, CaseIterable, Codable, Sendable { case awake, light, deep, rem }

public struct SleepSession: Codable, Hashable, Sendable {
  public struct Span: Codable, Hashable, Sendable {
    public let start: UInt32
    public let end: UInt32
    /// Nil where the wearer was asleep but the stage could not be judged.
    public let stage: SleepStage?
  }
  public let start: UInt32
  public let end: UInt32
  public let spans: [Span]

  public func seconds(in stage: SleepStage) -> UInt32 {
    spans.filter { $0.stage == stage }.reduce(0) { $0 + $1.end - $1.start }
  }
  /// Too short for its resting figures to stand for a night.
  public var isNap: Bool { asleepSeconds < 3 * 3_600 }
  public var asleepSeconds: UInt32 { end - start - seconds(in: .awake) }
  public func isAsleep(at unix: UInt32) -> Bool {
    spans.contains { $0.stage != .awake && $0.start <= unix && unix < $0.end }
  }
}

/// Finds when the wearer slept, from how the wrist turns and how far the heart slows.
///
/// Rest is found with the rule of van Hees et al. (PLoS ONE 2015): no turn of the wrist beyond 5° for
/// five minutes. Rest alone also describes sitting through a film, so the heart must have slowed too.
public enum SleepFinder {
  static let slot: UInt32 = 5
  private static let quietTurn = 5.0
  private static let quietSlots = 60
  private static let joinWithinRest: UInt32 = 15 * 60
  private static let joinWithinNight: UInt32 = 60 * 60
  private static let shortest: UInt32 = 45 * 60
  private static let slowing = 0.92
  private static let wakingNeeded: UInt32 = 4 * 3_600
  /// Sleep is only called finished once this much wakefulness follows it.
  public static let settled: UInt32 = joinWithinNight

  public static func sessions(in readings: [Reading]) -> [SleepSession] {
    guard let first = readings.first?.unix, let last = readings.last?.unix else { return [] }
    let turns = wristTurns(readings, from: first, to: last)
    let worn = wornSlots(readings, from: first, count: turns.count)
    var rests: [Range<Int>] = []
    var runStart = 0
    for at in 0...turns.count {
      if at < turns.count, worn[at], let turn = turns[at], turn <= quietTurn { continue }
      if at - runStart >= quietSlots { rests.append(runStart..<at) }
      runStart = at + 1
    }
    let groups = joined(rests, within: Int(joinWithinRest / slot))
    func rates(_ keep: (Int) -> Bool) -> [Double] {
      readings.compactMap { reading in
        guard let rate = reading.heartRate, keep(Int((reading.unix - first) / slot)) else {
          return nil
        }
        return Double(rate)
      }
    }
    var resting = [Bool](repeating: false, count: turns.count)
    for group in groups { for at in group { resting[at] = true } }
    // Tossing in bed is not waking life, so a few restless hours cannot serve as the comparison.
    let active = resting.indices.filter { !resting[$0] && worn[$0] }.count
    let reference =
      UInt32(active) * slot >= wakingNeeded ? rates { !resting[$0] }.median : nil
    let long = groups.filter { UInt32($0.count) * slot >= 30 * 60 }
    let asleep: [Range<Int>]
    if let reference {
      asleep = long.filter { rates($0.contains).median.map { $0 <= slowing * reference } ?? false }
    } else {
      // With no waking hours to compare against, only a night's worth of rest is safe to call sleep.
      asleep = joined(long, within: Int(joinWithinNight / slot)).filter { night in
        let rested = long.filter { night.contains($0.lowerBound) }.reduce(0) { $0 + $1.count }
        return UInt32(rested) * slot >= 3 * 3_600
      }
    }
    return joined(asleep, within: Int(joinWithinNight / slot)).compactMap { night in
      let start = first + UInt32(night.lowerBound) * slot
      let end = first + UInt32(night.upperBound) * slot
      guard end - start >= shortest else { return nil }
      let within = readings.filter { $0.unix >= start && $0.unix < end }
      return SleepStager.session(start: start, end: end, readings: within)
    }
  }

  private static func joined(_ ranges: [Range<Int>], within gap: Int) -> [Range<Int>] {
    ranges.reduce(into: []) { merged, next in
      if let last = merged.last, next.lowerBound - last.upperBound <= gap {
        merged[merged.count - 1] = last.lowerBound..<next.upperBound
      } else {
        merged.append(next)
      }
    }
  }

  private static func wornSlots(_ readings: [Reading], from first: UInt32, count: Int) -> [Bool] {
    var worn = [Bool](repeating: false, count: count)
    for reading in readings where reading.heartRate != nil {
      // Rates can arrive every few seconds, so one vouches for its neighbours as well.
      let at = Int((reading.unix - first) / slot)
      for near in max(0, at - 1)...min(count - 1, at + 1) { worn[near] = true }
    }
    return worn
  }

  /// Degrees the wrist turned between each five seconds and the five before.
  static func wristTurns(_ readings: [Reading], from start: UInt32, to end: UInt32) -> [Double?] {
    var sums = [SIMD3<Float>](repeating: .zero, count: Int((end - start) / slot) + 1)
    for reading in readings where reading.unix >= start && reading.unix <= end {
      if let gravity = reading.gravity { sums[Int((reading.unix - start) / slot)] += gravity }
    }
    let directions = sums.map { sum -> SIMD3<Float>? in
      let length = (sum * sum).sum().squareRoot()
      return length > 0 ? sum / length : nil
    }
    return directions.indices.map { at in
      guard at > 0, let before = directions[at - 1], let now = directions[at] else { return nil }
      return Double(acos(min(1, max(-1, (before * now).sum())))) * 180 / .pi
    }
  }
}
