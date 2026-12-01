import SwiftUI

/// Home's "do this instead" card, from what Rilo really knows about them:
///   1. "did you do it?" 👍 / 👎 for the last suggestion they said ok to
///      (once, the next time they're in Rilo after a while)
///   2. before the time they usually reach for their apps (their unlock
///      reasons + times): "you usually open apps after school, mostly
///      bored. before then: …"
///   3. one thing from THEIR hobbies / goals (liked ones first)
///   4. nothing to go on: "what's something you'd rather be doing?"
struct HomeInsteadCard: View {
    @Environment(AppState.self) private var state
    @State private var typed = ""
    /// the idea they just took: "nice, go do it 💪" for a moment, then the
    /// card moves on to the next one
    @State private var justTook: String? = nil
    /// the hobby they just typed here ("added fishing. …")
    @State private var justAdded: String? = nil

    var body: some View {
        let _ = state.followUpTick
        let idea = Profile.quickInstead(state.about)
        Group {
            if let t = justTook {
                card(label: "DO THIS INSTEAD", title: t, note: "nice, go do it 💪")
            } else if let f = state.followUpDue() {
                followUp(f.text)
            } else if let p = state.patternDue(), let idea {
                card(label: "BEFORE YOU USUALLY SCROLL",
                     title: idea,
                     note: "you usually scroll \(p.label), mostly \"\(p.reason)\".")
            } else if let idea, let next = state.nextTodayItem() {
                /* something real is coming up: fit it in before */
                card(label: "BEFORE \(next.title.uppercased()) AT \(Addons.fmtClock(next.start ?? "").uppercased())",
                     title: idea, note: nil)
            } else if let idea {
                card(label: "DO THIS INSTEAD", title: idea, note: nil)
            } else if let typedHobby = state.about.details["other"]?.last,
                      let general = IdeaBank.general().first?.text {
                /* a hobby they typed that Rilo has no ideas for yet
                   ("fishing"): say so, and give a general one, instead of
                   asking "what would you rather be doing?" forever */
                card(label: "DO THIS INSTEAD", title: general,
                     note: justAdded == typedHobby
                        ? "added \(typedHobby). i don't have ideas for it yet, so here's a general one."
                        : "i don't have ideas for \(typedHobby) yet, so here's a general one.")
            } else {
                ask
            }
        }
        .homeCard()
    }

    /// tapping the idea takes it: "did you do it?" comes later (it used to
    /// just open the Plan tab and record nothing)
    private func card(label: String, title: String, note: String?) -> some View {
        let taken = justTook == title
        return Button {
            guard !taken else { return }
            justTook = title
            state.suggestionAccepted(title)
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.8))
                withAnimation(.easeOut(duration: 0.25)) { justTook = nil }
            }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(label)
                        .font(.inter(11.5, 700))
                        .tracking(11.5 * 0.08)
                        .foregroundStyle(Color(hex: "#52715A"))
                    Text(title)
                        .font(.fredoka(20, 600))
                        .foregroundStyle(RC.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let note {
                        Text(note)
                            .font(.fredoka(14, 500))
                            .foregroundStyle(RC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !taken {
                    Image(systemName: "hand.thumbsup.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color(hex: "#1F6B2E"))
                    .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.tap)
        .accessibilityHint(taken ? "" : "tap to take this idea")
    }

    private func followUp(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DID YOU DO IT?")
                .font(.inter(11.5, 700))
                .tracking(11.5 * 0.08)
                .foregroundStyle(Color(hex: "#52715A"))
            Text(text)
                .font(.fredoka(19, 600))
                .foregroundStyle(RC.ink)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                thumb("👍", "yes, did it") { state.answerFollowUp(did: true) }
                thumb("👎", "no, didn't") { state.answerFollowUp(did: false) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func thumb(_ emoji: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(emoji)
                .font(.system(size: 26))
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
        }
        .buttonStyle(.tap)
        .accessibilityLabel(label)
    }

    private var ask: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("what's something you'd rather be doing?")
                .font(.fredoka(19, 600))
                .foregroundStyle(RC.ink)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                TextField("e.g. skating", text: $typed)
                    .font(.fredoka(17, 600))
                    .submitLabel(.done)
                    .onSubmit(add)
                    .padding(.horizontal, 16)
                    .frame(height: 46)
                    .background(Capsule().fill(Color.white))
                    .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                if !typed.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button(action: add) {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 46, height: 46)
                            .background(Circle().fill(RC.greenDeep))
                    }
                    .buttonStyle(.tap)
                    .accessibilityLabel("add")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func add() {
        let t = typed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        typed = ""
        /* "idk" / "not really" isn't a hobby */
        guard !t.isEmpty, !Listen.isNonAnswer(t) else { return }
        /* "i play basketball" → basketball; "i don't play basketball
           anymore" / "i hate this app" → nothing saved */
        let heard = Listen.hobbiesIn(t)
        if !heard.isEmpty {
            for h in heard { state.addHobby(h) }
            justAdded = heard.last
        } else if AppState.plainHobby(t) {
            state.addHobby(t)
            justAdded = t
        }
    }
}
