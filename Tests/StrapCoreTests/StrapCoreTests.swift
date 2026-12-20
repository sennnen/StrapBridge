import Foundation
import Testing

@testable import StrapCore

private func bytes(_ hex: String) -> [UInt8] {
  stride(from: 0, to: hex.count, by: 2).map {
    let start = hex.index(hex.startIndex, offsetBy: $0)
    return UInt8(hex[start..<hex.index(start, offsetBy: 2)], radix: 16)!
  }
}

/// The data channel of one recorded session with an MG at 50.44.1.0, one notification per line.
private func capture() throws -> [[UInt8]] {
  let url = try #require(
    Bundle.module.url(
      forResource: "mg-50.44.1.0-data", withExtension: "hex", subdirectory: "Captures"))
  return try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map {
    bytes(String($0))
  }
}

private func packets() throws -> [Packet] {
  var deframer = Deframer()
  return try capture().flatMap { deframer.push($0) }.map(Packet.init)
}

@Suite struct FrameTests {
  /// These exact bytes were sent to the strap and answered.
  @Test func encodesTheCommandsTheStrapAccepted() {
    #expect(
      Frame.encode(Command.hello.payload(sequence: 1))
        == bytes("aa0108000001e67123019101363e5c8d"))
    #expect(
      Frame.encode(Command.liveHeartRate(true).payload(sequence: 3))
        == bytes("aa0108000001e67123030301c002afcd"))
    #expect(
      Frame.encode(Command.requestHistory.payload(sequence: 5))
        == bytes("aa0108000001e67123051600f0a89089"))
  }

  @Test func anySplitOfTheCaptureGivesTheSameFrames() throws {
    let stream = try capture().flatMap { $0 }
    var whole = Deframer()
    let expected = whole.push(stream)
    #expect(expected.count == 85)
    #expect(whole.takeDiscarded() == [])
    for size in [1, 7, 20, 244] {
      var pieces = Deframer()
      let split = stride(from: 0, to: stream.count, by: size).flatMap {
        pieces.push(stream[$0..<min($0 + size, stream.count)])
      }
      #expect(split == expected, "split into \(size)-byte notifications")
    }
  }

  @Test func aDamagedFrameIsCountedAndTheNextOneSurvives() {
    let good = Frame.encode([50, 1, 2, 3])
    var damaged = good
    damaged[9] ^= 0xFF
    var deframer = Deframer()
    #expect(deframer.push(damaged + good) == [[50, 1, 2, 3]])
    #expect(deframer.takeDiscarded() == damaged)
  }
}

@Suite struct PacketTests {
  @Test func readsLiveHeartRateFromTheCapture() throws {
    let live = try packets().compactMap { packet -> UInt8? in
      if case .live(_, let rate) = packet { rate } else { nil }
    }
    #expect(live.count == 28)
    #expect(live.first == 78)
    #expect(live.min() == 61)
  }

  @Test func readsHistoryRecordsAndTheirCursor() throws {
    var records: [HistoryRecord] = []
    var cursors: [HistoryCursor] = []
    for packet in try packets() {
      if case .record(let record) = packet { records.append(record) }
      if case .historyEnd(let cursor) = packet { cursors.append(cursor) }
    }
    #expect(records.map(\.unixSeconds) == [1_797_776_156, 1_797_776_157, 1_797_776_158])
    #expect(records.map { Reading($0)?.heartRate } == [94, 93, 94])
    let first = try #require(records.first.flatMap(Reading.init))
    let gravity = try #require(first.gravity)
    #expect(abs((gravity * gravity).sum() - 1) < 0.001)
    #expect((20...36).contains(first.skinTemperature ?? 0))
    #expect(records.map(\.version) == [18, 18, 18])
    #expect(cursors == Array(repeating: HistoryCursor(page: 100_088, wrap: 10), count: 5))
  }

  /// A real optical waveform record. Read with the per-second layout it would claim 182 beats.
  @Test func waveformRecordsNeverYieldHeartRateOrBeats() throws {
    let payload = bytes(
      "2f1a802eeebb00c6e7276b146e0100b62f0400b2010200eb0473ff30ff39fc9cf641f8b8f838f809f83f0423"
        + "062405d0054dfeac033c0bcf0b4106f2087b08be00d203384b943d9005000000")
    guard case .record(let record) = Packet(payload) else {
      Issue.record("not a record")
      return
    }
    #expect(record.version == 26)
    #expect(record.unixSeconds == 1_797_777_350)
    #expect(Reading(record) == nil)
  }

