import SwiftUI

extension Color {
  init(_ hex: UInt32) {
    self.init(
      .sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
      blue: Double(hex & 255) / 255)
  }
}

/// White words on the light, and on the dark sheet below it. Red marks effort and blue marks sleep, wherever
/// either is drawn. Rules and measurements: docs/guidelines.md.
enum Ink {
  static let full = Color.white
  /// Only on the sheet. Straight on the light, anything fainter than white falls below 4.5:1.
  static let quiet = Color.white.opacity(0.66)
  /// Gridlines, the faintest marks.
  static let line = Color.white.opacity(0.12)
  static let band = Color.white.opacity(0.11)
  static let sheet = Color(0x150306)
  static let work = Color(0xFF3B50)
  /// Lightened from the lantern's blue, which vibrates against red at full strength.
  static let sleep = Color(0x7482FF)
}

enum Space {
  static let edge: CGFloat = 20
  /// Between parts of the sheet. At least twice the space inside one.
  static let part: CGFloat = 40
  static let radius: CGFloat = 22
}

enum Motion {
  static let change = Animation.smooth(duration: 0.28)
}

/// A page: its answer on the light, then the evidence on one dark sheet that rises over it.
struct Page<Head: View, Content: View>: View {
  @ViewBuilder let head: Head
  @ViewBuilder let content: Content

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        head.padding(.horizontal, Space.edge - 4).padding(.bottom, 28)
        Sheet { content }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .overLight()
  }
}

extension Page where Head == EmptyView {
  init(@ViewBuilder content: () -> Content) {
    self.init(head: { EmptyView() }, content: content)
  }
}

/// Opaque, because text over moving light through glass loses its contrast. It runs on below the last part, so the
/// page never ends in an empty stretch of light.
struct Sheet<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    let shape = UnevenRoundedRectangle(
      topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous)
    VStack(alignment: .leading, spacing: Space.part) { content }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, Space.edge).padding(.top, 28).padding(.bottom, 48)
      .background(alignment: .top) {
        shape.fill(Ink.sheet)
          .overlay { shape.strokeBorder(.white.opacity(0.1), lineWidth: 0.5) }
          .padding(.bottom, -2_000)
      }
  }
}

/// One part of the sheet: a sentence saying what it shows, then the evidence.
struct Part<Content: View>: View {
  let title: String
  var detail: String?
  /// Set where the whole part opens a page.
  var opens = false
  @ViewBuilder let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 4) {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Text(title).font(.title3.weight(.semibold)).monospacedDigit()
            .contentTransition(.numericText()).fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
          Spacer(minLength: 0)
          if opens {
            Image(systemName: "chevron.right").font(.subheadline.weight(.semibold))
              .foregroundStyle(Ink.quiet).accessibilityHidden(true)
          }
        }
        if let detail {
          Text(detail).font(.subheadline).foregroundStyle(Ink.quiet).monospacedDigit()
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      content
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .contentShape(.rect)
  }
}

extension Part where Content == EmptyView {
  init(title: String, detail: String? = nil, opens: Bool = false) {
    self.init(title: title, detail: detail, opens: opens) { EmptyView() }
  }
}

/// A notice or a request, on its own small dark plate above the page's answer.
struct Panel<Content: View>: View {
  var spacing: CGFloat = 10
  @ViewBuilder let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: spacing) { content }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(16)
      .background(Ink.sheet, in: .rect(cornerRadius: Space.radius, style: .continuous))
  }
}

extension View {
  /// Puts a list, form or scrolling page over the light.
  func overLight() -> some View {
    scrollContentBackground(.hidden).background { Glow().ignoresSafeArea() }
      .foregroundStyle(Ink.full)
  }

  /// Rows of a list or form, on the sheet's dark.
  func sheetRows() -> some View {
    listRowBackground(Ink.sheet).listRowSeparatorTint(Ink.line)
  }

  /// The title of a tab, large at the top left.
  @ViewBuilder func tabTitle(_ title: String, detail: String? = nil) -> some View {
    let titled = navigationTitle(title).toolbarTitleDisplayMode(.inlineLarge)
    if #available(iOS 26, *), let detail { titled.navigationSubtitle(detail) } else { titled }
  }

  /// The title of a page opened from another.
  func detailTitle(_ title: String) -> some View {
    navigationTitle(title).navigationBarTitleDisplayMode(.inline)
  }

  /// The one action worth standing out. Solid white, because tinted glass is too faint over the light.
  func mainAction() -> some View {
    buttonStyle(.borderedProminent).buttonBorderShape(.roundedRectangle(radius: 14))
      .controlSize(.large).tint(.white).foregroundStyle(.black).fontWeight(.semibold)
  }
}

/// The largest words on a page, one line each and set close, then a sentence.
struct Lead: View {
  let lines: [String]
  let detail: String?
  /// Settles in once when the page first shows, the app's one flourish.
  var arrives = false
  @ScaledMetric private var scaled: CGFloat
  @State private var hasArrived = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  init(_ lines: [String], detail: String? = nil, size: CGFloat = 60, arrives: Bool = false) {
    self.lines = lines
    self.detail = detail
    self.arrives = arrives
    _scaled = ScaledMetric(wrappedValue: size, relativeTo: .largeTitle)
  }

  var body: some View {
    // Any larger and the longest words would not fit across the page.
    let size = min(scaled, 76)
    let still = !arrives || reduceMotion || hasArrived
    VStack(alignment: .leading, spacing: 10) {
      VStack(alignment: .leading, spacing: -size * 0.25) {
        ForEach(lines, id: \.self) { line in
          Text(line).font(.system(size: size, weight: .semibold)).tracking(-size * 0.03)
            .lineLimit(1).minimumScaleFactor(0.5)
        }
      }
      .padding(.leading, -2)
      .offset(y: still ? 0 : 14).opacity(still ? 1 : 0)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(lines.joined(separator: " "))
      .accessibilityAddTraits(.isHeader)
      if let detail {
        Text(detail).font(.body.weight(.medium)).fixedSize(horizontal: false, vertical: true)
          .opacity(still ? 1 : 0)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 4).padding(.top, 8)
    .onAppear {
      guard arrives, !hasArrived else { return }
      withAnimation(.smooth(duration: 0.7).delay(0.1)) { hasArrived = true }
    }
  }
}

enum AppTab: Hashable { case today, trends, strap }

struct Tabs<Today: View, Trends: View, Strap: View>: View {
  @State var chosen = AppTab.today
  @ViewBuilder let today: Today
  @ViewBuilder let trends: Trends
  @ViewBuilder let strap: Strap

  var body: some View {
    let tabs = TabView(selection: $chosen) {
      Tab("Today", systemImage: "heart.fill", value: AppTab.today) { today }
      Tab("Trends", systemImage: "chart.xyaxis.line", value: AppTab.trends) { trends }
      Tab("Strap", systemImage: "applewatch", value: AppTab.strap) { strap }
    }
    .tint(.white)
    // The pages glow like a dimmed room, so the system's own controls should match at any hour.
    .preferredColorScheme(.dark)
    if #available(iOS 26, *) { tabs.tabBarMinimizeBehavior(.onScrollDown) } else { tabs }
  }
}
