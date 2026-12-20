import StrapCore
import StrapLink
import SwiftUI

/// Everywhere a tab leads.
enum Detail: Hashable {
  case recovery, effort, nights, workouts
  case night(Journal.Night)
  case workout(Workout)
  case trend(TrendKind, TrendSpan)
}

struct TodayView: View {
  let bridge: Bridge
  @Environment(\.openURL) private var openURL

  var body: some View {
    NavigationStack {
      TodayPage(
        dashboard: bridge.dashboard, pulse: bridge.pulse, hasLoaded: bridge.hasLoaded,
        knowsHealth: bridge.health != .unasked
      ) {
        NoticeList(notices: bridge.notices) { action in
          switch action {
          case .openSettings:
            if let settings = URL(string: UIApplication.openSettingsURLString) { openURL(settings) }
          case .pair: bridge.search()
          case .connectHealth: Task { await bridge.allowHealth() }
          }
        }
      }
      .animation(Motion.change, value: bridge.notices.map(\.id))
      .opensDetails(of: bridge.dashboard)
      .refreshable {
        bridge.syncNow()
        await bridge.refresh()
      }
    }
  }
}

struct TodayPage<Notices: View>: View {
  let dashboard: Dashboard
  let pulse: [Pulse]
  var hasLoaded = true
  /// Whether the wearer has answered about Apple Health, where their age comes from.
  var knowsHealth = true
  @ViewBuilder let notices: Notices

  var body: some View {
    Group {
      if hasLoaded {
        Page {
          VStack(alignment: .leading, spacing: 10) { notices }.padding(.bottom, 6)
          if dashboard.recovery == nil {
            RecoveryLead(dashboard: dashboard)
          } else {
            NavigationLink(value: Detail.recovery) {
              RecoveryLead(dashboard: dashboard, arrives: true).contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityHint("Shows why")
          }
        } content: {
          sheet
        }
      } else {
        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).overLight()
      }
    }
    .tabTitle("Today", detail: Date.now.asLongDay)
  }

  @ViewBuilder private var sheet: some View {
    let hasHeart = !dashboard.heart.isEmpty || !pulse.isEmpty || dashboard.night != nil
    if hasHeart { HeartRow(dashboard: dashboard, pulse: pulse) }
    if let night = dashboard.night {
      NavigationLink(value: Detail.night(night)) { SleepPart(night: night, dashboard: dashboard) }
        .buttonStyle(.plain).accessibilityHint("Shows the night in detail")
    }
    if let line = TimeLine(effort: dashboard) {
      NavigationLink(value: Detail.effort) { EffortPart(dashboard: dashboard, line: line) }
        .buttonStyle(.plain).accessibilityHint("Shows the day in detail")
    }
    if !dashboard.workouts.isEmpty || dashboard.stepsToday > 0 {
      Rows {
        ForEach(dashboard.workouts, id: \.start) { workout in
          NavigationLink(value: Detail.workout(workout)) {
            Row(
              name: "Workout", detail: workout.times,
              value: (workout.end - workout.start).asDuration, opens: true)
          }
          .buttonStyle(.plain)
        }
        Row(name: "Steps", detail: dashboard.usualSteps, value: dashboard.stepsToday.formatted())
      }
    }
    if knowsHealth, !dashboard.hasProfile {
      Part(
        title: "Add your date of birth",
        detail: "Effort and workouts need your age. Set it in the Health app, under your profile.")
    }
    if !hasHeart, dashboard.workouts.isEmpty, dashboard.stepsToday == 0 {
      Part(
        title: "Nothing recorded yet",
        detail:
          "Heart rate shows here once the strap is on your wrist. Sleep and recovery appear after your first night."
      )
    }
  }
}

extension Workout {
  var times: String { between(start, end) }
}

extension Dashboard {
  /// Full nights recorded so far. A night is compared with the five before it, so it takes six.
  var nightsSoFar: Int {
    guard let night else { return 0 }
    return Recovery.comparable(to: night, in: journal.nights).count + (night.session.isNap ? 0 : 1)
  }
}

/// How recovered the wearer is, in words, and why.
struct RecoveryLead: View {
  let dashboard: Dashboard
  var arrives = false

