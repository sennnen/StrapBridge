import Charts
import StrapCore
import SwiftUI

/// The last minute of heart rate, with a dot that beats in time.
struct PulseLine: View {
  let pulse: [Pulse]
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { time in
      Canvas { context, size in
        guard let last = pulse.last else { return }
        let now = reduceMotion ? last.date : max(time.date, last.date)
        let rates = pulse.map(\.rate)
        // At least twelve beats tall, so a steady heart draws a steady line.
        let middle = ((rates.min() ?? 0) + (rates.max() ?? 0)) / 2
        let half = max(6, ((rates.max() ?? 0) - (rates.min() ?? 0)) / 2)
        let end = size.width - 7
        let point = { (one: Pulse) in
          CGPoint(
            x: end - now.timeIntervalSince(one.date) / 60 * end,
            y: size.height / 2 - (one.rate - middle) / half * (size.height / 2 - 4))
        }
        let tip = CGPoint(x: end, y: point(last).y)
        var line = Path()
        line.addLines(pulse.map(point) + [tip])
        context.clip(to: Path(CGRect(x: 0, y: -8, width: size.width + 8, height: size.height + 16)))
        context.stroke(
          line,
          with: .linearGradient(
            Gradient(colors: [.white.opacity(0), .white.opacity(0.85)]), startPoint: .zero,
            endPoint: CGPoint(x: end * 0.6, y: 0)),
          style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        let beats = last.beats(at: now)
        let since = beats - beats.rounded(.down)
        let beat = reduceMotion ? 0 : exp(-since * 5)
        let disc = { (radius: Double) in
          Path(
            ellipseIn: CGRect(
              x: tip.x - radius, y: tip.y - radius, width: 2 * radius, height: 2 * radius))
        }
        context.fill(disc(4 + 5 * since), with: .color(.white.opacity(0.35 * beat)))
        context.fill(disc(3 + 1.6 * beat), with: .color(.white))
      }
    }
    .accessibilityHidden(true)
  }
}

/// The night as blocks on four rows, deepest at the bottom.
struct NightChart: View {
  let session: SleepSession
  /// Where a finger is on the chart. Nil where the chart can't be touched.
  var touched: Binding<Date?>?
  var chosen: SleepSession.Span?

  var body: some View {
    let half = touched == nil ? 0.24 : 0.2
    Chart {
      ForEach(Array(zip(session.spans, session.spans.dropFirst())), id: \.1.start) { before, next in
        RuleMark(
          x: .value("Time", next.start.date), yStart: .value("From", height(before)),
          yEnd: .value("To", height(next))
        )
        .foregroundStyle(.white.opacity(0.28)).lineStyle(.init(lineWidth: 1))
      }
      ForEach(session.spans, id: \.start) { span in
        RectangleMark(
          xStart: .value("From", span.start.date), xEnd: .value("To", span.end.date),
          yStart: .value("Stage", height(span) - half), yEnd: .value("Stage", height(span) + half)
        )
        .foregroundStyle((span.stage ?? .light).color)
        .opacity(chosen == nil || chosen == span ? 1 : 0.35).cornerRadius(2)
        .accessibilityLabel((span.stage ?? .light).name)
        .accessibilityValue("\(span.start.date.asTime) to \(span.end.date.asTime)")
      }
    }
    .chartXScale(domain: session.start.date...session.end.date)
    .chartYScale(domain: -0.32...3.32)
    .chartYAxis {
      if touched != nil {
        AxisMarks(position: .leading, values: [0, 1, 2, 3]) { mark in
          AxisValueLabel {
            if let row = mark.as(Int.self) {
              let stage = SleepStage.shown[3 - row]
              Text(stage.name).font(.caption.weight(.medium)).foregroundStyle(stage.color)
            }
          }
        }
      }
    }
    .timeAxis(from: session.start, to: session.end, isShown: touched != nil)
    .chartXSelection(value: touched ?? .constant(nil))
    .allowsHitTesting(touched != nil)
  }

  private func height(_ span: SleepSession.Span) -> Double {
    3 - Double((span.stage ?? .light).row)
  }
}

extension View {
  /// Times along the bottom: the first and last, and round hours between wherever they fit.
  @ViewBuilder fileprivate func timeAxis(from first: UInt32, to last: UInt32, isShown: Bool = true)
    -> some View
  {
    if isShown {
      chartXAxis {
        AxisMarks(values: [first.date]) { _ in
          AxisValueLabel(anchor: .topLeading, horizontalSpacing: 0) { Text(first.date.asTime) }
            .font(.caption2).foregroundStyle(Ink.quiet)
        }
        AxisMarks(values: [last.date]) { _ in
          AxisValueLabel(anchor: .topTrailing, horizontalSpacing: 0) { Text(last.date.asTime) }
            .font(.caption2.weight(.semibold)).foregroundStyle(Ink.full)
        }
        AxisMarks(values: roundTimes(from: first, to: last)) { mark in
          AxisValueLabel(anchor: .top, collisionResolution: .greedy) {
            if let time = mark.as(Date.self) { Text(time.asTime) }
          }
          .font(.caption2).foregroundStyle(Ink.quiet)
        }
      }
    } else {
      chartXAxis(.hidden)
    }
  }
}

