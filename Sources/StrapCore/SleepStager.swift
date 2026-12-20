import Foundation

/// Judges sleep stages in 30-second epochs from wrist movement and heart rate.
///
/// The weights are fitted, not chosen: `SleepLab` trains them on overnight lab recordings using this same
/// feature code, and measures them on people the fit never saw. docs/sleep.md has the scores.
public enum SleepStager {
  public static let epoch: UInt32 = 30
  public static let featureCount = 16

  /// One row per epoch, or nil where there is too little heart rate nearby to judge.
  public static func features(
    start: UInt32, end: UInt32, readings: [Reading]
  ) -> [[Double]?] {
    let count = Int((end - start) / epoch)
    guard count > 0 else { return [] }
    var rates = [[Double]](repeating: [], count: count)
    for reading in readings where reading.unix >= start {
      let at = Int((reading.unix - start) / epoch)
      if at < count, let rate = reading.heartRate { rates[at].append(Double(rate)) }
    }
    let turns = SleepFinder.wristTurns(readings, from: start, to: end - 1)
    let perEpoch = Int(epoch / SleepFinder.slot)
    let turning: [Double?] = (0..<count).map { at in
      let known = turns[(at * perEpoch)..<min((at + 1) * perEpoch, turns.count)].compactMap { $0 }
      return known.isEmpty ? nil : log1p(known.reduce(0, +))
    }
    let rate = rates.map(\.mean)
    let known = rate.compactMap { $0 }
    guard known.count * 2 >= count, let typical = known.median,
      let low = known.quantile(0.1), let high = known.quantile(0.9)
    else { return [[Double]?](repeating: nil, count: count) }
    let spread = max(high - low, 4)
    let near = rate.smoothed(radius: 4)
    let wide = rate.smoothed(radius: 30)
    let movement = turning.smoothed(radius: 10)
    let restlessness = turning.smoothed(radius: 40)
    func unrest(_ at: Int, _ radius: Int) -> Double {
      let around = rate[max(0, at - radius)...min(count - 1, at + radius)].compactMap { $0 }
      return (around.deviation ?? 0) / spread
    }
    var sinceMove = 0.0
    var untilMove = [Double](repeating: 0, count: count)
    let moved = turning.map { ($0 ?? 0) > log1p(10) }
    for at in (0..<(count - 1)).reversed() { untilMove[at] = moved[at] ? 0 : untilMove[at + 1] + 1 }
    return (0..<count).map { at in
      sinceMove = moved[at] ? 0 : sinceMove + 1
      guard let here = near[at], let wide = wide[at], let movement = movement[at],
        let restlessness = restlessness[at]
      else { return nil }
      let level = (here - typical) / spread
      let night = Double(at) / 960
      let before = near[max(0, at - 12)].map { (here - $0) / spread } ?? 0
      let after = near[min(count - 1, at + 12)].map { (here - $0) / spread } ?? 0
      return [
        1, turning[at] ?? movement, movement, restlessness, log1p(sinceMove), log1p(untilMove[at]),
        level, (here - wide) / spread, before, after, unrest(at, 5), unrest(at, 20),
        min(Double(at) / 180, 1), night, level * night, unrest(at, 20) * night,
      ]
    }
  }

  static func session(start: UInt32, end: UInt32, readings: [Reading]) -> SleepSession {
    let rows = features(start: start, end: end, readings: readings)
    let stages = decode(rows, with: .trained)
    var spans: [SleepSession.Span] = []
    for (at, stage) in stages.enumerated() {
      let from = start + UInt32(at) * epoch
      let to = at == stages.count - 1 ? end : from + epoch
      if let last = spans.last, last.stage == stage {
        spans[spans.count - 1] = .init(start: last.start, end: to, stage: stage)
      } else {
        spans.append(.init(start: from, end: to, stage: stage))
      }
    }
    return SleepSession(start: start, end: end, spans: spans)
  }

  /// A network with one small hidden layer, and how stages follow one another through a night.
  public struct Model: Sendable {
    /// A row of feature weights for each hidden unit.
    public var hidden: [[Double]]
    /// A row of hidden-unit weights, then a constant, for each stage in `SleepStage` order.
    public var output: [[Double]]
    public var prior: [Double]
    public var transitions: [[Double]]

    public init(
      hidden: [[Double]], output: [[Double]], prior: [Double], transitions: [[Double]]
    ) {
      self.hidden = hidden
      self.output = output
      self.prior = prior
      self.transitions = transitions
    }

    /// The hidden layer, with its constant, and the probability of each stage.
    public func evaluate(_ row: [Double]) -> (hidden: [Double], stages: [Double]) {
      func dot(_ a: [Double], _ b: [Double]) -> Double {
        var sum = 0.0
        for at in a.indices { sum += a[at] * b[at] }
        return sum
      }
      let units = hidden.map { tanh(dot($0, row)) } + [1]
      let scores = output.map { dot($0, units) }
      let top = scores.max() ?? 0
      let raised = scores.map { exp($0 - top) }
      let total = raised.reduce(0, +)
      return (units, raised.map { $0 / total })
    }
  }

  /// How far to undo the network's own preference for common stages. Halfway scored best on people the
  /// model had not seen.
  private static let rareness = 0.5

  /// The most likely whole night, not the most likely stage for each epoch alone (Viterbi).
  public static func decode(_ rows: [[Double]?], with model: Model) -> [SleepStage?] {
    let stages = SleepStage.allCases
    var best = model.prior.map { log($0) }
    var arrivedFrom: [[Int]] = []
    for row in rows {
      let seen = row.map { model.evaluate($0).stages }
      var next: [Double] = []
      var from: [Int] = []
      for to in stages.indices {
        let options = stages.indices.map { best[$0] + log(model.transitions[$0][to]) }
        let source = options.indices.max { options[$0] < options[$1] } ?? 0
        let evidence =
          seen.map { log(max($0[to], 1e-9)) - rareness * log(model.prior[to]) } ?? 0
        next.append(options[source] + evidence)
        from.append(source)
      }
      best = next
      arrivedFrom.append(from)
    }
    guard var at = best.indices.max(by: { best[$0] < best[$1] }) else { return [] }
    var path = [SleepStage?](repeating: nil, count: rows.count)
    for epoch in rows.indices.reversed() {
      path[epoch] = rows[epoch] == nil ? nil : stages[at]
      at = arrivedFrom[epoch][at]
    }
    return path
  }
}