  var body: some View {
    let needed = Recovery.nightsNeeded + 1
    if let recovery = dashboard.recovery {
      Lead([recovery.level.name, "recovery"], detail: recovery.reason, arrives: arrives)
    } else if dashboard.night == nil {
      Lead(
        ["No sleep", "yet"],
        detail: "Wear the strap overnight. Recovery starts after \(needed) nights.")
    } else if dashboard.nightsSoFar < needed {
      let left = needed - dashboard.nightsSoFar
      Lead(
        [left == 1 ? "1 night" : "\(left) nights", "to go"],
        detail: "Recovery starts after \(needed) nights.")
    } else {
      Lead(["No recovery", "today"], detail: "Not enough heart data from last night.")
    }
  }
}

enum RecoveryLevel: Int, CaseIterable {
  case low, normal, high
  init(score: Int) { self = score >= 67 ? .high : score >= 34 ? .normal : .low }
  var name: String {
    switch self {
    case .low: "Low"
    case .normal: "Normal"
    case .high: "High"
    }
  }
}

extension Recovery {
  var level: RecoveryLevel { RecoveryLevel(score: score) }

  /// Only what pushed recovery the way it went. More sleep doesn't explain a low one.
  private func explains(_ swings: Double) -> Bool {
    switch level {
    case .high: swings > 0
    case .normal: true
    case .low: swings < 0
    }
  }

  /// Names whatever was out of the ordinary, strongest first.
  var reason: String {
    let notable = parts.filter { abs($0.value) >= 0.75 && explains($0.value) }.sorted {
      abs($0.value) > abs($1.value)
    }
    .map { part, swings in
      switch part {
      case .variability: "\(swings > 0 ? "higher" : "lower") HRV"
      // Its sign is flipped, because a slower heart counts as better.
      case .restingHeartRate: "\(swings > 0 ? "lower" : "higher") resting heart rate"
      case .sleep: "\(swings > 0 ? "more" : "less") sleep"
      }
    }
    guard let first = notable.first else {
      return switch level {
      case .high: "Slightly better than usual overall."
      case .normal: "Last night was close to your usual."
      case .low: "Slightly worse than usual overall."
      }
    }
    let list = notable.formatted(.list(type: .and))
    return first.prefix(1).uppercased() + list.dropFirst() + " than usual."
  }
}

extension Dashboard {
  /// Last night's nights to compare with.
  var earlier: [Journal.Night] {
    night.map { Recovery.comparable(to: $0, in: journal.nights) } ?? []
  }

  func usual(_ value: (Journal.Night) -> Double?) -> UsualRange? {
    UsualRange(earlier.compactMap(value))
  }

  /// Steps on the wearer's recent days, written out.
  var usualSteps: String? {
    UsualRange(journal.days.suffix(30).filter { $0.steps > 0 }.map { Double($0.steps) }).map {
      "Usually \($0.text { max(0, $0).rounded(-2).formatted() })"
    }
  }

  /// Today beside the wearer's usual day, or the minutes alone until there is a usual.
  var effortTitle: String {
    switch verdict {
    case .harder: "Harder day than usual"
    case .usual: "Usual day so far"
    case .lighter: "Lighter day so far"
    case nil: "Effort"
    }
  }

  /// The minutes behind the verdict, and what's usual.
  var effortDetail: String {
    let minutes = active.map { $0.total } ?? 0
    let done = minutes == 1 ? "1 active minute" : "\(minutes) active minutes"
    guard let usual = DayVerdict.usual(after: journal.days) else {
      return "\(done). Usual shows after 5 full days."
    }
    return "\(done), usually \(Int(usual.lowerBound))–\(Int(usual.upperBound))"
  }
}

extension Double {
  fileprivate func rounded(_ place: Int) -> Double {
    let step = pow(10, Double(-place))
    return (self / step).rounded() * step
  }
}

/// Heart rate now, then last night's HRV and resting heart rate, each with what it means.
struct HeartRow: View {
  let dashboard: Dashboard
  let pulse: [Pulse]

