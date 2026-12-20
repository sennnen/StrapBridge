import StrapCore
import SwiftUI

extension UInt32 {
  var date: Date { Date(timeIntervalSince1970: Double(self)) }
  /// A length of time, as "7h 5m".
  var asDuration: String {
    Duration.seconds(Int(self)).formatted(
      .units(allowed: [.hours, .minutes], width: .narrow, fractionalPart: .hide(rounded: .down)))
  }
}

extension Int {
  var asMinutes: String { UInt32(self * 60).asDuration }
}

extension Double {
  func written(_ digits: Int) -> String { formatted(.number.precision(.fractionLength(digits))) }
}

extension Date {
  var asTime: String { formatted(date: .omitted, time: .shortened) }
  var asLongDay: String { formatted(.dateTime.weekday(.wide).day().month(.wide)) }
  var asDay: String { formatted(.dateTime.weekday().day().month()) }
}

/// "0:21–8:03".
func between(_ start: UInt32, _ end: UInt32) -> String { "\(start.date.asTime)–\(end.date.asTime)" }

extension SleepStage {
  static let shown: [SleepStage] = [.awake, .rem, .light, .deep]
  var name: String {
    switch self {
    case .awake: "Awake"
    case .rem: "REM"
    case .light: "Light"
    case .deep: "Deep"
    }
  }
  /// Which row it stands on in a drawing of the night. Deep sleep is lowest.
  var row: Int { Self.shown.firstIndex(of: self) ?? 0 }
  /// Lighter the nearer to waking, so the order reads without the names. Drawn only on the dark sheet.
  var color: Color {
    switch self {
    case .awake: .white
    case .rem: Color(0xFFA3AE)
    case .light: Ink.work
    case .deep: Ink.sleep
    }
  }
}

/// Where a figure falls against the wearer's usual.
enum Lean {
  case below, within, above
}

extension UsualRange {
  func lean(_ value: Double) -> Lean {
    value < low ? .below : value > high ? .above : .within
  }

  /// The comparison in words. Never better or worse: only higher or lower.
  func words(
    _ value: Double, below: String = "Below usual", within: String = "Usual",
    above: String = "Above usual"
  ) -> String {
    switch lean(value) {
    case .below: below
    case .within: within
    case .above: above
    }
  }

  func text(_ write: (Double) -> String) -> String { "\(write(low))–\(write(high))" }
}

/// A figure with its unit small beside it.
struct Figure: View {
  let value: String
  let unit: String
  var font = Font.title.weight(.semibold)

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 3) {
      Text(value).font(font).monospacedDigit().contentTransition(.numericText())
      if !unit.isEmpty {
        Text(unit).font(.subheadline.weight(.medium)).foregroundStyle(Ink.quiet)
      }
    }
    .lineLimit(1).minimumScaleFactor(0.6)
  }
}

/// A name and a value across the sheet.
struct Row: View {
  let name: String
  var detail: String?
  var value = ""
  var opens = false
  /// Set in a list, which brings its own spacing.
  var isInList = false

  var body: some View {
    HStack(spacing: 8) {
      LabeledContent {
        Text(value).fontWeight(.semibold).foregroundStyle(Ink.full).monospacedDigit()
          .contentTransition(.numericText())
      } label: {
        Text(name)
        if let detail {
          Text(detail).font(.subheadline).foregroundStyle(Ink.quiet).monospacedDigit()
        }
      }
      if opens {
        Image(systemName: "chevron.right").font(.subheadline.weight(.semibold))
          .foregroundStyle(Ink.quiet).accessibilityHidden(true)
      }
    }
    .padding(.vertical, isInList ? 0 : 11).frame(minHeight: isInList ? 0 : 50)
    .contentShape(.rect)
  }
}

/// Rows one under another with a fine line between.
struct Rows<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    VStack(spacing: 0) {
      Group(subviews: content) { rows in
        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
          if index > 0 { Rectangle().fill(Ink.line).frame(height: 0.5) }
          row
        }
      }
    }
  }
}

