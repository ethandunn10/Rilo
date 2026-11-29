import SwiftUI

/// Onboarding: "what's your screen time right now?" (a normal day, roughly). Simple chips: they pick
/// their own range. (No "iphone says" hint any more, and nothing loads.)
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
                VStack(spacing: 6) {
                    Text("what's your screen time right now?")
                        .font(.fredoka(28, 700))
                        .foregroundStyle(RC.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("a normal day, roughly")
                        .font(.fredoka(16, 600))
                        .foregroundStyle(RC.ink2)
                }
                OptionTiles(options: Self.CHIPS.map { OptionTiles.Option(id: $0.label, label: $0.label) },
                            columns: 3,
                            picked: { id in picked == Self.CHIPS.first { $0.label == id }?.hours },
                            onTap: { id in picked = Self.CHIPS.first { $0.label == id }?.hours })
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
