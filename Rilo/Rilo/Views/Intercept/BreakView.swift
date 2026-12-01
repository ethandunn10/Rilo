import SwiftUI

/// Port of app/src/screens/Break.jsx (exact port of designs/Break.dc.html).
/// Rilo's reply to "taking a break".
struct BreakView: View {
    @Environment(AppState.self) private var state

    @State private var mins = Self.startMins

    /// DEBUG `-breakmins 5|10|15` picks a length up front (screenshots)
    private static var startMins: Int {
        #if DEBUG
        if let m = DemoSeed.arg("-breakmins").flatMap(Int.init) { return m }
        #endif
        return 15
    }

    var body: some View {
        ReplyScreen {
            YouSaidPill(text: "you said: taking a break")

            RiloView(skin: state.chosenRilo, mood: "proud", size: 160, motion: .jump, talks: true)
                .frame(maxWidth: .infinity)

            Text("you earned it. enjoy it, then i'll come get you.")
                .font(.fredoka(21, 600))
                .webLineHeight(21, 1.3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 16 + 2)
                .padding(.horizontal, 18 + 2)
                .bubble(BubbleShape(), fill: RC.card, border: RC.line)
                .rise(0.1, duration: 0.5)

            /* the break is one normal open (its length is the plan's, not
               picked here: a 5/10/15 picker would promise a length the
               unlock doesn't use) */
            let open = Int(state.planOpenMinutes(state.currentApp))
            let locked = state.lockOf(state.currentApp).locked || open <= 0
            /* locked: no length to promise (the check-in shows the way in) */
            if !locked {
                VStack(alignment: .leading, spacing: 12) {
                    Text(state.onPool(state.currentApp) ? "left today" : "one open")
                        .accessibilityAddTraits(.isHeader)
                        .font(.fredoka(17, 600))
                        .foregroundStyle(RC.ink2)
                    Text("\(open) min")
                        .accessibilityLabel("\(open) minutes")
                        .font(.fredoka(46, 700))
                        .frame(maxWidth: .infinity)
                }
                .padding(16 + 2)
                .bubble(RoundedRectangle(cornerRadius: 24, style: .continuous), fill: RC.card, border: RC.line, drop: 3)
                .rise(0.2, duration: 0.5)
            }

            Spacer(minLength: 0)

            VStack(spacing: 6) {
                /* the normal unlock: "unlock <app>?" → reason → breathing →
                   open (never straight in, no breathing) */
                PillButton(title: locked ? "i still need it" : "start my break", height: 56) {
                    state.checkIn(state.currentApp, via: "break")
                }
                /* saying no is a win: xp for the first few a day (winXp),
                   and the label only promises it while it still pays */
                let pays = state.winXpLeft
                Button {
                    state.saidNo()
                    state.neverMindWin()
                    state.go(.home, dir: .back)
                } label: {
                    Text(pays ? "actually, never mind · +\(AppState.NEVER_MIND_XP) xp" : "actually, never mind")
                        .font(.fredoka(16, 600))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(8)
                }
                .buttonStyle(.plainTap)
            }
            .rise(0.3, duration: 0.5)
        }
    }

    private func lengthButton(_ m: Int) -> some View {
        let on = mins == m
        return Button { mins = m } label: {
            Text("\(m) min")
                .font(.fredoka(17, 600))
                .foregroundStyle(on ? .white : RC.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Capsule().fill(on ? RC.ink : Color.white.opacity(0.85)))
                .overlay(Capsule().strokeBorder(on ? RC.ink : .white, lineWidth: 2))
        }
        .buttonStyle(.tap(0.94))
        .accessibilityLabel("\(m) minutes")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
