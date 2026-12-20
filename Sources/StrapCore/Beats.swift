import Foundation

/// Five minutes of beats: the standard short window for heart rate variability.
public struct BeatWindow: Equatable, Sendable {
  public struct Beat: Equatable, Sendable {
    /// Seconds from the start of the window.
    public let time: Double
    /// Milliseconds since the beat before.
    public let interval: Double
    /// False for a missed, doubled or mistimed beat, which must not count as variability.
    public let isClean: Bool
    /// True when nothing is known about what came just before.
    public let afterGap: Bool
  }

  public static let length: UInt32 = 300
  /// With less of the window covered than this, a figure would be guesswork.
  static let minimumCoverage = 0.5
  /// Where more beats than this had to be thrown out, the ones that passed are suspect too.
  static let mostRejected = 0.2

  public let start: UInt32
  public let beats: [Beat]
  public let sdnn: Double?
  public let rmssd: Double?
  /// Breaths a minute, read from the way breathing speeds and slows the heart.
  public let breathing: Double?

  public init?(start: UInt32, readings: [Reading]) {
    let beats = Self.timeline(start: start, readings: readings)
    guard !beats.isEmpty else { return nil }
    self.start = start
    self.beats = beats
    let clean = beats.filter(\.isClean)
    let covered = clean.reduce(0) { $0 + $1.interval } / 1000
    let steps = zip(beats, beats.dropFirst()).compactMap { before, after in
      before.isClean && after.isClean && !after.afterGap ? after.interval - before.interval : nil
    }
    guard covered >= Self.minimumCoverage * Double(Self.length), !steps.isEmpty,
      Double(beats.count - clean.count) <= Self.mostRejected * Double(beats.count)
    else {
      sdnn = nil
      rmssd = nil
      breathing = nil
      return
    }
    sdnn = clean.map(\.interval).deviation
    rmssd = steps.map { $0 * $0 }.mean?.squareRoot()
    breathing = Self.breathingRate(clean)
  }

  private static func timeline(start: UInt32, readings: [Reading]) -> [Beat] {
    var raw: [(time: Double, interval: Double, expected: Double?, gap: Bool)] = []
    var clock = 0.0
    for reading in readings where !reading.beats.isEmpty {
      let second = Double(reading.unix - start)
      let total = reading.beats.reduce(0) { $0 + Double($1) } / 1000
      // The strap reports a beat a second or two late, so only a larger slip is a real gap.
      var gap = raw.isEmpty || abs(second - (clock + total)) > 3
      if gap { clock = max(second - total, raw.last?.time ?? 0) }
      for beat in reading.beats where beat > 0 {
        clock += Double(beat) / 1000
        guard clock < Double(length) else { return judged(raw) }
        raw.append((clock, Double(beat), reading.heartRate.map { 60_000 / Double($0) }, gap))
        gap = false
      }
    }
    return judged(raw)
  }

  /// Malik's rule: an interval more than 20% from its neighbours is an artefact. The neighbours' median
  /// is the yardstick, so one bad beat cannot condemn the good one after it.
  private static func judged(
    _ raw: [(time: Double, interval: Double, expected: Double?, gap: Bool)]
  ) -> [Beat] {
    let possible = raw.map { beat in
      (300...2_000).contains(beat.interval)
        && beat.expected.map { abs(beat.interval / $0 - 1) <= 0.4 } ?? true
    }
    return raw.indices.map { at in
      let near = (max(0, at - 5)...min(raw.count - 1, at + 5))
        .filter { possible[$0] }.map { raw[$0].interval }
      let clean =
        possible[at] && near.count >= 3
        && near.median.map { abs(raw[at].interval / $0 - 1) <= 0.2 } ?? false
      return Beat(
        time: raw[at].time, interval: raw[at].interval, isClean: clean, afterGap: raw[at].gap)
    }
  }

  /// Lomb-Scargle spectrum of the intervals, which needs no resampling and tolerates gaps. Returns nil
  /// unless one breathing frequency clearly stands out.
  private static func breathingRate(_ beats: [Beat]) -> Double? {
    guard beats.count >= 120, let mean = beats.map(\.interval).mean else { return nil }
    // Beats sample the breath, so a rhythm faster than half the heart rate shows up mirrored below it.
    let highest = min(0.45, 500 / mean)
    let power = stride(from: 0.1, through: highest, by: 0.0025).map { hertz -> (Double, Double) in
      let omega = 2 * Double.pi * hertz
      let (s, c) = beats.reduce((0.0, 0.0)) {
        ($0.0 + sin(2 * omega * $1.time), $0.1 + cos(2 * omega * $1.time))
      }
      let shift = atan2(s, c) / (2 * omega)
      var (cosine, sine, cosines, sines) = (0.0, 0.0, 0.0, 0.0)
      for beat in beats {
        let angle = omega * (beat.time - shift)
        cosine += (beat.interval - mean) * cos(angle)
        sine += (beat.interval - mean) * sin(angle)
        cosines += cos(angle) * cos(angle)
        sines += sin(angle) * sin(angle)
      }
      return (hertz, cosine * cosine / cosines + sine * sine / sines)
    }
    guard let peak = power.max(by: { $0.1 < $1.1 }), let typical = power.map(\.1).mean,
      peak.1 > 6 * typical, peak.0 > 0.1, peak.0 < highest - 0.0025
    else { return nil }
    return peak.0 * 60
  }
}
