import Foundation
import Observation
import StrapCore
import StrapLink
import os

/// One live heart rate reading.
struct Pulse {
  static let kept = 62.0
  let rate: Double
  let date: Date
  /// Beats counted up to this reading, so a drawing can beat in time without starting over at each one.
  let beats: Double

  init(rate: UInt8, at date: Date, after last: Pulse?) {
    self.rate = Double(rate)
    self.date = date
    beats = last?.beats(at: date) ?? 0
  }

  func beats(at now: Date) -> Double { beats + now.timeIntervalSince(date) * rate / 60 }
}

@MainActor @Observable
final class Bridge {
  private(set) var status = StrapLink.Status.searching
  /// The last minute of live heart rate, oldest first. Empty unless the strap is connected.
  private(set) var pulse: [Pulse] = []
  private(set) var lastSync: Date?
  private(set) var withheld = false
  private(set) var health = HealthWriter.Access.unasked
  /// Seconds the strap's clock is off by, when that is enough to misdate readings.
  private(set) var clockError: Double? =
    UserDefaults.standard.object(forKey: "clockError") as? Double
  private(set) var dashboard = Dashboard()
  private(set) var problem: Problem?
  /// False only until the first look at what's stored.
  private(set) var hasLoaded = false
  /// The strap's charge as it last reported it, every half hour or so.
  private(set) var battery = Bridge.batteryLog.last.map {
    (percent: $0[1], at: Date(timeIntervalSince1970: $0[0]))
  }
  private var console = ConsoleReader()
  private var link: StrapLink?
  private var analyst: Analyst?
  private let writer = HealthWriter()
  private let log = Logger(subsystem: "com.sennnen.strapbridge", category: "bridge")

  enum Problem { case storage, healthAccess, healthExport }

  init() {
    do {
      let folder = URL.applicationSupportDirectory
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      let path = folder.appending(path: "strap.db").path
      let link = StrapLink(store: try Store(path: path))
      let analyst = try Analyst(path: path, health: writer)
      self.link = link
      self.analyst = analyst
      link.onStatus = { [weak self] in
        self?.status = $0
        if $0 != .live { self?.pulse = [] }
      }
      link.onHeartRate = { [weak self] in self?.felt($0) }
      link.onSyncFinished = { [weak self] outcome, _ in
        self?.withheld = outcome == .withheld
        if outcome == .complete { self?.lastSync = Date() }
        Task { await self?.refresh() }
      }
      link.onStored = { Analyst.recordsArrived(oldest: $0) }
      link.onClockOffset = { [weak self] in self?.checkClock($0) }
      link.onNote = { [weak self, log] note in
        log.info("\(note, privacy: .private)")
        if note.hasPrefix("strap: ") { self?.read(String(note.dropFirst(7))) }
      }
      link.start()
      Task { await refresh() }
    } catch {
      report(.storage, error)
    }
  }

  func allowHealth() async {
    do { try await writer.requestAccess() } catch {
      report(.healthAccess, error)
      return
    }
    await refresh()
  }

  func syncNow() { link?.syncNow() }
  func setLive(_ wanted: Bool) { link?.setLive(wanted) }
  func forget() { link?.forget() }
  func search() { link?.search() }

  private func felt(_ rate: UInt8?) {
    guard let rate else {
      pulse = []
      return
    }
    let now = Date()
    pulse.removeAll { now.timeIntervalSince($0.date) > Pulse.kept }
    pulse.append(Pulse(rate: rate, at: now, after: pulse.last))
  }

  /// Kept so battery drain can be compared across nights and settings.
  private static var batteryLog: [[Double]] {
    UserDefaults.standard.array(forKey: "batteryLog") as? [[Double]] ?? []
  }

  private func read(_ text: String) {
    for percent in console.push(text) {
      let now = Date()
      battery = (percent, now)
      UserDefaults.standard.set(
        Array((Self.batteryLog + [[now.timeIntervalSince1970, percent]]).suffix(500)),
        forKey: "batteryLog")
    }
  }

  private func report(_ problem: Problem, _ error: Error) {
    hasLoaded = true
    log.error("\(String(describing: problem)): \(error, privacy: .private)")
    self.problem = problem
  }

  func refresh() async {
    defer { hasLoaded = true }
    guard let analyst else { return }
    health = writer.access
    do {
      dashboard = try await analyst.update(trustingClock: clockError == nil)
      problem = nil
    } catch  where HealthWriter.isLocked(error) {
      problem = nil
    } catch {
      report(.healthExport, error)
    }
  }

  /// Nothing goes to Health while the strap's clock is wrong, because it would land at the wrong time.
  private func checkClock(_ offset: Double) {
    let error = abs(offset) > 300 ? offset : nil
    guard (error == nil) != (clockError == nil) else { return }
    clockError = error
    UserDefaults.standard.set(error, forKey: "clockError")
  }
}
