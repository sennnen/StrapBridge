@preconcurrency import CoreBluetooth
import Foundation
import StrapCore

/// Finds, pairs with and syncs one strap. Everything runs on the main queue.
@MainActor
public final class StrapLink: NSObject {
  public enum Status: Equatable, Sendable {
    case bluetoothOff
    case bluetoothNotAllowed
    case bluetoothMissing
    /// The wearer asked to forget the strap, so nothing is searched for until they ask again.
    case forgotten
    case searching
    case connecting(String)
    case pairing
    /// The strap turned the encrypted link down: it is bonded elsewhere or not in pairing mode.
    case pairingRefused
    case syncing(newRecords: Int)
    case live
    case outOfRange
    case failed(Failure)
  }
  /// What went wrong, as far as the wearer is concerned. The particulars go to `onNote`.
  public enum Failure: Equatable, Sendable { case notSaved, noAnswer, notSupported, noConnection }

  public private(set) var status = Status.searching {
    didSet { if status != oldValue { onStatus(status) } }
  }
  public var onStatus: (Status) -> Void = { _ in }
  public var onHeartRate: (UInt8?) -> Void = { _ in }
  public var onSyncFinished: (SyncEngine.SyncOutcome, Int) -> Void = { _, _ in }
  public var onNote: (String) -> Void = { _ in }
  /// Called once new records are on disk, with the time of the oldest.
  public var onStored: (UInt32) -> Void = { _ in }
  /// Seconds the strap's clock is ahead of this device's.
  public var onClockOffset: (Double) -> Void = { _ in }

  static let service = CBUUID(string: "FD4B0001-CCE1-4033-93CE-002D5875F58A")
  static let command = channel(2)
  /// Replies, console, data, events.
  static let notifying = [channel(3), channel(7), channel(5), channel(4)]
  static func channel(_ number: Int) -> CBUUID {
    CBUUID(string: "FD4B000\(number)-CCE1-4033-93CE-002D5875F58A")
  }

  private static let rememberedKey = "strap.identifier"
  private static let forgottenKey = "strap.forgotten"
  private static let responseLimit: TimeInterval = 8
  private static let syncInterval: TimeInterval = 5 * 60
  private static let pairingRetry: TimeInterval = 3
  private static let pairingAttempts = 20

  private let store: Store
  private let defaults: UserDefaults
  private var central: CBCentralManager!
  private var strap: CBPeripheral?
  private var channels: [CBUUID: CBCharacteristic] = [:]
  private var deframers: [CBUUID: Deframer] = [:]
  private var engine = SyncEngine(liveWanted: false)
  private var sequence: UInt8 = 0
  private var encrypted = false
  private var refusals = 0
  private var toSubscribe: [CBUUID] = []
  private var newRecords = 0
  private var oldestNew: UInt32?
  /// Connections in a row that came to nothing; each makes the next attempt wait longer.
  private var failures = 0
  private var liveWanted = false
  private var nextSync = Date.distantPast
  private var responseTimer: Timer?
  private var syncTimer: Timer?

  public init(store: Store, defaults: UserDefaults = .standard) {
    self.store = store
    self.defaults = defaults
    super.init()
  }

  public func start() {
    guard central == nil else { return }
    var options: [String: Any] = [:]
    #if os(iOS)
      options[CBCentralManagerOptionRestoreIdentifierKey] = "strapbridge.central"
    #endif
    central = CBCentralManager(delegate: self, queue: nil, options: options)
  }

  public func syncNow() { run(.syncDue) }

  public func setLive(_ wanted: Bool) {
    liveWanted = wanted
    run(.liveWanted(wanted))
  }

  /// Stop live heart rate, save what is held and drop the link.
  public func stop() {
    run(.stop)
    reset()
    failures = 0
    if let strap { central.cancelPeripheralConnection(strap) }
    strap = nil
  }

  public func forget() {
    stop()
    defaults.removeObject(forKey: Self.rememberedKey)
    defaults.set(true, forKey: Self.forgottenKey)
    central?.stopScan()
    status = .forgotten
  }

  /// Look for a strap again after `forget`.
  public func search() {
    defaults.removeObject(forKey: Self.forgottenKey)
    if central?.state == .poweredOn { find() }
  }

  private func find() {
    // Whatever was found before is gone: a new one is only accepted when there is none.
    strap = nil
    guard !defaults.bool(forKey: Self.forgottenKey) else {
      status = .forgotten
      return
    }
    if let remembered = defaults.string(forKey: Self.rememberedKey).flatMap(UUID.init(uuidString:)),
      let known = central.retrievePeripherals(withIdentifiers: [remembered]).first
    {
      connect(known)
      return
    }
    status = .searching
    // The strap does not advertise its service, so a filtered scan would never see it.
    central.scanForPeripherals(withServices: nil)
  }

