import Foundation

/// What a night's sleep says about the body. Anything without enough evidence is nil.
public struct NightVitals: Codable, Hashable, Sendable {
  public var restingHeartRate: Double?
  public var rmssd: Double?
  public var sdnn: Double?
  public var breathing: Double?
  public var skinTemperature: Double?
  public var oxygen: Double?

  public init(
    restingHeartRate: Double? = nil, rmssd: Double? = nil, sdnn: Double? = nil,
    breathing: Double? = nil, skinTemperature: Double? = nil, oxygen: Double? = nil
  ) {
    self.restingHeartRate = restingHeartRate
    self.rmssd = rmssd
    self.sdnn = sdnn
    self.breathing = breathing
    self.skinTemperature = skinTemperature
    self.oxygen = oxygen
  }

  public init(session: SleepSession, readings: [Reading], windows: [BeatWindow]) {
    let asleep = readings.filter { session.isAsleep(at: $0.unix) }
    let inside = windows.filter {
      $0.start >= session.start && $0.start + BeatWindow.length <= session.end
        && session.isAsleep(at: $0.start + BeatWindow.length / 2)
    }
    func typical(_ values: [Double], atLeast count: Int) -> Double? {
      values.count >= count ? values.median : nil
    }
    restingHeartRate = Self.slowestHalfHour(asleep)
    rmssd = typical(inside.compactMap(\.rmssd), atLeast: 3)
    sdnn = typical(inside.compactMap(\.sdnn), atLeast: 3)
    breathing = typical(inside.compactMap(\.breathing), atLeast: 5)
    skinTemperature = typical(asleep.compactMap(\.skinTemperature), atLeast: 1_800)
    oxygen = typical(asleep.compactMap { $0.oxygen.map(Double.init) }, atLeast: 30)
  }

  /// The lowest average over any half hour asleep with nearly complete heart rate.
  static func slowestHalfHour(_ asleep: [Reading]) -> Double? {
    let rates = asleep.compactMap { reading in reading.heartRate.map { (reading.unix, Int($0)) } }
    var lowest: Double?
    var from = 0
    var total = 0
    for (at, (unix, rate)) in rates.enumerated() {
      total += rate
      while unix - rates[from].0 >= 1_800 {
        total -= rates[from].1
        from += 1
      }
      let count = at - from + 1
      if count >= 1_620 { lowest = min(lowest ?? .infinity, Double(total) / Double(count)) }
    }
    return lowest
  }
}
