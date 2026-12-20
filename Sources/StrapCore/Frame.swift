import Foundation

/// The strap's envelope: `AA 01`, payload length + 4, two fixed bytes, a header CRC-16, the payload
/// padded to four bytes, and a CRC-32 over that padded payload. All integers are little-endian.
public enum Frame {
  static let headerLength = 8
  static let trailerLength = 4
  /// Far above the largest frame seen, and small enough that a corrupt length cannot stall a stream.
  static let maximumDeclaredLength = 8_192

  public static func encode(_ payload: [UInt8]) -> [UInt8] {
    var body = payload
    while body.count % 4 != 0 { body.append(0) }
    let declared = UInt16(body.count + trailerLength)
    var wire: [UInt8] = [0xAA, 0x01, UInt8(declared & 0xFF), UInt8(declared >> 8), 0x00, 0x01]
    wire += littleEndian(crc16(wire[...]))
    wire += body
    wire += littleEndian(crc32(body[...]))
    return wire
  }

  static func littleEndian<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
    withUnsafeBytes(of: value.littleEndian) { Array($0) }
  }

  static func crc16(_ bytes: ArraySlice<UInt8>) -> UInt16 {
    bytes.reduce(0xFFFF) { crc, byte in
      (0..<8).reduce(crc ^ UInt16(byte)) { value, _ in
        value & 1 == 1 ? (value >> 1) ^ 0xA001 : value >> 1
      }
    }
  }

  static func crc32(_ bytes: ArraySlice<UInt8>) -> UInt32 {
    ~bytes.reduce(0xFFFF_FFFF) { crc, byte in
      (0..<8).reduce(crc ^ UInt32(byte)) { value, _ in
        value & 1 == 1 ? (value >> 1) ^ 0xEDB8_8320 : value >> 1
      }
    }
  }
}

/// Rebuilds frames from notifications, which may split one frame or pack several together. Keep one
/// per characteristic, and a fresh one per connection.
public struct Deframer {
  private var buffer: [UInt8] = []
  /// Bytes skipped while looking for a valid frame. Callers take them, so none vanish silently.
  private var discarded: [UInt8] = []

  public init() {}

  public mutating func push(_ bytes: some Sequence<UInt8>) -> [[UInt8]] {
    buffer += bytes
    var payloads: [[UInt8]] = []
    while true {
      guard let start = buffer.firstIndex(of: 0xAA) else {
        discard(buffer.count)
        return payloads
      }
      discard(start)
      guard buffer.count >= Frame.headerLength else { return payloads }
      let declared = Int(buffer[2]) | Int(buffer[3]) << 8
      let headerCRC = UInt16(buffer[6]) | UInt16(buffer[7]) << 8
      guard buffer[1] == 0x01, declared > Frame.trailerLength,
        declared <= Frame.maximumDeclaredLength, Frame.crc16(buffer[0..<6]) == headerCRC
      else {
        discard(1)
        continue
      }
      let total = Frame.headerLength + declared
      guard buffer.count >= total else { return payloads }
      let payload = buffer[Frame.headerLength..<(total - Frame.trailerLength)]
      let trailer = buffer[(total - Frame.trailerLength)..<total]
      if Frame.littleEndian(Frame.crc32(payload)) == Array(trailer) {
        payloads.append(Array(payload))
        buffer.removeFirst(total)
      } else {
        discard(1)
      }
    }
  }

  public mutating func takeDiscarded() -> [UInt8] {
    defer { discarded = [] }
    return discarded
  }

  private mutating func discard(_ count: Int) {
    discarded += buffer.prefix(count)
    buffer.removeFirst(count)
  }
}