  private func connect(_ peripheral: CBPeripheral) {
    strap = peripheral
    peripheral.delegate = self
    if status != .outOfRange { status = .connecting(peripheral.name ?? "strap") }
    // No timeout: the system completes this whenever the strap is next in range.
    central.connect(peripheral)
  }

  /// Keeps whatever arrived, then forgets everything about the connection.
  private func reset() {
    do { try flush() } catch { onNote("could not save: \(error)") }
    responseTimer?.invalidate()
    syncTimer?.invalidate()
    engine = SyncEngine(liveWanted: liveWanted)
    channels = [:]
    deframers = [:]
    encrypted = false
    toSubscribe = []
  }

  private func flush() throws {
    try store.commit()
    if let oldestNew { onStored(oldestNew) }
    oldestNew = nil
  }

  /// The link is up but unusable, so drop it and let `lost` try again.
  private func startOver(_ reason: String, showing status: Status) {
    onNote(reason)
    failures += 1
    self.status = status
    if let strap { central.cancelPeripheralConnection(strap) }
  }

  private func write(_ command: Command) {
    guard let strap, strap.state == .connected, let channel = channels[Self.command] else {
      onNote("not connected; dropped \(command)")
      return
    }
    sequence &+= 1
    strap.writeValue(
      Data(Frame.encode(command.payload(sequence: sequence))), for: channel, type: .withResponse)
  }

  private func subscribeNext() {
    // A restored connection may already be subscribed, and asking again would get no answer.
    toSubscribe.removeAll { channels[$0]?.isNotifying == true }
    guard let next = toSubscribe.first else {
      defaults.set(strap?.identifier.uuidString, forKey: Self.rememberedKey)
      run(.linkReady)
      return
    }
    guard let channel = channels[next] else {
      startOver("a channel is missing", showing: .failed(.notSupported))
      return
    }
    strap?.setNotifyValue(true, for: channel)
  }

  private func run(_ input: SyncEngine.Input) {
    for output in engine.handle(input) {
      do { try perform(output) } catch {
        // The engine stops acknowledging, so the strap keeps this data for the next sync.
        for output in engine.handle(.saveFailed) {
          do { try perform(output) } catch { onNote("still cannot save: \(error)") }
        }
        onNote("could not save: \(error)")
        status = .failed(.notSaved)
        return
      }
    }
  }

  private func perform(_ output: SyncEngine.Output) throws {
    switch output {
    case .send(let command):
      if command == .historyRange {
        newRecords = 0
        status = .syncing(newRecords: 0)
      }
      write(command)
    case .save(let record):
      if try store.save(record) {
        newRecords += 1
        oldestNew = min(oldestNew ?? .max, record.unixSeconds)
      }
    case .saveOther(let payload): try store.saveOther(payload, received: Date())
    case .persist(let cursor):
      try flush()
      status = .syncing(newRecords: newRecords)
      run(.stored(cursor))
    case .startResponseTimer:
      responseTimer?.invalidate()
      responseTimer = .scheduledTimer(withTimeInterval: Self.responseLimit, repeats: false) {
        [weak self] _ in MainActor.assumeIsolated { self?.run(.responseTimedOut) }
      }
    case .cancelResponseTimer: responseTimer?.invalidate()
    case .liveHeartRate(let rate, let seconds):
      if let rate { try store.saveLive(unixSeconds: seconds, heartRate: rate) }
      onHeartRate(rate)
      onClockOffset(Double(seconds) - Date().timeIntervalSince1970)
    case .note(let text): onNote(text)
    case .syncFinished(let outcome):
      // Arrange the next sync before anything here can fail.
      nextSync = Date(timeIntervalSinceNow: Self.syncInterval)
      syncTimer?.invalidate()
      syncTimer = .scheduledTimer(withTimeInterval: Self.syncInterval, repeats: false) {
        [weak self] _ in MainActor.assumeIsolated { self?.run(.syncDue) }
      }
      try flush()
      if outcome == .noAnswerToHello {
        startOver("no answer to hello", showing: .failed(.noAnswer))
      } else {
        failures = 0
        status = .live
      }
      onSyncFinished(outcome, newRecords)
    }
  }

  private static func isRefusal(_ error: Error) -> Bool {
    let error = error as NSError
    return error.domain == CBATTErrorDomain
      && [
        CBATTError.insufficientAuthentication.rawValue, CBATTError.insufficientEncryption.rawValue,
        CBATTError.insufficientAuthorization.rawValue,
      ].contains(error.code)
  }
}

