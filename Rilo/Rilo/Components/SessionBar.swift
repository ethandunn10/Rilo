import SwiftUI

/// Pinned at the top of every tab while an open is running: the app's
/// icon and name, the live countdown ("· 8:42 left") and "relock". Tapping
/// it opens the full timer screen. Gone when time's up or they relock.
struct SessionBar: View {
    @Environment(AppState.self) private var state

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let now = ctx.date.timeIntervalSince1970 * 1000
            if let s = state.runningSession(now: now), let app = s.app {
                let left = max(0, (s.startedAt + s.cap * 60_000 - now) / 1000)
                HStack(spacing: 10) {
                    Button { state.go(.appopen) } label: {
                        HStack(spacing: 8) {
                            AppLogo(label: app, size: 28, radius: 8)
                                .frame(width: 28, height: 28)
                            /* a name Rilo knows sits right before the "·";
                               only a sealed Screen Time pick needs iOS's
                               own label in a fixed box */
                            if let n = AppLaunch.name(for: app) {
                                Text(n)
                                    .font(.fredoka(16, 600))
                                    .foregroundStyle(RC.ink)
                                    .lineLimit(1)
                            } else {
                                AppName(app: app)
                                    .font(.fredoka(16, 600))
                                    .foregroundStyle(RC.ink)
                                    .lineLimit(1)
                                    .frame(maxWidth: 130, alignment: .leading)
                                    .frame(height: 22)
                            }
                            Text(s.kind == "daily" ? "· \(Plan.fmtMins((left / 60).rounded(.up))) left today"
                                 : "· \(RealSessionView.clock(left)) left")
                                .font(.fredoka(16, 700))
                                .monospacedDigit()
                                .foregroundStyle(RC.greenDeep)
                                .fixedSize()
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.tap)
                    .accessibilityLabel("\(Apps.name(app)) open, \(Int(left / 60)) minutes left. open the timer")

                    Button {
                        let used = max(0, min(s.cap, (now - s.startedAt) / 60_000))
                        state.finishSession(app, minutesUsed: used, goHome: false)
                    } label: {
                        Text("relock")
                            .font(.fredoka(15, 700))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .frame(height: 34)
                            .background(Capsule().fill(RC.greenDeep))
                    }
                    .buttonStyle(.tap)
                }
                .padding(.leading, 10)
                .padding(.trailing, 8)
                .frame(height: 52)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
}