  @Test func truncatedPacketsAreReportedNotRead() {
    for type in [36, 40, 47, 49] as [UInt8] {
      #expect(Packet([type, 1]) == .malformed([type, 1]))
    }
  }
}

@Suite struct SyncEngineTests {
  private func syncing() -> SyncEngine {
    var engine = SyncEngine()
    _ = engine.handle(.linkReady)
    _ = engine.handle(.packet(.response(opcode: 145, result: .ok)))
    _ = engine.handle(.packet(.response(opcode: 34, result: .ok)))
    return engine
  }

  private func receiving() -> SyncEngine {
    var engine = syncing()
    _ = engine.handle(.packet(.response(opcode: 22, result: .ok)))
    return engine
  }

  private func record(_ index: UInt32) -> SyncEngine.Input {
    .packet(.record(HistoryRecord(version: 18, index: index, unixSeconds: index, payload: [])))
  }

  private let end = SyncEngine.Input.packet(.historyEnd(HistoryCursor(page: 5, wrap: 1)))
  private let persist = SyncEngine.Output.persist(through: HistoryCursor(page: 5, wrap: 1))
  private let askAgain: [SyncEngine.Output] = [
    .note("history arrived incomplete; asking for it again"), .send(.requestHistory),
    .startResponseTimer,
  ]

  @Test func aFailedSaveEndsTheSyncSoNothingLaterIsAcknowledged() {
    var engine = receiving()
    _ = engine.handle(record(1))
    #expect(
      engine.handle(.saveFailed)
        == [.cancelResponseTimer, .syncFinished(.notSaved), .send(.liveHeartRate(true))])
    #expect(engine.handle(record(2)).count == 1)
    #expect(engine.handle(end) == [])
    #expect(engine.handle(.stored(HistoryCursor(page: 5, wrap: 1))) == [])
    #expect(engine.handle(.syncDue) == [.send(.historyRange), .startResponseTimer])
  }

  /// A record can go missing as broken bytes or without trace. Either way it is asked for once more.
  @Test(arguments: [true, false]) func anIncompleteBatchIsRepeatedOnce(arrivesBroken: Bool) {
    var engine = receiving()
    func lossy() {
      _ = engine.handle(record(1))
      if arrivesBroken {
        #expect(engine.handle(.damaged([9, 9])) == [.note("2 damaged bytes"), .saveOther([9, 9])])
      }
      _ = engine.handle(record(3))
    }
    lossy()
    #expect(engine.handle(end) == askAgain)
    // The strap may repeat its old marker before it answers; that must not count.
    #expect(engine.handle(end) == [])
    _ = engine.handle(.packet(.response(opcode: 22, result: .ok)))
    var mended = engine
    for index in 1...3 as ClosedRange<UInt32> { _ = mended.handle(record(index)) }
    #expect(mended.handle(end) == [persist])
    lossy()
    #expect(
      engine.handle(end) == [.note("history is still incomplete after a repeat"), persist])
  }

  @Test func recordsOfTwoKindsMayShareANumber() {
    var engine = receiving()
    for index in [7, 8, 9, 7, 8, 9, 10] as [UInt32] { _ = engine.handle(record(index)) }
    #expect(engine.handle(end) == [persist])
  }

  @Test func anEndMarkerFromBeforeOurRequestIsNotAcknowledged() {
    var engine = syncing()
    #expect(engine.handle(end) == [])
  }

  @Test func acknowledgesHistoryOnlyOnceItIsStored() {
    var engine = receiving()
    let cursor = HistoryCursor(page: 100_088, wrap: 10)
    #expect(engine.handle(.packet(.historyEnd(cursor))) == [.persist(through: cursor)])
    #expect(
      engine.handle(.stored(cursor)) == [.send(.acknowledgeHistory(cursor)), .startResponseTimer])
  }

  @Test func asksForLiveHeartRateOnceAndReleasesItOnStop() {
    var engine = syncing()
    #expect(
      engine.handle(.packet(.historyComplete))
        == [.cancelResponseTimer, .syncFinished(.complete), .send(.liveHeartRate(true))])
    #expect(engine.handle(.syncDue) == [.send(.historyRange), .startResponseTimer])
    #expect(
      engine.handle(.packet(.historyComplete)) == [.cancelResponseTimer, .syncFinished(.complete)])
    #expect(engine.handle(.stop) == [.cancelResponseTimer, .send(.liveHeartRate(false))])
  }

  @Test func liveHeartRateFollowsWhetherAnyoneIsLooking() {
    var engine = syncing()
    #expect(engine.handle(.liveWanted(false)) == [])
    #expect(
      engine.handle(.packet(.historyComplete)) == [.cancelResponseTimer, .syncFinished(.complete)])
    #expect(engine.handle(.liveWanted(true)) == [.send(.liveHeartRate(true))])
    #expect(engine.handle(.liveWanted(true)) == [])
    #expect(engine.handle(.liveWanted(false)) == [.send(.liveHeartRate(false))])
    #expect(engine.handle(.stop) == [.cancelResponseTimer])
  }

  @Test func livePacketsNeverExtendAStalledSync() {
    var engine = syncing()
    #expect(
      engine.handle(.packet(.live(unixSeconds: 7, heartRate: 60)))
        == [.liveHeartRate(60, unixSeconds: 7)])
  }

  @Test func namesAStrapThatAcceptsTheRequestAndSendsNothing() {
    for (answers, outcome) in [
      ([Packet.response(opcode: 22, result: .ok)], SyncEngine.SyncOutcome.withheld),
      ([.response(opcode: 22, result: .ok), .historyStart], .timedOut),
      ([], .timedOut),
    ] {
      var engine = syncing()
      for answer in answers { _ = engine.handle(.packet(answer)) }
      #expect(engine.handle(.responseTimedOut) == [.send(.requestHistory), .startResponseTimer])
      #expect(engine.handle(.responseTimedOut).contains(.syncFinished(outcome)))
    }
  }

  @Test func givesUpOnASilentStrapAfterOneRetry() {
    var engine = SyncEngine()
    _ = engine.handle(.linkReady)
    #expect(engine.handle(.responseTimedOut) == [.send(.hello), .startResponseTimer])
    #expect(engine.handle(.responseTimedOut) == [.syncFinished(.noAnswerToHello)])
  }
}

