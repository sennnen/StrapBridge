import StrapLink
import SwiftUI

struct StrapView: View {
  let bridge: Bridge

  var body: some View {
    NavigationStack {
      StrapPage(
        status: bridge.status, lastSync: bridge.lastSync, health: bridge.health,
        battery: bridge.battery,
        sync: bridge.syncNow,
        pair: bridge.search, forget: bridge.forget,
        connectHealth: { Task { await bridge.allowHealth() } })
    }
  }
}

struct StrapPage: View {
  let status: StrapLink.Status
  let lastSync: Date?
  let health: HealthWriter.Access
  var battery: (percent: Double, at: Date)?
  var sync: () -> Void = {}
  var pair: () -> Void = {}
  var forget: () -> Void = {}
  var connectHealth: () -> Void = {}
  @AppStorage("saveOxygen") private var savesOxygen = false
  @State private var confirmsForgetting = false

  var body: some View {
    Form {
      SwiftUI.Section {
        Lead(status.lead, detail: status.explanation ?? synced, size: 52)
          .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
        if status == .forgotten {
          Button(action: pair) { Text("Pair strap").frame(maxWidth: .infinity) }.mainAction()
            .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
        }
      }
      .listRowSeparator(.hidden)
      if status != .forgotten {
        SwiftUI.Section {
          if let battery {
            LabeledContent("Battery") {
              Text(
                "\(battery.percent.formatted(.number.precision(.fractionLength(0))))%, at \(battery.at.asTime)"
              )
              .foregroundStyle(Ink.quiet).monospacedDigit()
            }
          }
          Button("Sync now", action: sync).disabled(!status.canSync)
          Button("Forget strap") { confirmsForgetting = true }
        }
        .sheetRows()
      }
      SwiftUI.Section {
        switch health {
        case .unasked: Button("Connect Apple Health", action: connectHealth)
        case .refused: Text("Can't save readings")
        case .allowed:
          LabeledContent("Readings") { Text("Saving").foregroundStyle(Ink.quiet) }
          Toggle("Blood oxygen", isOn: $savesOxygen).tint(Ink.work)
        }
      } header: {
        Text("Apple Health").foregroundStyle(Ink.full)
      } footer: {
        Text(healthNote).foregroundStyle(Ink.full)
      }
      .sheetRows()
      SwiftUI.Section {
      } footer: {
        Text("StrapBridge isn't a medical device and isn't made by WHOOP.")
          .foregroundStyle(Ink.full)
      }
    }
    .listSectionSpacing(14).contentMargins(.top, 0, for: .scrollContent)
    .overLight().tabTitle("Strap")
    .alert("Forget strap?", isPresented: $confirmsForgetting) {
      Button("Cancel", role: .cancel) {}
      Button("Forget", role: .destructive, action: forget)
    } message: {
      Text("It stops syncing until you pair it again. Your recordings stay on this iPhone.")
    }
  }

  private var healthNote: String {
    switch health {
    case .unasked: "Saves your readings, and reads your age for effort and workouts."
    case .refused: "In Health, open your profile, then Apps, and allow heart rate for StrapBridge."
    case .allowed: "Blood oxygen hasn't been checked for accuracy."
    }
  }

  private var synced: String? {
    status == .forgotten
      ? nil : lastSync.map { "Synced \($0.formatted(.relative(presentation: .named)))." }
  }
}

extension StrapLink.Status {
  /// The state in a word or two a line, to stand large on the page.
  fileprivate var lead: [String] {
    switch self {
    case .bluetoothOff: ["Bluetooth", "is off"]
    case .bluetoothNotAllowed: ["Bluetooth", "not allowed"]
    case .bluetoothMissing: ["Bluetooth", "not available"]
    case .searching: ["Searching", "for strap"]
    case .syncing: ["Syncing"]
    case .outOfRange: ["Out of", "range"]
    case .pairingRefused: ["Couldn't", "pair"]
    case .failed(.notSaved): ["Couldn't save", "recordings"]
    case .failed(.noAnswer): ["Strap not", "responding"]
    case .failed(.notSupported): ["Strap not", "supported"]
    case .failed(.noConnection): ["Couldn't", "connect"]
    case .forgotten, .connecting, .pairing, .live: [title]
    }
  }

  fileprivate var explanation: String? {
    if case .syncing(let seconds) = self, seconds >= 600 {
      return "\(UInt32(seconds).asDuration) received."
    }
    return Notice(self)?.detail
  }
}
