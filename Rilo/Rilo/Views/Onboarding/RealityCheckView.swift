import SwiftUI

/// The reality check, right after "your number": the hours they said a day,
/// stretched over the next ~60 years of waking life (16 waking hours a
/// day). One big number, then "let's fix it".
struct RealityCheckView: View {
    @Environment(AppState.self) private var state

    /// years of their waking life on the phone at this rate
    static func years(hoursPerDay: Double, span: Double = 60, wakingHours: Double = 16) -> Double {
        guard hoursPerDay > 0 else { return 0 }
        return span * min(hoursPerDay, wakingHours) / wakingHours
    }

    /// "22" or "7.5"
    static func fmtYears(_ y: Double) -> String {
        let r = (y * 2).rounded() / 2
        return r == r.rounded() ? "\(Int(r))" : String(format: "%.1f", r)
    }

    var body: some View {
        let hours = state.time.now
        let years = Self.fmtYears(Self.years(hoursPerDay: hours))

        ZStack {
            SkyView(hills: .low)
            VStack(spacing: 14) {
                BackButton { state.goTo(.yournumber, dir: .back) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                RiloView(skin: AppState.OG_SKIN, mood: "letdown", size: 150, talks: true)
                Text("reality check.")
                    .font(.fredoka(22, 600))
                    .foregroundStyle(RC.ink2)
                    .accessibilityAddTraits(.isHeader)
                Text("at this rate, that's")
                    .font(.fredoka(24, 600))
                    .foregroundStyle(RC.ink)
                Text("\(years) years")
                    .font(.fredoka(76, 700))
                    .foregroundStyle(RC.ink)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .rise(0.1, duration: 0.5)
                Text("of your life on your phone.")
                    .font(.fredoka(24, 600))
                    .foregroundStyle(RC.ink)
                    .multilineTextAlignment(.center)
                Text("\(GoalStepper.fmtHours(hours)) a day, over the next 60 years you're awake.")
                    .font(.inter(14, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                PillButton(title: "let's fix it", fill: RC.greenDeep, textColor: .white) {
                    state.go(.rather)
                }
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(34))
        }
    }
}
