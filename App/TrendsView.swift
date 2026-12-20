import Charts
import StrapCore
import SwiftUI

struct TrendsView: View {
  let dashboard: Dashboard
  @State private var span = TrendSpan.month

  var body: some View {
    NavigationStack {
      TrendsPage(dashboard: dashboard, span: $span)
        .opensDetails(of: dashboard)
    }
  }
}

struct TrendsPage: View {
  let dashboard: Dashboard
  @Binding var span: TrendSpan

  var body: some View {
    let journal = dashboard.journal
    Group {
      if journal.nights.isEmpty, journal.days.isEmpty {
        Page {
          Lead(["No trends", "yet"], detail: "Wear the strap for a full day and night.")
        } content: {
          Part(
            title: "What shows here",
            detail:
              "Recovery, sleep, HRV, resting heart rate, breathing and skin temperature from each night, and active minutes and steps from each day, against your usual."
          )
        }
      } else {
        Page {
          Picker("Period", selection: $span) {
            ForEach(TrendSpan.allCases, id: \.self) { Text($0.name).tag($0) }
          }
          .pickerStyle(.segmented).padding(.horizontal, 4).padding(.top, 4)
        } content: {
          RecoveryNights(journal: journal, span: span, now: .now)
          group("Nights", [.sleep, .variability, .restingHeartRate, .breathing, .skinTemperature])
          group("Days", [.effort, .steps])
          Rows {
            NavigationLink(value: Detail.nights) {
              Row(name: "Every night", value: journal.nights.count.formatted(), opens: true)
            }
            .buttonStyle(.plain)
            if !dashboard.allWorkouts.isEmpty {
              NavigationLink(value: Detail.workouts) {
                Row(
                  name: "Every workout", value: dashboard.allWorkouts.count.formatted(), opens: true
                )
              }
              .buttonStyle(.plain)
            }
          }
        }
        .animation(Motion.change, value: span)
      }
    }
    .tabTitle("Trends")
  }

  private func group(_ name: String, _ kinds: [TrendKind]) -> some View {
    let series = kinds.map { Series($0, journal: dashboard.journal, span: span, now: .now) }
      .filter { !$0.points.isEmpty }
    return VStack(alignment: .leading, spacing: 6) {
      if !series.isEmpty {
        Text(name).font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
        Rows {
          ForEach(series, id: \.kind) { series in
            NavigationLink(value: Detail.trend(series.kind, span)) { TrendRow(series: series) }
              .buttonStyle(.plain)
          }
        }
      }
    }
  }
}

enum TrendSpan: Int, CaseIterable, Hashable {
  case fortnight = 14
  case month = 30
  case quarter = 90
  var name: String {
    switch self {
    case .fortnight: "2 weeks"
    case .month: "1 month"
    case .quarter: "3 months"
    }
  }
  /// "the last month", for sentences.
  var phrase: String {
    switch self {
    case .fortnight: "the last 2 weeks"
    case .month: "the last month"
    case .quarter: "the last 3 months"
    }
  }
}

enum TrendKind: CaseIterable, Hashable {
  case sleep, effort, variability, restingHeartRate, steps, breathing, skinTemperature
}

/// One figure over a span: a value a night or a day.
struct Series {
  struct Point: Identifiable {
    let date: Date
    let value: Double
    var id: Date { date }
  }
  let kind: TrendKind
  let name: String
  let unit: String
  /// Amounts start from zero and are drawn as bars; body readings are lines.
  let isAmount: Bool
  let write: (Double) -> String
  let period: ClosedRange<Date>
  let points: [Point]

  init(_ kind: TrendKind, journal: Journal, span: TrendSpan, now: Date) {
    let calendar = Calendar.current
    let from = calendar.startOfDay(for: now.addingTimeInterval(-Double(span.rawValue - 1) * 86_400))
    let to = calendar.startOfDay(for: now.addingTimeInterval(86_400))
    let nights = { (value: (Journal.Night) -> Double?) in
      journal.nights.filter { !$0.session.isNap }.compactMap { night in
        value(night).map { Point(date: calendar.startOfDay(for: night.id.date), value: $0) }
      }
    }
    let days = { (value: (Journal.Day) -> Int) in
      journal.days.map { Point(date: $0.start.date, value: Double(value($0))) }
    }
    let number = { (digits: Int) in { (value: Double) in value.written(digits) } }
    let found: (String, String, Bool, (Double) -> String, [Point]) =
      switch kind {
      case .sleep:
        (
          "Sleep", "", true, { UInt32(max(0, $0) * 3_600).asDuration },
          nights { Double($0.session.asleepSeconds) / 3_600 }
        )
      case .effort: ("Active minutes", "min", true, number(0), days { $0.total })
      case .steps:
        (
          "Steps", "", true, { $0.formatted(.number.precision(.fractionLength(0))) },
          days { $0.steps }
        )
      case .variability: ("HRV", "ms", false, number(0), nights { $0.vitals.rmssd })
      case .restingHeartRate:
        ("Resting heart rate", "bpm", false, number(0), nights { $0.vitals.restingHeartRate })
      case .breathing: ("Breathing", "/min", false, number(1), nights { $0.vitals.breathing })
      case .skinTemperature:
        ("Skin temperature", "°C", false, number(1), nights { $0.vitals.skinTemperature })
      }
    self.kind = kind
    (name, unit, isAmount, write) = (found.0, found.1, found.2, found.3)
    period = from...to
    points = found.4.filter { $0.date >= from && $0.date < to }
  }