  var body: some View {
    let night = dashboard.night
    ReadingRow {
      heart
      column(
        "HRV", night?.vitals.rmssd, "ms", dashboard.usual { $0.vitals.rmssd },
        words: ("Below usual", "Usual", "Above usual"))
      column(
        "Resting HR", night?.vitals.restingHeartRate, "bpm",
        dashboard.usual { $0.vitals.restingHeartRate },
        words: ("Below usual", "Usual", "Above usual"))
    }
  }

  private var heart: some View {
    let rates = dashboard.heart.map(\.average)
    let rate = pulse.last?.rate ?? rates.last
    return VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 6) {
        Text("Heart rate").lineLimit(1)
        if !pulse.isEmpty { Beat(pulse: pulse) }
      }
      .font(.subheadline).foregroundStyle(Ink.quiet)
      Figure(value: rate?.written(0) ?? "–", unit: rate == nil ? "" : "bpm")
        .animation(Motion.change, value: rate)
      if let low = rates.min(), let high = rates.max() {
        Text(caption(low, high)).font(.subheadline).foregroundStyle(Ink.quiet).monospacedDigit()
          .lineLimit(1).minimumScaleFactor(0.8)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }

  private func column(
    _ name: String, _ value: Double?, _ unit: String, _ usual: UsualRange?,
    words: (String, String, String)
  ) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(name).font(.subheadline).foregroundStyle(Ink.quiet).lineLimit(1)
      Figure(value: value?.written(0) ?? "–", unit: value == nil ? "" : unit)
      if let value, let usual {
        Text(usual.words(value, below: words.0, within: words.1, above: words.2))
          .font(.subheadline).lineLimit(1).minimumScaleFactor(0.8)
      } else if value != nil {
        Text("No usual yet").font(.subheadline).foregroundStyle(Ink.quiet).lineLimit(1)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }

  /// The day's range, or when the figure is old, the time it was taken.
  private func caption(_ low: Double, _ high: Double) -> String {
    if pulse.isEmpty, let last = dashboard.heart.last, last.minute.timeIntervalSinceNow < -900 {
      return "At \(last.minute.asTime)"
    }
    return "\(low.written(0))–\(high.written(0)) today"
  }
}

/// Last night: how long, how that compares, and the stages, named on their rows.
struct SleepPart: View {
  let night: Journal.Night
  let dashboard: Dashboard
  @Environment(\.dynamicTypeSize) private var textSize

  var body: some View {
    let session = night.session
    let isTall = textSize.isAccessibilitySize
    let layout =
      isTall
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
      : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
    Part(
      title: "\(session.isNap ? "Napped" : "Slept") \(session.asleepSeconds.asDuration)",
      detail: night.sleepDetail(usual: dashboard.usual { Double($0.session.asleepSeconds) }),
      opens: true
    ) {
      layout {
        StageTimes(session: session)
        NightChart(session: session).frame(height: isTall ? 96 : 104)
      }
      .fixedSize(horizontal: false, vertical: true)
    }
  }
}

extension Journal.Night {
  /// The hours asleep and how the length compares.
  func sleepDetail(usual: UsualRange?) -> String {
    let hours = between(session.start, session.end)
    guard let usual else { return hours }
    let words = usual.words(
      Double(session.asleepSeconds), below: "shorter than usual", within: "about your usual",
      above: "longer than usual")
    return "\(hours), \(words)"
  }
}

/// How long each stage lasted, beside the row it is drawn on.
struct StageTimes: View {
  let session: SleepSession

  var body: some View {
    Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 7) {
      ForEach(SleepStage.shown, id: \.self) { stage in
        GridRow {
          Text(stage.name).foregroundStyle(stage.color)
          Text(session.seconds(in: stage).asDuration).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
      }
    }
    .font(.subheadline.weight(.medium)).fixedSize()
  }
}

struct EffortPart: View {
  let dashboard: Dashboard
  let line: TimeLine

  var body: some View {
    Part(title: dashboard.effortTitle, detail: dashboard.effortDetail, opens: true) {
      line.frame(height: 118)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Effort. \(dashboard.effortTitle). \(dashboard.effortDetail)")
    .accessibilityAddTraits(.isButton)
  }
}