/// One reading against usual: its name, value and the comparison in words, with the usual range written out.
struct UsualRow: View {
  let name: String
  let value: Double?
  var unit = ""
  var digits = 0
  /// How to write the figures, where a number and unit won't do.
  var write: ((Double) -> String)?
  let usual: UsualRange?
  /// Words for below, within and above usual.
  var words = ("Below usual", "Usual", "Above usual")
  /// Draws where the value falls, for the few readings that explain a verdict.
  var showsBar = false

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 2) {
          Text(name)
          if let value, let usual {
            let said = usual.words(value, below: words.0, within: words.1, above: words.2)
            let range = usual.text(text)
            let against = usual.words(
              value, below: "Below your usual \(range)", within: "Within your usual \(range)",
              above: "Above your usual \(range)")
            Text(showsBar ? said : against)
              .font(.subheadline).foregroundStyle(Ink.quiet).monospacedDigit()
          }
        }
        Spacer(minLength: 8)
        if let value {
          Figure(value: text(value), unit: unit, font: .title3.weight(.semibold))
        } else {
          Text("Not recorded").font(.subheadline).foregroundStyle(Ink.quiet)
        }
      }
      if let value, let usual, showsBar {
        RangeBar(value: value, usual: usual, write: text)
      }
    }
    .padding(.vertical, 14)
    .accessibilityElement(children: .combine)
  }

  private func text(_ value: Double) -> String { write?(value) ?? value.written(digits) }
}

/// A track with the usual range lit and its ends written under it, and a dot where the value falls.
struct RangeBar: View {
  let value: Double
  let usual: UsualRange
  let write: (Double) -> String

  var body: some View {
    let span = max(usual.high - usual.low, 0.01)
    let ends = (usual.low - span, usual.high + span)
    let place = { (x: Double) in min(max((x - ends.0) / (ends.1 - ends.0), 0), 1) }
    VStack(spacing: 6) {
      GeometryReader { space in
        let width = space.size.width
        let middle = space.size.height / 2
        Capsule().fill(.white.opacity(0.14)).frame(width: width, height: 6)
          .position(x: width / 2, y: middle)
        Capsule().fill(.white.opacity(0.42)).frame(width: width / 3, height: 6)
          .position(x: width / 2, y: middle)
        Circle().fill(.white).frame(width: 14, height: 14)
          .overlay { Circle().strokeBorder(Ink.sheet, lineWidth: 2.5) }
          .position(x: 7 + (width - 14) * place(value), y: middle)
      }
      .frame(height: 14)
      GeometryReader { space in
        let width = space.size.width
        Text(write(usual.low)).position(x: width / 3, y: 7)
        Text(write(usual.high)).position(x: width * 2 / 3, y: 7)
      }
      .frame(height: 14)
      .font(.caption).foregroundStyle(Ink.quiet).monospacedDigit()
    }
    .accessibilityHidden(true)
  }
}

/// A dot that beats with the heart, beside a live figure.
struct Beat: View {
  let pulse: [Pulse]
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || pulse.isEmpty)) {
      time in
      let beats = pulse.last?.beats(at: max(time.date, pulse.last?.date ?? time.date)) ?? 0
      let since = beats - beats.rounded(.down)
      let strength = reduceMotion ? 0 : exp(-since * 5)
      Circle().fill(Ink.work).frame(width: 7, height: 7).scaleEffect(1 + 0.45 * strength)
        .opacity(0.65 + 0.35 * strength)
    }
    .frame(width: 10, height: 10)
    .accessibilityHidden(true)
  }
}

/// Readings side by side, or one above another when the text is very large.
struct ReadingRow<Content: View>: View {
  @ViewBuilder let content: Content
  @Environment(\.dynamicTypeSize) private var textSize

  var body: some View {
    let layout =
      textSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18))
      : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
    layout { content }
  }
}

/// Small print, only for a limit the wearer should know about.
struct Footnote: View {
  let text: String
  init(_ text: String) { self.text = text }

  var body: some View {
    Text(text).font(.subheadline).foregroundStyle(Ink.quiet)
      .fixedSize(horizontal: false, vertical: true)
  }
}