  var average: Double { points.map(\.value).reduce(0, +) / Double(max(points.count, 1)) }
  /// The wearer's own spread over the span.
  var usual: UsualRange? { UsualRange(points.map(\.value)) }

  /// The last week against the rest of the span, in words. Nil until there are ten readings.
  var lately: String? {
    guard points.count >= 10, let usual else { return nil }
    let recent = points.suffix(7).map(\.value)
    let before = points.dropLast(7).map(\.value)
    guard !before.isEmpty else { return nil }
    let shift =
      (recent.reduce(0, +) / Double(recent.count)) - (before.reduce(0, +) / Double(before.count))
    let swing = (usual.high - usual.low) / 2
    return shift > swing / 2 ? "Higher lately" : shift < -swing / 2 ? "Lower lately" : "Steady"
  }
}

/// A trend in a line: its name and what it has been doing, its average, and a small chart on one template.
struct TrendRow: View {
  let series: Series

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 2) {
          Text(series.name)
          if let lately = series.lately {
            Text(lately).font(.subheadline).foregroundStyle(Ink.quiet)
          }
        }
        Spacer(minLength: 8)
        Figure(
          value: series.write(series.average), unit: series.unit, font: .title3.weight(.semibold))
        Image(systemName: "chevron.right").font(.subheadline.weight(.semibold))
          .foregroundStyle(Ink.quiet).accessibilityHidden(true)
      }
      TrendChart(series: series).frame(height: 40)
    }
    .padding(.vertical, 14)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
    .accessibilityHint("Shows the trend in detail")
  }
}

/// Bars for amounts and a line for body readings, over the wearer's usual band, the latest brightest. Small, it
/// has no axes; opened, it gains gridlines, dates and a readout under the finger.
struct TrendChart: View {
  let series: Series
  var touched: Binding<Date?>?

  private var chosen: Series.Point? {
    touched?.wrappedValue.flatMap { at in
      series.points.min { abs($0.date.timeIntervalSince(at)) < abs($1.date.timeIntervalSince(at)) }
    }
  }

  var body: some View {
    let isLarge = touched != nil
    let last = series.points.last
    let lit = chosen ?? last
    Chart {
      if let usual = series.usual {
        RectangleMark(yStart: .value("Usual from", usual.low), yEnd: .value("Usual to", usual.high))
          .foregroundStyle(Ink.band)
          .annotation(position: .overlay, alignment: .topLeading, spacing: 0) {
            if isLarge {
              Text("Usual").font(.caption.weight(.semibold)).foregroundStyle(Ink.quiet).padding(4)
            }
          }
      }
      if series.isAmount {
        ForEach(series.points) { point in
          BarMark(
            x: .value("Day", point.date, unit: .day), y: .value(series.name, point.value),
            width: .ratio(0.62)
          )
          .foregroundStyle(point.id == lit?.id ? Ink.full : .white.opacity(0.42))
          .cornerRadius(isLarge ? 2.5 : 1.5)
        }
      } else {
        ForEach(series.points) { point in
          LineMark(x: .value("Day", point.date, unit: .day), y: .value(series.name, point.value))
            .foregroundStyle(.white.opacity(0.85))
            .lineStyle(.init(lineWidth: isLarge ? 2 : 1.5, lineCap: .round, lineJoin: .round))
        }
        if let lit {
          PointMark(x: .value("Day", lit.date, unit: .day), y: .value(series.name, lit.value))
            .foregroundStyle(.white).symbolSize(isLarge ? 70 : 36)
        }
      }
      if isLarge, let chosen {
        RuleMark(x: .value("Day", chosen.date, unit: .day)).foregroundStyle(.white.opacity(0.5))
          .lineStyle(.init(lineWidth: 1))
      }
    }
    .chartXScale(domain: series.period)
    .chartYScale(domain: scale)
    .chartXSelection(value: touched ?? .constant(nil))
    .allowsHitTesting(isLarge)
    .chartYAxis {
      if isLarge {
        AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { mark in
          AxisGridLine().foregroundStyle(Ink.line)
          AxisValueLabel {
            if let value = mark.as(Double.self) {
              Text(series.write(value)).font(.caption).foregroundStyle(Ink.quiet)
            }
          }
        }
      }
    }
    .chartXAxis {
      if isLarge {
        AxisMarks(values: .automatic(desiredCount: 4)) { _ in
          AxisValueLabel(format: .dateTime.day().month()).font(.caption).foregroundStyle(Ink.quiet)
        }
      }
    }
    .accessibilityLabel("\(series.name) over time")
  }

