import SwiftUI

/// Home, after an unlock when the app couldn't be opened directly:
/// "you're all set for instagram. go open it 👋". The session bar under it
/// already shows the timer. No arrows, no buttons; it's a RiloToast, so it
/// goes by itself after 3s and a tap or a swipe up clears it.
struct OpenBanner: View {
    @Environment(AppState.self) private var state
    let app: String

    var body: some View {
        RiloToast(edge: .top, key: app, onDismiss: { state.openBanner = nil }) {
            OpenBannerText(app: app)
                .padding(.horizontal, 18)
                .frame(minHeight: 46)
                .background(Capsule().fill(RC.card))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        }
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

/// "you're all set for instagram. go open it 👋": one font (fredoka), the
/// app name lowercase, the period right after it, one line (shrinks on SE)
struct OpenBannerText: View {
    let app: String

    var body: some View {
        Group {
            /* a real Screen Time pick's name only iOS can draw */
            if let n = AppLaunch.name(for: app) {
                Text("you're all set for \(n.lowercased()). go open it 👋")
            } else {
                HStack(spacing: 4) {
                    Text("you're all set for")
                    AppName(app: app).lineLimit(1).frame(maxWidth: 140).frame(height: 22)
                        .padding(.trailing, -4)
                    Text(". go open it 👋")
                }
            }
        }
        .font(.fredoka(16, 600))
        .foregroundStyle(RC.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}

/// Home: "2 emergency passes today" (only once one is used)
struct PassesToday: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let n = state.passesUsedToday
        if n > 0 {
            Text("🚨 \(n) emergency pass\(n == 1 ? "" : "es") today")
                .font(.fredoka(14, 600))
                .foregroundStyle(RC.ink2)
                .padding(.horizontal, 12)
                .frame(minHeight: 30)
                .background(Capsule().fill(Color.white.opacity(0.8)))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.2))
                .accessibilityLabel("\(n) emergency passes used today")
        }
    }
}
