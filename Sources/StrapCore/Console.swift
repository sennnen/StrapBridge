import Foundation

/// Reads figures out of the strap's own text messages, which arrive split across packets at any point, even
/// inside a number.
public struct ConsoleReader: Sendable {
  private var tail = ""

  public init() {}

  /// Battery charge, in percent, from each complete "SOC report" seen so far.
  public mutating func push(_ text: String) -> [Double] {
    tail += text
    var found: [Double] = []
    // A figure counts only once something other than a digit or point follows it, so a split one waits.
    while let match = tail.firstMatch(of: /SOC report:\s*(\d+(?:\.\d+)?)[^\d.]/) {
      if let percent = Double(match.1), (0...100).contains(percent) { found.append(percent) }
      tail = String(tail[match.range.upperBound...])
    }
    // Long enough to hold a label split at any point, short enough not to grow.
    tail = String(tail.suffix(40))
    return found
  }
}