  private var scale: ClosedRange<Double> {
    let values = series.points.map(\.value)
    let usual = series.usual
    let low = min(values.min() ?? 0, usual?.low ?? .infinity)
    let high = max(values.max() ?? 1, usual?.high ?? -.infinity)
    if series.isAmount { return 0...max(high * 1.05, 1) }
    let pad = max((high - low) * 0.12, 0.01)
    return (low - pad)...(high + pad)
  }
}

/// One trend opened: what it has been doing in words, the chart at full size, and its highs and lows.
struct TrendView: View {
  let kind: TrendKind
  let journal: Journal
  let span: TrendSpan
  let now: Date
  @State private var touched: Date?

  var body: some View {
    let series = Series(kind, journal: journal, span: span, now: now)
    let chosen = touched.flatMap { at in
      series.points.min { abs($0.date.timeIntervalSince(at)) < abs($1.date.timeIntervalSince(at)) }
    }
    let unit = series.unit.isEmpty ? "" : " \(series.unit)"
    Page {
      Lead(
        [series.name, (series.lately ?? "Too few readings").lowercased()],
        detail: series.points.isEmpty
          ? nil
          : "Averaged \(series.write(series.average))\(unit) over \(span.phrase)"
            + (series.usual.map { ", usually \($0.text(series.write))\(unit)." } ?? "."),
        size: 46)
    } content: {
      if !series.points.isEmpty {
        Part(
          title: chosen.map { "\(series.write($0.value))\(unit) on \($0.date.asDay)" }
            ?? "Each \(series.isAmount && kind != .sleep ? "day" : "night")",
          detail: "The band is your usual. Touch the chart to read a day."
        ) {
          TrendChart(series: series, touched: $touched).frame(height: 230)
        }
        .sensoryFeedback(.selection, trigger: chosen?.id) { $1 != nil }
        Rows {
          Row(name: "Average", value: "\(series.write(series.average))\(unit)")
          if let high = series.points.max(by: { $0.value < $1.value }) {
            Row(
              name: "Highest", detail: high.date.asDay, value: "\(series.write(high.value))\(unit)")
          }
          if let low = series.points.min(by: { $0.value < $1.value }) {
            Row(name: "Lowest", detail: low.date.asDay, value: "\(series.write(low.value))\(unit)")
          }
        }
        Footnote(
          "Usual is one typical swing either side of your average over \(span.phrase). Lately is the last 7 readings against the ones before."
        )
      }
    }
    .detailTitle(span.name)
  }
}

/// Recovery a night, as bars of three heights so the level reads without colour.
struct RecoveryNights: View {
  let journal: Journal
  let span: TrendSpan
  let now: Date
  @State private var touched: Date?

  var body: some View {
    let calendar = Calendar.current
    let from = calendar.startOfDay(for: now.addingTimeInterval(-Double(span.rawValue - 1) * 86_400))
    let to = calendar.startOfDay(for: now.addingTimeInterval(86_400))
    let nights = journal.nights.filter { !$0.session.isNap }.compactMap { night in
      Recovery(night, after: journal.nights).map {
        (date: calendar.startOfDay(for: night.id.date), level: $0.level)
      }
    }.filter { $0.date >= from && $0.date < to }
    let chosen = touched.flatMap { at in
      nights.min { abs($0.date.timeIntervalSince(at)) < abs($1.date.timeIntervalSince(at)) }
    }
    let count = { (level: RecoveryLevel) in nights.count { $0.level == level } }
    if !nights.isEmpty {
      Part(
        title: chosen.map { "\($0.level.name) on \($0.date.asDay)" }
          ?? "High on \(count(.high)) of \(nights.count) nights",
        detail: "\(count(.normal)) normal and \(count(.low)) low, over \(span.phrase)"
      ) {
        Chart(nights, id: \.date) { night in
          BarMark(
            x: .value("Night", night.date, unit: .day),
            y: .value("Recovery", night.level.rawValue + 1), width: .ratio(0.62)
          )
          .foregroundStyle(
            night.date == (chosen ?? nights.last)?.date ? Ink.full : .white.opacity(0.45)
          )
          .cornerRadius(2)
        }
        .chartXScale(domain: from...to)
        .chartYScale(domain: 0...3.15)
        .chartXSelection(value: $touched)
        .chartYAxis {
          AxisMarks(position: .trailing, values: [1, 2, 3]) { mark in
            AxisGridLine().foregroundStyle(Ink.line)
            AxisValueLabel {
              if let row = mark.as(Int.self), let level = RecoveryLevel(rawValue: row - 1) {
                Text(level.name).font(.caption).foregroundStyle(Ink.quiet)
              }
            }
          }
        }
        .chartXAxis {
          AxisMarks(values: .automatic(desiredCount: 4)) { _ in
            AxisValueLabel(format: .dateTime.day().month()).font(.caption)
              .foregroundStyle(Ink.quiet)
          }
        }
        .frame(height: 110)
        .accessibilityLabel("Recovery each night")
      }
      .sensoryFeedback(.selection, trigger: chosen?.date) { $1 != nil }
    }
  }
}
