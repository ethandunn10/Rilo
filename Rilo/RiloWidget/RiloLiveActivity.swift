import ActivityKit
import CoreText
import SwiftUI
import WidgetKit

/// The open's timer on the Lock Screen and in the Dynamic Island:
/// Rilo, the app's name, the countdown, and what it counts down. Started by
/// Rilo while it's on screen (RiloShared.swift, RiloLiveActivity); iOS won't
/// let the shield start one. Tapping it opens Rilo, which lands
/// on the relock screen ("done? relock it") while the open is running.
/// The countdown is drawn by iOS (Text(timerInterval:)), so it ticks with
/// Rilo closed; at the end time it goes stale and says "time's up".
struct RiloSessionLiveActivity: Widget {
    private static let ink = Color(red: 0x12 / 255, green: 0x30 / 255, blue: 0x1A / 255)
    private static let ink2 = Color(red: 0x2C / 255, green: 0x4A / 255, blue: 0x36 / 255)
    private static let cream = Color(red: 0xFF / 255, green: 0xFB / 255, blue: 0xF1 / 255)
    /// Rilo's sky, top of the card
    private static let sky = Color(red: 0xCF / 255, green: 0xEC / 255, blue: 0xF7 / 255)
    /// RC.greenDeep: the countdown on the light card
    private static let greenDeep = Color(red: 0x2E / 255, green: 0x8B / 255, blue: 0x3E / 255)
    /// RC.green: the countdown on the Dynamic Island's black
    private static let green = Color(red: 0x7E / 255, green: 0xD9 / 255, blue: 0x57 / 255)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RiloSessionAttributes.self) { context in
            /* Lock Screen / banner (and the "Allow Live Activities?"
               preview, which draws this same view): Rilo's cream card set
               BOTH ways (the tint and the view's own background), so it's
               never the system's yellow; the panda fully inside on the
               left; the countdown on its own line. The countdown used to
               be .fixedSize() next to " left": a timer Text asks for a LOT
               of width, so the row got wider than the card, the panda was
               pushed off the left edge and the timer off the right. */
            HStack(alignment: .center, spacing: 12) {
                rilo(context, size: 54)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title(context))
                        .font(Self.fredoka(17))
                        .foregroundStyle(Self.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    countdown(context, size: 30, color: Self.greenDeep)
                    HStack(spacing: 8) {
                        circles(context, color: Self.ink, size: 10)
                        if !note(context).isEmpty {
                            Text(note(context))
                                .font(Self.fredoka(13, semibold: true))
                                .foregroundStyle(Self.ink2)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(Self.cream)
            .activityBackgroundTint(Self.cream)
            .activitySystemActionForegroundColor(Self.ink)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    rilo(context, size: 50).padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title(context))
                            .font(Self.fredoka(15))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        countdown(context, size: 26, color: Self.green)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 8) {
                        circles(context, color: .white, size: 10)
                        if !note(context).isEmpty {
                            Text(note(context))
                                .font(Self.fredoka(12, semibold: true))
                                .foregroundStyle(.white.opacity(0.8))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        Spacer(minLength: 0)
                    }
                }
            } compactLeading: {
                rilo(context, size: 22)
            } compactTrailing: {
                /* over: "done", never a frozen "0:00" */
                Group {
                    if over(context) { Text("done") } else { timer(context) }
                }
                    .font(Self.fredoka(14))
                    .foregroundStyle(Self.green)
                    .multilineTextAlignment(.trailing)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: 58)
            } minimal: {
                rilo(context, size: 20)
            }
        }
    }

    // MARK: Rilo's look

    /// Fredoka, from the app's own bundle (the extension sits inside it:
    /// Rilo.app/PlugIns/RiloWidgetExtension.appex), registered once.
    /// If it can't be found, the rounded system font.
    private static let fontsReady: Bool = {
        let app = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        var any = false
        for face in ["Fredoka-Bold", "Fredoka-SemiBold"] {
            let url = app.appendingPathComponent(face + ".ttf")
            if UIFont(name: face, size: 12) != nil { any = true; continue }
            if FileManager.default.fileExists(atPath: url.path),
               CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) { any = true }
        }
        return any
    }()

    static func fredoka(_ size: CGFloat, semibold: Bool = false) -> Font {
        let face = semibold ? "Fredoka-SemiBold" : "Fredoka-Bold"
        if fontsReady, UIFont(name: face, size: size) != nil { return .custom(face, size: size) }
        return .system(size: size, weight: semibold ? .semibold : .bold, design: .rounded)
    }

    /// the app's real name; "this app" when Rilo doesn't know it. Only the
    /// daily pool is all of them ("your blocked apps").
    private func title(_ context: ActivityViewContext<RiloSessionAttributes>) -> String {
        if context.attributes.dailyPool == true { return "your blocked apps" }
        return context.attributes.name.map { $0.trimmingCharacters(in: .whitespaces) }.flatMap { $0.isEmpty ? nil : $0 }
            ?? "this app"
    }

    /// more circles than this don't fit the row: just the words
    private static let MAX_CIRCLES = 5

    /// opens left today as circles: full, half, empty (limited apps only)
    @ViewBuilder
    private func circles(_ context: ActivityViewContext<RiloSessionAttributes>, color: Color, size: CGFloat) -> some View {
        if let total = context.attributes.opensPerDay, total > 0, let left = context.attributes.opensLeft {
            let count = Int(total.rounded(.up))
            HStack(spacing: 4) {
                ForEach(0..<(count <= Self.MAX_CIRCLES ? count : 0), id: \.self) { i in
                    let fill = min(1, max(0, left - Double(i)))
                    ZStack {
                        Circle().strokeBorder(color, lineWidth: 1.5)
                        if fill >= 1 { Circle().fill(color) }
                        else if fill >= 0.5 {
                            Circle().fill(color).mask(HStack(spacing: 0) { Rectangle(); Color.clear })
                        }
                    }
                    .frame(width: size, height: size)
                }
                Text(Self.opensLeftToday(left, inclThis: context.attributes.inclThis == true))
                    .font(Self.fredoka(12, semibold: true))
                    .foregroundStyle(color.opacity(0.8))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.opensLeftToday(left, inclThis: context.attributes.inclThis == true))
        }
    }

    static func opens(_ n: Double) -> String {
        let whole = Int(n)
        return n - Double(whole) >= 0.5 ? (whole == 0 ? "½" : "\(whole)½") : "\(whole)"
    }

    /// "1 open left today", "½ open left today", "2½ opens left today";
    /// still counting the open that's running: "1 open left, incl. this one"
    static func opensLeftToday(_ n: Double, inclThis: Bool = false) -> String {
        "\(opens(n)) \(n > 0 && n <= 1 ? "open" : "opens") left\(inclThis && n > 0 ? ", incl. this one" : " today")"
    }

    /// "15 min", "7½ min"
    static func mins(_ m: Double) -> String {
        let h = (max(0, m) * 2).rounded() / 2
        let whole = Int(h)
        return (h - Double(whole) >= 0.5 ? (whole == 0 ? "½" : "\(whole)½") : "\(whole)") + " min"
    }

    /// the small panda made for Live Activities (RiloWidget assets
    /// la-rilo-<skin>, 156px: a full-size image is too big and iOS draws
    /// a grey box instead)
    private func rilo(_ context: ActivityViewContext<RiloSessionAttributes>, size: CGFloat) -> some View {
        /* by asset name, from this extension's own catalog */
        let name = UIImage(named: "la-rilo-\(context.attributes.skin)") != nil
            ? "la-rilo-\(context.attributes.skin)" : "la-rilo-original"
        return Image(name).resizable().scaledToFit()
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// the line under the countdown; empty when the circles say it all
    private func note(_ context: ActivityViewContext<RiloSessionAttributes>) -> String {
        let a = context.attributes
        /* Rilo can't see whether iOS has relocked it yet */
        if over(context) { return "time's up. close it." }
        if a.kind == "pass" { return "emergency pass, \(Self.mins(a.minutes ?? 7.5)) · go outside!!!" }
        /* the title already says "your blocked apps" */
        if a.dailyPool == true { return "left today" }
        if a.kind == "free", let m = a.minutes, m > 0 { return "\(Self.mins(m)), then it locks" }
        if a.opensPerDay != nil { return "" }
        return "left, then it locks again"
    }

    private func over(_ context: ActivityViewContext<RiloSessionAttributes>) -> Bool {
        context.isStale || context.state.endsAt <= Date()
    }

    /// the countdown alone on its line ("2:41:00"), or "time's up". Drawn
    /// by iOS to the SAME end date as the app's session bar
    private func countdown(_ context: ActivityViewContext<RiloSessionAttributes>, size: CGFloat,
                           color: Color) -> some View {
        Group {
            if over(context) {
                Text("time's up")
            } else {
                timer(context)
            }
        }
        .font(Self.fredoka(size))
        .foregroundStyle(color)
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func timer(_ context: ActivityViewContext<RiloSessionAttributes>) -> some View {
        let now = Date()
        let end = max(now, context.state.endsAt)
        return Text(timerInterval: now...end, countsDown: true)
            .monospacedDigit()
    }
}
