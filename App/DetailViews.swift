import Charts
import StrapCore
import SwiftUI

extension View {
  /// Where links to a night, a workout and the rest lead, from any tab.
  func opensDetails(of dashboard: Dashboard) -> some View {
    navigationDestination(for: Detail.self) { detail in
      switch detail {
      case .recovery: RecoveryView(dashboard: dashboard)
      case .effort: EffortView(dashboard: dashboard)
      case .night(let night): NightView(night: night, journal: dashboard.journal)
      case .workout(let workout): WorkoutView(workout: workout, dashboard: dashboard)
      case .nights: NightsView(journal: dashboard.journal)
      case .workouts: WorkoutsView(dashboard: dashboard)
      case .trend(let kind, let span):
        TrendView(kind: kind, journal: dashboard.journal, span: span, now: .now)
      }
    }
  }
}

// MARK: Recovery

/// Why recovery is what it is, and how it has been lately.
struct RecoveryView: View {
  let dashboard: Dashboard

  var body: some View {
    Page {
      RecoveryLead(dashboard: dashboard)
    } content: {
      if let night = dashboard.night {
        Part(
          title: "Against your last 30 nights",
          detail:
            "HRV, the variation between heartbeats, counts for half. Resting heart rate counts for 30% and sleep for 20%."
        ) {
          Rows {
            UsualRow(
              name: "HRV", value: night.vitals.rmssd, unit: "ms",
              usual: dashboard.usual { $0.vitals.rmssd }, showsBar: true)
            UsualRow(
              name: "Resting heart rate", value: night.vitals.restingHeartRate, unit: "bpm",
              usual: dashboard.usual { $0.vitals.restingHeartRate }, showsBar: true)
            UsualRow(
              name: "Sleep", value: Double(night.session.asleepSeconds),
              write: { UInt32(max(0, $0)).asDuration },
              usual: dashboard.usual { Double($0.session.asleepSeconds) },
              words: ("Shorter than usual", "Usual", "Longer than usual"), showsBar: true)
          }
        }
      }
      RecoveryNights(journal: dashboard.journal, span: .month, now: .now)
      Footnote("Recovery is StrapBridge's own estimate, not WHOOP's.")
    }
    .detailTitle(dashboard.night?.session.end.date.asLongDay ?? "Recovery")
  }
}

// MARK: Sleep

struct NightView: View {
  let night: Journal.Night
  let journal: Journal
  @State private var touched: Date?

  var body: some View {
    let session = night.session
    let vitals = night.vitals
    let earlier = Recovery.comparable(to: night, in: journal.nights)
    let usual = { (value: (Journal.Night) -> Double?) in UsualRange(earlier.compactMap(value)) }
    let chosen = touched.flatMap { at in
      session.spans.first { $0.start.date <= at && at < $0.end.date }
    }
    Page {
      Lead(
        ["\(session.isNap ? "Napped" : "Slept") \(session.asleepSeconds.asDuration)"],
        detail: night.sleepDetail(usual: usual { Double($0.session.asleepSeconds) }) + ".",
        size: 46)
    } content: {
      Part(
        title: chosen.map { "\(($0.stage ?? .light).name), \(($0.end - $0.start).asDuration)" }
          ?? "Stages",
        detail: chosen.map { between($0.start, $0.end) }
          ?? "Estimated from heart rate and movement. In lab tests each stage was typically 15 to 45 minutes out."
      ) {
        NightChart(session: session, touched: $touched, chosen: chosen).frame(height: 190)
        StageTotals(session: session)
      }
      .sensoryFeedback(.selection, trigger: chosen?.start) { $1 != nil }
      Part(title: "Overnight readings", detail: "Against your usual over 30 nights") {
        Rows {
          UsualRow(name: "HRV", value: vitals.rmssd, unit: "ms", usual: usual { $0.vitals.rmssd })
          UsualRow(
            name: "Resting heart rate", value: vitals.restingHeartRate, unit: "bpm",
            usual: usual { $0.vitals.restingHeartRate })
          UsualRow(
            name: "Breathing", value: vitals.breathing, unit: "/min", digits: 1,
            usual: usual { $0.vitals.breathing })
          UsualRow(
            name: "Skin temperature", value: vitals.skinTemperature, unit: "°C", digits: 1,
            usual: usual { $0.vitals.skinTemperature })
          if vitals.oxygen != nil {
            UsualRow(
              name: "Blood oxygen, unchecked", value: vitals.oxygen, unit: "%",
              usual: usual { $0.vitals.oxygen })
          }
        }
      }
    }
    .detailTitle(session.end.date.asLongDay)
  }
}

