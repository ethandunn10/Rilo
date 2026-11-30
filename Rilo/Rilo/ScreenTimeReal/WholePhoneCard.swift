import SwiftUI
import FamilyControls

/// The total screen time plan counts the WHOLE phone. iOS has no "every
/// app" event, so Rilo needs Apple's picker once with "All Apps &
/// Categories" ticked; then the monitor hears the phone's total every 5
/// minutes and locks the picked apps at their number, even with Rilo
/// closed. Shown on Home (real Screen Time, total screen time plan) until
/// they've done it. Nothing in it gets locked: it's only counted.
struct WholePhoneCard: View {
    @Environment(AppState.self) private var state
    @State private var picking = false
    @State private var selection = RiloTokens.totalSelection
    @State private var done = RiloTokens.countsWholePhone

    var body: some View {
        if !done {
            Button { picking = true } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("COUNT YOUR WHOLE PHONE")
                        .font(.inter(12, 700))
                        .tracking(1.2)
                        .foregroundStyle(Color(hex: "#52715A"))
                    Text("so your time left is your real screen time")
                        .font(.fredoka(18, 600))
                        .multilineTextAlignment(.leading)
                    Text("tap \u{201C}All Apps & Categories\u{201D}, then done. nothing extra gets locked.")
                        .font(.inter(13, 600))
                        .foregroundStyle(RC.ink2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .homeCard()
            }
            .buttonStyle(.tap)
            .familyActivityPicker(headerText: "tap All Apps & Categories, then done",
                                  isPresented: $picking, selection: $selection)
            .onChange(of: selection) { _, next in
                guard !next.categoryTokens.isEmpty else { return }
                (state.screenTimeService as? FamilyControlsScreenTimeService)?.countWholePhone(next)
                track("screentime", "counting the whole phone (\(next.categoryTokens.count) categories)")
                done = true
            }
        }
    }
}
