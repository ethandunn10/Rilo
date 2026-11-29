import ActivityKit
import SwiftUI
import WidgetKit

/// The open's timer on the Lock Screen and in the Dynamic Island:
/// Rilo, the app's name, "8:54 left". Started by the shield or by Rilo
/// (RiloShared.swift, RiloLiveActivity). Tapping it opens Rilo, which lands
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
            /* Lock Screen / banner: Rilo's cream card, ONE solid background
               (it used to stack a gradient over the system tint), dark green
               text either way the phone is set */
            HStack(spacing: 14) {
                rilo(context, size: 60)
                VStack(alignment: .leading, spacing: 3) {
                    /* the name on its own line, the countdown under it: a
                       "1:29:42" never gets cut to "1:29..." */
                    Text(context.attributes.dailyPool == true ? "all your apps" : context.attributes.label)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(Self.ink)
                        .lineLimit(1)
                    countdown(context, size: 24, color: Self.greenDeep)
                    circles(context, color: Self.ink, size: 11)
                    Text(note(context))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Self.ink2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .activityBackgroundTint(Self.cream)
            .activitySystemActionForegroundColor(Self.ink)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    rilo(context, size: 52).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.dailyPool == true ? "all your apps" : context.attributes.label)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        countdown(context, size: 26, color: Self.green)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        circles(context, color: .white, size: 10)
                        Spacer()
                        Text(note(context))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(1)
                    }
                }
            } compactLeading: {
                rilo(context, size: 24)
            } compactTrailing: {
                timer(context)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Self.green)
                    .minimumScaleFactor(0.7)
                    .frame(minWidth: 40, maxWidth: 66)
            } minimal: {
                rilo(context, size: 22)
            }
        }
    }

    /// opens left today as circles: full, half, empty (limited apps only)
    @ViewBuilder
    private func circles(_ context: ActivityViewContext<RiloSessionAttributes>, color: Color, size: CGFloat) -> some View {
        if let total = context.attributes.opensPerDay, total > 0, let left = context.attributes.opensLeft {
            HStack(spacing: 4) {
                ForEach(0..<Int(total.rounded(.up)), id: \.self) { i in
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
                Text("\(Self.opens(left)) left")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(color.opacity(0.8))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Self.opens(left)) opens left today")
        }
    }

    static func opens(_ n: Double) -> String {
        let whole = Int(n)
        return n - Double(whole) >= 0.5 ? (whole == 0 ? "½" : "\(whole)½") : "\(whole)"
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

    private func note(_ context: ActivityViewContext<RiloSessionAttributes>) -> String {
        if over(context) { return "rilo locked it again." }
        return context.attributes.dailyPool == true ? "all your apps together. relock in rilo." : "open rilo to relock it when you're done."
    }

    private func over(_ context: ActivityViewContext<RiloSessionAttributes>) -> Bool {
        context.isStale || context.state.endsAt <= Date()
    }

    /// "8:54 left" (or "time's up")
    private func countdown(_ context: ActivityViewContext<RiloSessionAttributes>, size: CGFloat,
                           color: Color) -> some View {
        Group {
            if over(context) {
                Text("time's up")
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    /* a timer Text takes all the width it can: keep " left"
                       right after the numbers */
                    timer(context).fixedSize()
                    Text(context.attributes.dailyPool == true ? " left today" : " left")
                        .font(.system(size: size * 0.62, weight: .semibold, design: .rounded))
                }
            }
        }
        .font(.system(size: size, weight: .bold, design: .rounded))
        .foregroundStyle(color)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private func timer(_ context: ActivityViewContext<RiloSessionAttributes>) -> some View {
        let now = Date()
        let end = max(now, context.state.endsAt)
        return Text(timerInterval: now...end, countsDown: true)
            .monospacedDigit()
    }
}
