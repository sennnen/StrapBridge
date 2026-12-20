import SwiftUI

@main
struct StrapBridgeApp: App {
  @State private var bridge = Bridge()
  @Environment(\.scenePhase) private var phase

  var body: some Scene {
    WindowGroup {
      Tabs {
        TodayView(bridge: bridge)
      } trends: {
        TrendsView(dashboard: bridge.dashboard)
      } strap: {
        StrapView(bridge: bridge)
      }
      // Live heart rate stays on in the background: its packets, one a second, are what wake a suspended app
      // to sync. Between syncs the strap is otherwise silent.
      .onAppear { bridge.setLive(true) }
      .onChange(of: phase, initial: true) {
        if phase == .active { Task { await bridge.refresh() } }
      }
    }
  }
}