private func roundTimes(from first: UInt32, to last: UInt32) -> [Date] {
  let length = Double(max(last - first, 1))
  let midnight = Int(Calendar.current.startOfDay(for: first.date).timeIntervalSince1970)
  let steps = [300, 900, 1_800, 3_600, 7_200, 14_400, 21_600]
  let step = steps.first { length / Double($0) <= 4.5 } ?? 21_600
  return stride(from: midnight, to: Int(last), by: step).filter {
    let place = (Double($0) - Double(first)) / length
    return place > 0.18 && place < 0.74
  }.map { Date(timeIntervalSince1970: Double($0)) }
}

/// A line through readings over time. It breaks wherever the strap was off.
struct TimeLine: View {
  struct Point {
    let unix: UInt32
    let value: Double
  }
  /// A stretch to pick out behind the line, named in words above it.
  struct Stretch: Identifiable {
    let start: UInt32
    let end: UInt32
    let color: Color
    let strength: Double
    let name: String
    var id: UInt32 { start }
  }
  let points: [Point]
  let first: UInt32
  let last: UInt32
  let range: ClosedRange<Double>
  var stretches: [Stretch] = []
  /// The longest wait between readings that still counts as one line.
  let gap: UInt32
  let name: String
  /// Where a finger is on the chart. Nil where the chart can't be touched.
  var touched: Binding<Date?>?

  var marked: Point? {
    touched?.wrappedValue.flatMap { at in
      let unix = at.timeIntervalSince1970
      return points.min { abs(Double($0.unix) - unix) < abs(Double($1.unix) - unix) }
    }
  }

  var body: some View {
    let top = range.upperBound
    let bottom = range.lowerBound
    Chart {
      ForEach(stretches.filter { $0.end > first && $0.start < last }) { stretch in
        let from = max(stretch.start, first).date
        let to = min(stretch.end, last).date
        RectangleMark(
          xStart: .value("From", from), xEnd: .value("To", to), yStart: .value("Bottom", bottom),
          yEnd: .value("Top", top)
        )
        .foregroundStyle(
          LinearGradient(
            colors: [
              stretch.color.opacity(stretch.strength), stretch.color.opacity(stretch.strength / 4),
            ], startPoint: .top, endPoint: .bottom)
        )
        .annotation(position: .top, alignment: .leading, spacing: 4) {
          Text(stretch.name).font(.caption.weight(.semibold)).foregroundStyle(stretch.color)
            .fixedSize()
        }
        .accessibilityLabel(stretch.name)
        RuleMark(xStart: .value("From", from), xEnd: .value("To", to), y: .value("Top", top))
          .foregroundStyle(stretch.color).lineStyle(.init(lineWidth: 2)).accessibilityHidden(true)
      }
      ForEach(Array(runs.enumerated()), id: \.offset) { index, run in
        ForEach(run, id: \.unix) { point in
          LineMark(
            x: .value("Time", point.unix.date), y: .value(name, point.value),
            series: .value("Stretch", index)
          )
          .foregroundStyle(.white)
          .lineStyle(.init(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
        }
      }
      if let marked {
        RuleMark(x: .value("Time", marked.unix.date)).foregroundStyle(.white.opacity(0.6))
          .lineStyle(.init(lineWidth: 1))
      }
      if let dot = marked ?? points.last {
        PointMark(x: .value("Time", dot.unix.date), y: .value(name, dot.value))
          .foregroundStyle(.white).symbolSize(52)
      }
    }
    .chartXScale(domain: first.date...last.date)
    .chartYScale(domain: range)
    .chartYAxis {
      AxisMarks(values: [bottom, (bottom + top) / 2, top]) { _ in
        AxisGridLine().foregroundStyle(Ink.line)
      }
    }
    .timeAxis(from: first, to: last)
    .chartXSelection(value: touched ?? .constant(nil))
    .allowsHitTesting(touched != nil)
    .padding(.top, stretches.isEmpty ? 0 : 18)
  }

  private var runs: [[Point]] {
    points.reduce(into: []) { runs, point in
      if let before = runs.last?.last, point.unix - before.unix <= gap {
        runs[runs.count - 1].append(point)
      } else {
        runs.append([point])
      }
    }
  }
}

extension TimeLine {
  /// Effort from the day's first reading to its latest, averaged over five minutes, with sleep and activity
  /// picked out.
  init?(effort dashboard: Dashboard, touched: Binding<Date?>? = nil) {
    guard let active = dashboard.active, let first = active.levels.keys.min(),
      let last = active.levels.keys.max(), last > first
    else { return nil }
    let points = Dictionary(grouping: active.levels) { $0.key / 300 }
      .map { slot, levels in
        Point(
          unix: min(max(first, slot * 300 + 150), last + 60),
          value: levels.map(\.value).reduce(0, +) / Double(levels.count))
      }.sorted { $0.unix < $1.unix }
    let asleep = dashboard.journal.nights.suffix(4).map {
      Stretch(
        start: $0.session.start, end: $0.session.end, color: Ink.sleep, strength: 0.3,
        name: "Asleep")
    }
    let working = dashboard.workouts.map {
      Stretch(
        start: $0.start, end: $0.end, color: Ink.work, strength: 0.45, name: "Workout")
    }
    self.init(
      points: points, first: first, last: last + 60,
      range: 0...max(0.7, (points.map(\.value).max() ?? 0) * 1.06), stretches: asleep + working,
      gap: 900, name: "Effort", touched: touched)
  }
}
