import Foundation

/// One second on the wrist. Offsets were checked against this strap's own recordings; fields whose
/// meaning is only claimed elsewhere are left in the raw record.
public struct Reading: Equatable, Sendable {
  public var unix: UInt32
  public var heartRate: UInt8?
  /// Milliseconds between successive beats. None while the strap cannot see them clearly.
  public var beats: [UInt16]
  /// Which way is down, in g, in the strap's own axes.
  public var gravity: SIMD3<Float>?
  /// Runs upward and restarts from zero when the strap does.
  public var stepCounter: UInt16?
  /// Degrees Celsius at the skin.
  public var skinTemperature: Double?
  /// The strap's own percentage. Rare, overnight only, and not yet confirmed against an oximeter.
  public var oxygen: UInt8?

  public init(
    unix: UInt32, heartRate: UInt8? = nil, beats: [UInt16] = [], gravity: SIMD3<Float>? = nil,
    stepCounter: UInt16? = nil, skinTemperature: Double? = nil, oxygen: UInt8? = nil
  ) {
    self.unix = unix
    self.heartRate = heartRate
    self.beats = beats
    self.gravity = gravity
    self.stepCounter = stepCounter
    self.skinTemperature = skinTemperature
    self.oxygen = oxygen
  }

  public init?(_ record: HistoryRecord) {
    let bytes = record.payload
    guard record.version == 18, bytes.count >= 75 else { return nil }
    func u16(_ at: Int) -> UInt16 { UInt16(bytes[at]) | UInt16(bytes[at + 1]) << 8 }
    func float(_ at: Int) -> Float {
      Float(bitPattern: UInt32(u16(at)) | UInt32(u16(at + 2)) << 16)
    }
    let down = SIMD3(float(37), float(41), float(45))
    let length = (down * down).sum().squareRoot()
    let celsius = Double(Int16(bitPattern: u16(65))) / 100
    let declared = Int(bytes[15])
    self.init(
      unix: record.unixSeconds,
      heartRate: (25...240).contains(bytes[14]) ? bytes[14] : nil,
      beats: declared <= 4 ? (0..<declared).map { u16(16 + 2 * $0) } : [],
      gravity: length.isFinite && (0.5...1.5).contains(length) ? down / length : nil,
      stepCounter: u16(49),
      skinTemperature: (15...45).contains(celsius) ? celsius : nil,
      oxygen: (70...100).contains(bytes[74]) ? bytes[74] : nil)
  }
}