@Suite struct StoreTests {
  private func path() -> String {
    FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).db").path
  }

  private func records() throws -> [HistoryRecord] {
    try packets().compactMap { if case .record(let record) = $0 { record } else { nil } }
  }

  @Test func committedRecordsSurviveReopeningAndRepeatsAreRecognised() throws {
    let path = path()
    let captured = try records()
    var store: Store? = try Store(path: path)
    #expect(try captured.map { try store!.save($0) } == [true, true, true])
    try store!.commit()
    store = nil
    let reopened = try Store(path: path)
    #expect(try reopened.records(in: 0..<UInt32.max) == captured)
    #expect(try captured.map { try reopened.save($0) } == [false, false, false])
  }

  @Test func aLostClockDoesNotStretchTheRecording() throws {
    let store = try Store(path: path())
    for record in try records() { try store.save(record) }
    for unix in [12, 4_000_000_000] as [UInt32] {
      try store.save(HistoryRecord(version: 18, index: unix, unixSeconds: unix, payload: []))
    }
    let now = Date(timeIntervalSince1970: 1_797_776_200)
    #expect(try store.recordSpan(now: now) == 1_797_776_156...1_797_776_158)
    #expect(try store.recordCount() == 5)
  }

  @Test func savingWorksAgainAfterAFailure() throws {
    let path = path()
    let captured = try records()
    let store = try Store(path: path, patience: 0)
    let rival = try Store(path: path)
    try rival.execute("BEGIN IMMEDIATE")
    #expect(throws: StoreError.self) { try store.save(captured[0]) }
    try rival.execute("COMMIT")
    #expect(try store.save(captured[0]))
    // SQLite ends the transaction itself when a disk fills up.
    try store.execute("ROLLBACK")
    try store.commit()
    #expect(try store.save(captured[0]))
    try store.commit()
    #expect(try rival.recordCount() == 1)
  }

  /// The strap may be told to move on only after `commit`; before it, a crash loses the records.
  @Test func uncommittedRecordsAreNotDurable() throws {
    let path = path()
    let writer = try Store(path: path)
    for record in try records() { try writer.save(record) }
    #expect(try Store(path: path).records(in: 0..<UInt32.max) == [])
    try writer.commit()
    #expect(try Store(path: path).records(in: 0..<UInt32.max).count == 3)
  }
}
