import StrapLink
import SwiftUI

/// Something to do or know about, shown above everything else on Today.
struct Notice: Identifiable {
  enum Action: String {
    case openSettings = "Open Settings"
    case pair = "Pair strap"
    case connectHealth = "Connect Apple Health"
  }
  let title: String
  var detail: String?
  var isWorking = false
  var action: Action?
  var id: String { title }
}

extension Notice {
  init?(_ status: StrapLink.Status) {
    switch status {
    case .live, .connecting, .pairing: return nil
    // Catching up takes a moment every few minutes; only a real backlog is worth a mention.
    case .syncing(let seconds) where seconds < 600: return nil
    case .syncing:
      self.init(title: status.title, isWorking: true)
    case .searching, .pairingRefused:
      self.init(
        title: status.title,
        detail:
          "Close the WHOOP app, then tap the strap until its lights flash blue. It pairs with one device at a time.",
        isWorking: true)
    case .outOfRange:
      self.init(title: status.title, detail: "The strap keeps recording and syncs when it's back.")
    case .forgotten: self.init(title: status.title, action: .pair)
    case .bluetoothOff: self.init(title: status.title, detail: "Turn on Bluetooth to sync.")
    case .bluetoothNotAllowed:
      self.init(
        title: status.title, detail: "Allow Bluetooth for StrapBridge to sync.",
        action: .openSettings)
    case .bluetoothMissing: self.init(title: status.title)
    case .failed(.notSaved):
      self.init(title: status.title, detail: "The strap keeps them until the next sync.")
    case .failed(.notSupported):
      self.init(title: status.title, detail: "StrapBridge works with WHOOP MG.")
    case .failed(.noAnswer), .failed(.noConnection):
      self.init(title: status.title, detail: "Trying again.", isWorking: true)
    }
  }

  static let withheld = Notice(
    title: "No recordings received",
    detail:
      "The strap's WHOOP certificate may have expired. Opening the WHOOP app with an active membership may renew it."
  )

  static func clock(_ error: Double) -> Notice {
    let amount = Duration.seconds(abs(error)).formatted(.units(width: .wide, maximumUnitCount: 1))
    return Notice(
      title: "Strap clock is \(amount) \(error > 0 ? "fast" : "slow")",
      detail:
        "Nothing is saved to Apple Health until it's correct. Connecting the WHOOP app may fix it.")
  }

  static let healthRefused = Notice(
    title: "Can't save to Apple Health",
    detail: "In Health, open your profile, then Apps, and allow heart rate for StrapBridge.")
  static let healthUnasked = Notice(
    title: "Apple Health not connected",
    detail: "Your date of birth is needed for effort and workouts.", action: .connectHealth)

  init(_ problem: Bridge.Problem) {
    switch problem {
    case .storage:
      self.init(
        title: "Couldn't open your recordings", detail: "Close StrapBridge and open it again.")
    case .healthAccess: self.init(title: "Couldn't connect Apple Health", detail: "Try again.")
    case .healthExport:
      self.init(
        title: "Couldn't save to Apple Health",
        detail: "StrapBridge tries again after the next sync.")
    }
  }
}

extension StrapLink.Status {
  var title: String {
    switch self {
    case .bluetoothOff: "Bluetooth is off"
    case .bluetoothNotAllowed: "Bluetooth not allowed"
    case .bluetoothMissing: "Bluetooth not available"
    case .forgotten: "No strap"
    case .searching: "Searching for strap"
    case .connecting: "Connecting"
    case .pairing: "Pairing"
    case .pairingRefused: "Couldn't pair"
    case .syncing(let seconds) where seconds < 600: "Syncing"
    case .syncing(let seconds): "Syncing, \(UInt32(seconds).asDuration) received"
    case .live: "Connected"
    case .outOfRange: "Out of range"
    case .failed(.notSaved): "Couldn't save recordings"
    case .failed(.noAnswer): "Strap not responding"
    case .failed(.notSupported): "Strap not supported"
    case .failed(.noConnection): "Couldn't connect"
    }
  }
  var canSync: Bool { self == .live || self == .failed(.notSaved) }
}

struct NoticeList: View {
  let notices: [Notice]
  let perform: (Notice.Action) -> Void

  var body: some View {
    ForEach(notices) { notice in
      Panel(spacing: 5) {
        HStack(spacing: 8) {
          Text(notice.title).font(.headline)
          Spacer(minLength: 0)
          if notice.isWorking { ProgressView().controlSize(.small).tint(.white) }
        }
        if let detail = notice.detail {
          Text(detail).font(.subheadline).foregroundStyle(Ink.quiet)
            .fixedSize(horizontal: false, vertical: true)
        }
        if let action = notice.action {
          Button {
            perform(action)
          } label: {
            Text(action.rawValue).frame(maxWidth: .infinity)
          }
          .mainAction().padding(.top, 9)
        }
      }
    }
  }
}

extension Bridge {
  var notices: [Notice] {
    // Being out of range is ordinary, and the strap page says so.
    var all = status == .outOfRange ? [] : [Notice(status)].compactMap { $0 }
    if withheld { all.append(.withheld) }
    if let clockError { all.append(.clock(clockError)) }
    switch health {
    case .unasked: all.append(.healthUnasked)
    case .refused: all.append(.healthRefused)
    case .allowed: break
    }
    if let problem { all.append(Notice(problem)) }
    return all
  }
}
