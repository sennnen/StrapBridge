import Foundation

/// Where the strap's flash reader stands. The strap's own console prints the same pair as
/// `wrap:page`, which is how the two halves were identified.
public struct HistoryCursor: Equatable, Sendable {
  public let page: UInt32
  public let wrap: UInt32
  public init(page: UInt32, wrap: UInt32) {
    self.page = page
    self.wrap = wrap
  }
}

public enum Command: Equatable, Sendable {
  case hello
  case historyRange
  case requestHistory
  /// Moves the strap's read pointer. Send only after everything before the cursor is on disk.
  case acknowledgeHistory(HistoryCursor)
  case liveHeartRate(Bool)

  public func payload(sequence: UInt8) -> [UInt8] {
    let (opcode, body): (UInt8, [UInt8]) =
      switch self {
      case .hello: (145, [1])
      case .historyRange: (34, [0])
      case .requestHistory: (22, [0])
      case .acknowledgeHistory(let cursor):
        (23, [1] + Frame.littleEndian(cursor.page) + Frame.littleEndian(cursor.wrap))
      case .liveHeartRate(let on): (3, [on ? 1 : 0])
      }
    return [0x23, sequence, opcode] + body
  }
}

/// One stored record, kept exactly as sent. `Reading` interprets the kind this app understands.
public struct HistoryRecord: Equatable, Sendable {
  public let version: UInt8
  public let index: UInt32
  public let unixSeconds: UInt32
  public let payload: [UInt8]
}

public enum Packet: Equatable, Sendable {
  public enum Result: Equatable, Sendable { case ok, pending, other(UInt8) }
  case response(opcode: UInt8, result: Result)
  case live(unixSeconds: UInt32, heartRate: UInt8?)
  case record(HistoryRecord)
  case historyStart
  case historyEnd(HistoryCursor)
  case historyComplete
  case console(String)
  /// Anything without a decoder yet, kept whole so it can be stored and understood later.
  case other([UInt8])
  /// Arrived intact but too short or strange to read.
  case malformed([UInt8])

  public init(_ payload: [UInt8]) {
    let type = payload.first ?? 0
    let bad = Packet.malformed(payload)
    func u32(_ at: Int) -> UInt32 {
      (0..<4).reduce(0) { $0 | UInt32(payload[at + $1]) << (8 * UInt32($1)) }
    }
    func rate(_ at: Int) -> UInt8? { payload[at] == 0 ? nil : payload[at] }
    switch type {
    case 36:
      guard payload.count >= 5 else {
        self = bad
        return
      }
      let result: Result =
        switch payload[4] {
        case 1: .ok
        case 2: .pending
        default: .other(payload[4])
        }
      self = .response(opcode: payload[2], result: result)
    case 40:
      guard payload.count >= 10 else {
        self = bad
        return
      }
      self = .live(unixSeconds: u32(2), heartRate: rate(8))
    case 47:
      guard payload.count >= 15 else {
        self = bad
        return
      }
      self = .record(
        HistoryRecord(
          version: payload[1], index: u32(3), unixSeconds: u32(7), payload: payload))
    case 49:
      guard payload.count >= 3 else {
        self = bad
        return
      }
      switch payload[2] {
      case 1: self = .historyStart
      case 2 where payload.count >= 21:
        self = .historyEnd(HistoryCursor(page: u32(13), wrap: u32(17)))
      case 3: self = .historyComplete
      default: self = bad
      }
    case 50:
      let text = payload.dropFirst(13).prefix { $0 != 0 }
      self = .console(String(decoding: text, as: UTF8.self))
    default:
      self = .other(payload)
    }
  }
}