/// How long each stage lasted, named in the colour it is drawn in.
struct StageTotals: View {
  let session: SleepSession
  @Environment(\.dynamicTypeSize) private var textSize

  var body: some View {
    let layout =
      textSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
      : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
    layout {
      ForEach(SleepStage.shown, id: \.self) { stage in
        VStack(alignment: .leading, spacing: 2) {
          Text(stage.name).font(.subheadline.weight(.medium)).foregroundStyle(stage.color)
          Text(session.seconds(in: stage).asDuration).font(.body.weight(.semibold))
            .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
      }
    }
  }
}

// MARK: Effort

struct EffortView: View {
  let dashboard: Dashboard
  @State private var touched: Date?

  var body: some View {
    let line = TimeLine(effort: dashboard, touched: $touched)
    Page {
      Lead(dashboard.effortLines, detail: dashboard.effortDetail + ".", size: 46)
    } content: {
      if let line, let active = dashboard.active {
        Part(
          title: line.marked.map { "\(Self.name(of: $0.value)) at \($0.unix.date.asTime)" }
            ?? line.peak.map { "Hardest at \($0.unix.date.asTime)" } ?? "Today",
          detail: "From your first reading to now. Touch the line to read a moment."
        ) {
          line.frame(height: 210)
          Rows {
            Row(
              name: "Hard", detail: "From 60% of your heart rate reserve",
              value: active.hard.asMinutes)
            Row(
              name: "Moderate", detail: "From 40% of your heart rate reserve",
              value: active.moderate.asMinutes)
          }
        }
        .sensoryFeedback(.selection, trigger: line.marked?.unix) { $1 != nil }
      }
      WeekPart(dashboard: dashboard)
      Footnote(
        "Heart rate reserve runs from your resting heart rate to your highest, which is estimated from your age. Only minutes when you're moving count."
      )
    }
    .detailTitle("Effort")
  }

  private static func name(of level: Double) -> String {
    level >= ActiveMinutes.hardLevel
      ? "Hard"
      : level >= ActiveMinutes.moderateLevel ? "Moderate" : level >= 0.05 ? "Light" : "Rest"
  }
}

extension Dashboard {
  /// The effort verdict over two lines, for a page's largest words.
  var effortLines: [String] {
    switch verdict {
    case .harder: ["Harder day", "than usual"]
    case .usual: ["Usual day", "so far"]
    case .lighter: ["Lighter day", "so far"]
    case nil: ["Effort"]
    }
  }
}

extension TimeLine {
  var peak: Point? { points.max { $0.value < $1.value } }
}

/// Active minutes over the last seven days, today brightest.
struct WeekPart: View {
  let dashboard: Dashboard

  var body: some View {
    let days = week
    let total = days.map(\.total).reduce(0, +)
    let most = Double(max(days.map(\.total).max() ?? 0, 30))
    Part(
      title: "\(total) active minutes this week",
      detail: total >= 150
        ? "Above the 150 a week the WHO advises. A hard minute counts as two."
        : "The WHO advises at least 150 a week. A hard minute counts as two."
    ) {
      Chart(Array(days.enumerated()), id: \.offset) { index, day in
        BarMark(
          x: .value("Day", day.date, unit: .day), y: .value("Active minutes", day.total),
          width: .ratio(0.62)
        )
        .foregroundStyle(index == days.count - 1 ? Ink.work : .white.opacity(0.45))
        .cornerRadius(3)
        .annotation(position: .top, spacing: 4) {
          Text("\(day.total)").font(.caption).monospacedDigit()
            .foregroundStyle(index == days.count - 1 ? Ink.full : Ink.quiet)
        }
      }
      .chartXScale(domain: days[0].date...days[6].date.addingTimeInterval(86_400))
      .chartYScale(domain: 0...most * 1.2)
      .chartYAxis(.hidden)
      .chartXAxis {
        AxisMarks(values: .stride(by: .day)) { _ in
          AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true).font(.caption)
            .foregroundStyle(Ink.quiet)
        }
      }
      .frame(height: 130)
    }
  }

  private var week: [(date: Date, total: Int)] {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: .now)
    return (0..<7).reversed().compactMap { back in
      guard let date = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
      let past = dashboard.journal.days.last { $0.start.date == date }?.total ?? 0
      return (date, back == 0 ? dashboard.active?.total ?? 0 : past)
    }
  }
}