extension StrapLink: @preconcurrency CBCentralManagerDelegate {
  public func centralManagerDidUpdateState(_ central: CBCentralManager) {
    switch central.state {
    case .poweredOn:
      if let strap, strap.state == .connected {
        strap.discoverServices([Self.service])
      } else {
        find()
      }
    case .poweredOff:
      reset()
      status = .bluetoothOff
    case .unauthorized: status = .bluetoothNotAllowed
    case .unsupported: status = .bluetoothMissing
    default: break
    }
  }

  #if os(iOS)
    public func centralManager(_ central: CBCentralManager, willRestoreState state: [String: Any]) {
      let restored = state[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral]
      strap = restored?.first
      strap?.delegate = self
      if let strap { status = .connecting(strap.name ?? "strap") }
    }
  #endif

  public func centralManager(
    _ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any], rssi RSSI: NSNumber
  ) {
    let name =
      advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name ?? ""
    // "WHOOP MG…" is the only family these decoders have been checked against.
    guard strap == nil, name.hasPrefix("WHOOP MG") else { return }
    central.stopScan()
    connect(peripheral)
  }

  public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    reset()
    refusals = 0
    status = .pairing
    peripheral.discoverServices([Self.service])
  }

  public func centralManager(
    _ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?
  ) {
    onNote("connection failed: \(error?.localizedDescription ?? "no reason given")")
    failures += 1
    lost(peripheral)
  }

  public func centralManager(
    _ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?
  ) {
    onNote("disconnected: \(error?.localizedDescription ?? "cleanly")")
    lost(peripheral)
  }

  private func lost(_ peripheral: CBPeripheral) {
    guard strap === peripheral else { return }
    reset()
    // The system may suspend the app any moment, so ask for the strap back at once.
    guard failures > 0 else {
      status = .outOfRange
      connect(peripheral)
      return
    }
    let wait = min(300, 2 * pow(2, Double(min(failures, 8))))
    Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(wait))
      guard let self, self.strap === peripheral, peripheral.state == .disconnected,
        self.central.state == .poweredOn
      else { return }
      self.connect(peripheral)
    }
  }
}

extension StrapLink: @preconcurrency CBPeripheralDelegate {
  public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard let service = peripheral.services?.first(where: { $0.uuid == Self.service }) else {
      startOver(
        "no strap service: \(error?.localizedDescription ?? "not offered")",
        showing: .failed(error == nil ? .notSupported : .noConnection))
      return
    }
    peripheral.discoverCharacteristics(nil, for: service)
  }

  public func peripheral(
    _ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?
  ) {
    for channel in service.characteristics ?? [] { channels[channel.uuid] = channel }
    // A confirmed write is what makes the system encrypt the link. Subscribing first was refused.
    write(.hello)
  }

  public func peripheral(
    _ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?
  ) {
    if let error {
      guard !encrypted else {
        onNote("write failed: \(error.localizedDescription)")
        return
      }
      guard Self.isRefusal(error) else {
        startOver("could not pair: \(error.localizedDescription)", showing: .failed(.noConnection))
        return
      }
      refusals += 1
      status = .pairingRefused
      guard refusals < Self.pairingAttempts else {
        startOver("pairing refused \(refusals) times", showing: .pairingRefused)
        return
      }
      Task { @MainActor [weak self] in
        try? await Task.sleep(for: .seconds(Self.pairingRetry))
        guard let self, !self.encrypted, peripheral.state == .connected else { return }
        self.write(.hello)
      }
      return
    }
    guard !encrypted else { return }
    encrypted = true
    toSubscribe = Self.notifying
    subscribeNext()
  }

  public func peripheral(
    _ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    if let error {
      startOver("channel refused: \(error.localizedDescription)", showing: .failed(.noConnection))
      return
    }
    guard characteristic.uuid == toSubscribe.first else { return }
    toSubscribe.removeFirst()
    subscribeNext()
  }

  public func peripheral(
    _ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?
  ) {
    guard let value = characteristic.value else { return }
    let channel = characteristic.uuid
    // Channel 7 carries a different envelope; its meaning is unknown, so it is kept, not parsed.
    if channel == Self.channel(7) {
      onNote("console channel: \(value.count) bytes")
      return
    }
    var deframer = deframers[channel] ?? Deframer()
    let payloads = deframer.push(value)
    let damaged = deframer.takeDiscarded()
    deframers[channel] = deframer
    if !damaged.isEmpty {
      if channel == Self.channel(5) {
        run(.damaged(damaged))
      } else {
        onNote("\(damaged.count) damaged bytes outside history")
      }
    }
    for payload in payloads {
      let packet = Packet(payload)
      if case .console(let text) = packet { onNote("strap: \(text.replacing("\n", with: " "))") }
      run(.packet(packet))
    }
    // Timers stop while the app is suspended, so a sync that fell due while it slept starts with the next packet.
    if Date() >= nextSync { run(.syncDue) }
  }
}
