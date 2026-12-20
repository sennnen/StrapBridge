import Foundation

/// The conversation with a connected, encrypted strap, with no Bluetooth, clock or disk of its own:
/// inputs in, instructions out. That makes every path, including the failures, testable.
public struct SyncEngine {
  public enum Input: Equatable {
    case linkReady
    case packet(Packet)
    /// Everything received before this cursor is durably stored.
    case stored(HistoryCursor)
    case responseTimedOut
    /// Bytes of a history message that arrived broken.
    case damaged([UInt8])
    /// Something could not be written to disk, so nothing more may be acknowledged.
    case saveFailed
    case syncDue
    /// Live heart rate costs both batteries, so it runs only while someone is looking.
    case liveWanted(Bool)
    case stop
  }

  public enum Output: Equatable {
    case send(Command)
    case save(HistoryRecord)
    case saveOther([UInt8])
    /// Flush to disk, then answer with `.stored`.
    case persist(through: HistoryCursor)
    case startResponseTimer
    case cancelResponseTimer
    case liveHeartRate(UInt8?, unixSeconds: UInt32)
    case syncFinished(SyncOutcome)
    case note(String)
  }

  public enum SyncOutcome: Equatable, Sendable {
    case complete
    case timedOut
    /// The strap accepted the request and then sent nothing at all. A healthy strap always sends
    /// its start marker, even with nothing new to give.
    case withheld
    case noAnswerToHello
    case notSaved
  }

  private enum Phase { case idle, greeting, syncing, live }
  private var phase = Phase.idle
  private var retried = false
  private var accepted = false
  private var sawHistory = false
  /// The strap has answered the latest request. An end marker before that belongs to an earlier
  /// connection, whose records may never have been saved.
  private var answered = false
  private var highestIndex: UInt32?
  private var batchIsDamaged = false
  private var batchWasRepeated = false
  private var liveRequested = false
  private var liveWanted: Bool

  public init(liveWanted: Bool = true) { self.liveWanted = liveWanted }

  public mutating func handle(_ input: Input) -> [Output] {
    switch input {
    case .linkReady:
      self = SyncEngine(liveWanted: liveWanted)
      phase = .greeting
      return [.send(.hello), .startResponseTimer]
    case .packet(let packet): return handle(packet)
    case .stored(let cursor):
      guard phase == .syncing else { return [] }
      batchIsDamaged = false
      batchWasRepeated = false
      return [.send(.acknowledgeHistory(cursor)), .startResponseTimer]
    case .responseTimedOut: return timedOut()
    case .damaged(let bytes):
      batchIsDamaged = true
      return [.note("\(bytes.count) damaged bytes"), .saveOther(bytes)]
    case .saveFailed: return phase == .syncing ? goLive(.notSaved) : []
    case .syncDue: return phase == .live ? beginSync() : []
    case .liveWanted(let wanted):
      liveWanted = wanted
      return phase == .live ? matchLive() : []
    case .stop:
      let wasLive = liveRequested
      self = SyncEngine(liveWanted: liveWanted)
      return [.cancelResponseTimer] + (wasLive ? [.send(.liveHeartRate(false))] : [])
    }
  }

  private mutating func handle(_ packet: Packet) -> [Output] {
    switch packet {
    case .response(145, .ok) where phase == .greeting: return beginSync()
    case .response(34, .ok) where phase == .syncing:
      return requestHistory()
    case .response(22, .ok) where phase == .syncing,
      .response(22, .pending) where phase == .syncing:
      accepted = true
      answered = true
      return [.startResponseTimer]
    case .historyStart where phase == .syncing:
      sawHistory = true
      return [.startResponseTimer]
    case .record(let record):
      guard phase == .syncing else { return [.save(record)] }
      sawHistory = true
      // Records are numbered without gaps, so a jump means one was lost on the way here.
      if let highestIndex, record.index > highestIndex, record.index - highestIndex > 1 {
        batchIsDamaged = true
      }
      highestIndex = max(highestIndex ?? 0, record.index)
      return [.save(record), .startResponseTimer]
    case .historyEnd(let cursor) where phase == .syncing && answered:
      sawHistory = true
      guard batchIsDamaged else { return [.persist(through: cursor)] }
      if batchWasRepeated {
        return [.note("history is still incomplete after a repeat"), .persist(through: cursor)]
      }
      batchWasRepeated = true
      return [.note("history arrived incomplete; asking for it again")] + requestHistory()
    case .historyComplete where phase == .syncing: return goLive(.complete)
    // Live packets never touch the response timer, or they would hide a stalled sync.
    case .live(let seconds, let rate): return [.liveHeartRate(rate, unixSeconds: seconds)]
    case .other(let payload): return [.saveOther(payload)]
    case .malformed(let payload):
      return [
        .note("unreadable packet type \(payload.first ?? 0), \(payload.count) bytes"),
        .saveOther(payload),
      ]
    default: return []
    }
  }

  private mutating func beginSync() -> [Output] {
    phase = .syncing
    retried = false
    accepted = false
    sawHistory = false
    answered = false
    batchIsDamaged = false
    batchWasRepeated = false
    return [.send(.historyRange), .startResponseTimer]
  }

  private mutating func requestHistory() -> [Output] {
    answered = false
    batchIsDamaged = false
    highestIndex = nil
    return [.send(.requestHistory), .startResponseTimer]
  }

  private mutating func timedOut() -> [Output] {
    switch phase {
    case .idle, .live: return []
    case .greeting:
      if retried {
        phase = .idle
        return [.syncFinished(.noAnswerToHello)]
      }
      retried = true
      return [.send(.hello), .startResponseTimer]
    case .syncing:
      if retried { return goLive(accepted && !sawHistory ? .withheld : .timedOut) }
      retried = true
      return requestHistory()
    }
  }

  private mutating func goLive(_ outcome: SyncOutcome) -> [Output] {
    phase = .live
    return [.cancelResponseTimer, .syncFinished(outcome)] + matchLive()
  }

  private mutating func matchLive() -> [Output] {
    guard liveRequested != liveWanted else { return [] }
    liveRequested = liveWanted
    return [.send(.liveHeartRate(liveWanted))]
  }
}
