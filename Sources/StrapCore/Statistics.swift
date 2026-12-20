import Foundation

extension Collection where Element == Double {
  var mean: Double? { isEmpty ? nil : reduce(0, +) / Double(count) }

  var median: Double? { quantile(0.5) }

  func quantile(_ fraction: Double) -> Double? {
    guard !isEmpty else { return nil }
    let sorted = self.sorted()
    let position = fraction * Double(sorted.count - 1)
    let low = sorted[Int(position)]
    let high = sorted[Swift.min(Int(position) + 1, sorted.count - 1)]
    return low + (high - low) * (position - position.rounded(.down))
  }

  /// Sample standard deviation.
  var deviation: Double? {
    guard count > 1, let mean else { return nil }
    return (reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(count - 1)).squareRoot()
  }
}

extension Array where Element == Double? {
  /// Average of what is present within `radius` either side, nearer values counting for more.
  func smoothed(radius: Int) -> [Double?] {
    let spread = Double(radius) / 2
    let weights = (0...radius).map { exp(-Double($0 * $0) / (2 * spread * spread)) }
    return indices.map { center in
      var total = 0.0
      var weight = 0.0
      for at in Swift.max(0, center - radius)...Swift.min(count - 1, center + radius) {
        guard let value = self[at] else { continue }
        total += value * weights[abs(at - center)]
        weight += weights[abs(at - center)]
      }
      return weight > 0 ? total / weight : nil
    }
  }
}
