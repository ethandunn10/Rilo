import SwiftUI
import DeviceActivity

/// Onboarding: "about how much screen time a day?" Simple chips, their own
/// estimate. When the iPhone's real number has loaded (the RiloReport
/// extension draws it; Rilo itself can't read it), it shows under the
/// question as a hint: "iphone says ~3h 40m a day".
struct EstimateView: View {
    @Environment(AppState.self) private var state
    @State private var picked: Double? = nil

    /// the chips and the hours each stands for
    static let CHIPS: [(label: String, hours: Double)] = [
        ("under 2h", 1.5), ("2–4h", 3), ("4–6h", 5), ("6–8h", 7), ("8h+", 9),
    ]

    var body: some View {
        ZStack {
            SkyView(hills: .low)
            VStack(spacing: 16) {
                BackButton { state.goTo(.pickapps, dir: .back) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                RiloView(skin: AppState.OG_SKIN, mood: "curious", size: 150, talks: true)
                Text("about how much screen time a day?")
                    .font(.fredoka(28, 700))
                    .foregroundStyle(RC.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if state.realScreenTime && RiloReportContext.installed {
                    ScreenTimeReport(context: RiloReportContext.weekHint, filter: RiloReportContext.lastWeek,
                                     loading: "checking what your iphone says…")
                        .frame(height: 44)
                }
                ChipFlow(spacing: 8) {
                    ForEach(Self.CHIPS, id: \.label) { c in
                        let on = picked == c.hours
                        Button { picked = c.hours } label: {
                            Text(c.label)
                                .font(.fredoka(18, 600))
                                .foregroundStyle(on ? .white : RC.ink)
                                .padding(.horizontal, 18)
                                .frame(minHeight: 48)
                                .background(Capsule().fill(on ? RC.greenDeep : .white))
                                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                        }
                        .buttonStyle(.tap)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
                PillButton(title: "continue", fill: RC.greenDeep, textColor: .white, disabled: picked == nil) {
                    if let picked { state.estimatePicked(picked) }
                }
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(34))
        }
        .onAppear {
            if state.time.now > 0 { picked = Self.CHIPS.min { abs($0.hours - state.time.now) < abs($1.hours - state.time.now) }?.hours }
        }
    }
}