// MARK: Workouts

extension Workout {
  var length: String {
    Duration.seconds(Int(end - start)).formatted(
      .units(allowed: [.hours, .minutes], width: .wide, fractionalPart: .hide(rounded: .down)))
  }
}

struct WorkoutView: View {
  let workout: Workout
  let dashboard: Dashboard
  @State private var touched: Date?

  var body: some View {
    let line = line
    Page {
      Lead(
        [workout.length],
        detail: "\(workout.times), average \(workout.averageHeartRate.written(0)) bpm.", size: 46)
    } content: {
      if let line {
        Part(
          title: line.marked.map { "\($0.value.written(0)) bpm at \($0.unix.date.asTime)" }
            ?? "Peaked at \(workout.highestHeartRate.written(0)) bpm",
          detail: "Heart rate. Touch the line to read a moment."
        ) {
          line.frame(height: 190)
        }
        .sensoryFeedback(.selection, trigger: line.marked?.unix) { $1 != nil }
      }
      Rows {
        Row(name: "Average heart rate", value: "\(workout.averageHeartRate.written(0)) bpm")
        Row(name: "Highest heart rate", value: "\(workout.highestHeartRate.written(0)) bpm")
        if let recovery = workout.recovery {
          Row(
            name: "Heart rate drop", detail: "In the minute after",
            value: "\(recovery.written(0)) bpm")
        }
        if let burned = workout.activeKilocalories {
          Row(name: "Active energy", detail: "Estimated", value: "\(burned.written(0)) kcal")
        }
        if workout.steps > 0 { Row(name: "Steps", value: workout.steps.formatted()) }
      }
    }
    .detailTitle(workout.start.date.asLongDay)
  }

  /// Only today's heart rate is at hand minute by minute, so earlier workouts have figures alone.
  private var line: TimeLine? {
    let points = dashboard.heart.map {
      TimeLine.Point(unix: UInt32($0.minute.timeIntervalSince1970) + 30, value: $0.average)
    }.filter { $0.unix >= workout.start && $0.unix <= workout.end }
    guard points.count > 2, let low = points.map(\.value).min(),
      let high = points.map(\.value).max()
    else { return nil }
    return TimeLine(
      points: points, first: workout.start, last: workout.end, range: (low - 4)...(high + 4),
      gap: 180, name: "Heart rate", touched: $touched)
  }
}

/// Records grouped by month, newest first.
private func byMonth<T>(_ items: [T], date: (T) -> Date) -> [(month: String, items: [T])] {
  let grouped = Dictionary(grouping: items.reversed()) {
    Calendar.current.dateInterval(of: .month, for: date($0))?.start ?? date($0)
  }
  return grouped.keys.sorted(by: >).map {
    ($0.formatted(.dateTime.month(.wide).year()), grouped[$0] ?? [])
  }
}

struct WorkoutsView: View {
  let dashboard: Dashboard

  var body: some View {
    List {
      ForEach(byMonth(dashboard.allWorkouts) { $0.start.date }, id: \.month) { month in
        SwiftUI.Section(month.month) {
          ForEach(month.items) { workout in
            NavigationLink(value: Detail.workout(workout)) {
              Row(
                name: workout.start.date.asDay, detail: workout.times,
                value: (workout.end - workout.start).asDuration, isInList: true)
            }
            .sheetRows()
          }
        }
      }
    }
    .overLight().detailTitle("Workouts")
  }
}

extension Workout: @retroactive Identifiable {
  public var id: UInt32 { start }
}

extension Dashboard {
  /// Oldest first, today's included.
  var allWorkouts: [Workout] {
    let past = journal.days.flatMap(\.workouts)
    return past + workouts.filter { today in !past.contains { $0.start == today.start } }
  }
}

struct NightsView: View {
  let journal: Journal

  var body: some View {
    List {
      ForEach(byMonth(journal.nights) { $0.session.end.date }, id: \.month) { month in
        SwiftUI.Section(month.month) {
          ForEach(month.items) { night in
            NavigationLink(value: Detail.night(night)) {
              Row(
                name: night.session.end.date.asDay,
                detail: night.session.isNap
                  ? "Nap"
                  : Recovery(night, after: journal.nights).map { "\($0.level.name) recovery" },
                value: night.session.asleepSeconds.asDuration, isInList: true)
            }
            .sheetRows()
          }
        }
      }
    }
    .overLight().detailTitle("Nights")
  }
}
