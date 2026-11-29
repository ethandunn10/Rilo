import SwiftUI

/// Real Screen Time's relock screen: where tapping the Live Activity (or
/// opening Rilo mid-open) lands. The shield is down on the real app and
/// iOS's DeviceActivity timer puts it back when the minutes run out, even
/// with Rilo closed, so there's no pretend app and no fake clock: how long
/// is left (the wall clock since the open started) and "done? relock it"
/// (unspent minutes bank as time saved). The reason was asked before the
/// unlock, so it isn't asked again here.
struct RealSessionView: View {
    @Environment(AppState.self) private var state
    @State private var done = false

    var body: some View {
        let s = state.session
        let app = state.currentApp

        ZStack {
            SkyView(hills: .low)
            VStack(spacing: 20) {
                /* back to the app, the timer keeps running (swipe down works too) */
                BackButton { state.go(.home, dir: .back) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                AppPill(app: app)

                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    let left = remaining(s, now: ctx.date)
                    /* the daily pool: "2:41:00 left today", like the session bar */
                    Text(s.kind == "daily" ? SessionBar.hms(left) + " left today" : Self.clock(left) + " left")
                        .font(.fredoka(56, 700))
                        .monospacedDigit()
                        .foregroundStyle(RC.greenDeep)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityLabel("\(Int(left / 60)) minutes \(Int(left) % 60) seconds left")
                        .onChange(of: left <= 0, initial: true) { _, over in
                            /* time's up while they're looking at Rilo: the
                               shield is already back, charge the whole open */
                            if over { finish(s.cap) }
                        }
                }

                RiloView(skin: state.chosenRilo, mood: "coach", size: 170, talks: false)
                Spacer(minLength: 0)
                PillButton(title: "done? relock it", fill: RC.greenDeep, textColor: .white) {
                    finish(usedMins(s))
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, WebLayout.top(40))
            .padding(.bottom, WebLayout.bottom(34))
        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { g in
            if g.translation.height > 120 && abs(g.translation.width) < 80 { state.go(.home, dir: .back) }
        })
    }

    private func usedMins(_ s: Session, now: Date = Date()) -> Double {
        let start = s.startedAt > 0 ? s.startedAt : JS.nowMs
        return max(0, min(s.cap, (now.timeIntervalSince1970 * 1000 - start) / 60_000))
    }

    private func remaining(_ s: Session, now: Date) -> Double {
        max(0, (s.cap - usedMins(s, now: now)) * 60)
    }

    private func finish(_ mins: Double) {
        if done { return }
        done = true
        state.finishSession(state.currentApp, minutesUsed: mins)
    }

    static func clock(_ secs: Double) -> String {
        let t = Int(secs.rounded(.up))
        return "\(t / 60):\(String(format: "%02d", t % 60))"
    }
}
