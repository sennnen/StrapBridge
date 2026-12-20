import Foundation

/// The figures worth keeping for good. All of it can be worked out again from the raw records, but not while
/// someone waits for a screen.
public struct Journal: Codable, Equatable, Sendable {
  public struct Night: Codable, Hashable, Identifiable, Sendable {
    public let session: SleepSession
    public let vitals: NightVitals
    public var id: UInt32 { session.end }
    public init(session: SleepSession, vitals: NightVitals) {
      self.session = session
      self.vitals = vitals
    }
  }
  public struct Day: Codable, Equatable, Identifiable, Sendable {
    /// Midnight where the wearer was.
    public let start: UInt32
    public let steps: Int
    /// Minutes at moderate and at hard effort, and minutes with enough readings to tell.
    public let moderate: Int
    public let hard: Int
    public let worn: Int
    public let workouts: [Workout]
    public var id: UInt32 { start }
    /// A hard minute counts as two.
    public var total: Int { moderate + 2 * hard }
    public init(start: UInt32, steps: Int, active: ActiveMinutes, workouts: [Workout]) {
      self.start = start
      self.steps = steps
      moderate = active.moderate
      hard = active.hard
      worn = active.levels.count
      self.workouts = workouts
    }
  }
  /// Oldest first.
  public var nights: [Night] = []
  public var days: [Day] = []
  public init() {}

  mutating func add(_ night: Night) {
    nights.removeAll { $0.id == night.id }
    nights.append(night)
    nights.sort { $0.id < $1.id }
  }

  mutating func add(_ day: Day) {
    days.removeAll { $0.id == day.id }
    days.append(day)
    days.sort { $0.id < $1.id }
  }
}

/// How today's effort compares with the wearer's own finished days.
public enum DayVerdict: Sendable {
  case lighter, usual, harder

  /// The fewest minutes of readings that make a day worth comparing with.
  static let wornEnough = 600
  private static let window = 30

  /// Usual is the middle half of recent days, because rest days pull an average about. Nil until there are
  /// enough of them.
  public init?(_ total: Int, after days: [Journal.Day]) {
    guard let usual = Self.usual(after: days) else { return nil }
    self = Double(total) < usual.lowerBound ? .lighter : Double(total) > usual.upperBound ? .harder : .usual
  }

  /// The middle half of recent days' totals.
  public static func usual(after days: [Journal.Day]) -> ClosedRange<Double>? {
    let past = days.filter { $0.worn >= wornEnough }.suffix(window).map { Double($0.total) }
    guard past.count >= Recovery.nightsNeeded, let low = past.quantile(0.25),
      let high = past.quantile(0.75)
    else { return nil }
    return low...high
  }
}

/// How last night compares with the wearer's own recent nights. This is the app's own sum, not WHOOP's, and no
/// study has tested it: each part is measured in usual night-to-night swings, the parts are averaged by
/// weight, and 50 means an ordinary night.
public struct Recovery: Equatable, Sendable {
  public enum Part: CaseIterable, Sendable {
    case variability, restingHeartRate, sleep
    var weight: Double {
      switch self {
      case .variability: 0.5
      case .restingHeartRate: 0.3
      case .sleep: 0.2
      }
    }
  }
  public static let nightsNeeded = 5
  private static let window: UInt32 = 30 * 86_400

  public let score: Int
  /// For each part, how many usual swings better (above zero) or worse than normal it was.
  public let parts: [Part: Double]

  /// Nil until there are enough earlier nights, or when the night lacks the heart measurements.
  public init?(_ night: Journal.Night, after earlier: [Journal.Night]) {
    let usual = Self.comparable(to: night, in: earlier)
    /// `leastSwing` stops a few near-identical nights from making a tiny change look dramatic.
    func swings(_ leastSwing: Double, _ value: (Journal.Night) -> Double?) -> Double? {
      let past = usual.compactMap(value)
      guard past.count >= Self.nightsNeeded, let now = value(night), let mean = past.mean,
        let deviation = past.deviation
      else { return nil }
      return max(-3, min(3, (now - mean) / max(deviation, leastSwing)))
    }
    var parts: [Part: Double] = [:]
    // Variability is judged on a log scale, where its ups and downs are even.
    parts[.variability] = swings(0.08) { $0.vitals.rmssd.map { log($0) } }
    parts[.restingHeartRate] = swings(1.5) { $0.vitals.restingHeartRate }.map { -$0 }
    parts[.sleep] = swings(1_800) { Double($0.session.asleepSeconds) }
    guard parts[.variability] != nil || parts[.restingHeartRate] != nil else { return nil }
    let weight = parts.keys.reduce(0) { $0 + $1.weight }
    let total = parts.reduce(0) { $0 + $1.key.weight * $1.value } / weight
    score = Int((50 * (1 + erf(total / 2.0.squareRoot()))).rounded())
    self.parts = parts
  }

  /// The full nights of the last thirty days that ended before this one began.
  public static func comparable(to night: Journal.Night, in earlier: [Journal.Night]) -> [Journal
    .Night]
  {
    earlier.filter {
      !$0.session.isNap && $0.session.end <= night.session.start
        && $0.session.end + window >= night.session.end
    }
  }
}

/// Where a figure normally lies for this wearer: one usual swing either side of the average.
public struct UsualRange: Equatable, Sendable {
  public let low: Double
  public let high: Double
  public var middle: Double { (low + high) / 2 }
  public init?(_ values: [Double]) {
    guard values.count >= Recovery.nightsNeeded, let mean = values.mean,
      let deviation = values.deviation
    else { return nil }
    low = mean - deviation
    high = mean + deviation
  }
}
