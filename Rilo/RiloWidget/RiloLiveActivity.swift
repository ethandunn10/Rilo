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
            /* Lock Screen / banner: Rilo's sky fading to cream, Rilo on the
               left, the name, the big countdown, one small line */
            HStack(spacing: 14) {
                rilo(context, size: 64)
                VStack(alignment: .leading, spacing: 1) {
                    Text(context.attributes.label)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(Self.ink)
                        .lineLimit(1)
                    countdown(context, size: 34, color: Self.greenDeep)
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
            .background(LinearGradient(colors: [Self.sky, Self.cream], startPoint: .top, endPoint: .bottom))
            .activityBackgroundTint(Self.cream)
            .activitySystemActionForegroundColor(Self.ink)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    rilo(context, size: 52).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(context.attributes.label)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        countdown(context, size: 30, color: Self.green)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(note(context))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.8))
                }
            } compactLeading: {
                rilo(context, size: 24)
            } compactTrailing: {
                timer(context)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Self.green)
                    .frame(maxWidth: 52)
            } minimal: {
                rilo(context, size: 22)
            }
        }
    }

    /// the small panda made for Live Activities (RiloWidget assets
    /// la-rilo-<skin>, 156px: a full-size image is too big and iOS draws
    /// a grey box instead)
    private func rilo(_ context: ActivityViewContext<RiloSessionAttributes>, size: CGFloat) -> some View {
        let name = "la-rilo-\(context.attributes.skin)"
        let img = UIImage(named: name) ?? UIImage(named: "la-rilo-original")
        return Group {
            if let img { Image(uiImage: img).resizable().scaledToFit() } else { Color.clear }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func note(_ context: ActivityViewContext<RiloSessionAttributes>) -> String {
        over(context) ? "rilo locked it again." : "tap when you're done to relock it."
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
                    Text(" left")
                }
            }
        }
        .font(.system(size: size, weight: .bold, design: .rounded))
        .foregroundStyle(color)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private func timer(_ context: ActivityViewContext<RiloSessionAttributes>) -> some View {
        let now = Date()
        let end = max(now, context.state.endsAt)
        return Text(timerInterval: now...end, countsDown: true)
            .monospacedDigit()
    }
}
