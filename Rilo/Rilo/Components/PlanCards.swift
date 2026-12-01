import SwiftUI

/// The three blocking rules as swipeable cards, the same on onboarding's
/// plan screen and You ▸ your plan:
///   daily limit   X hours a day in total on the picked apps
///   open limit    X opens a day, Y min each
///   block time    locked during school hours / after 10pm
/// Tapping a card switches the rule (AppState.applyPlanRule, which changes
/// the real blocking); "edit" changes its numbers.
struct PlanCards: View {
    @Environment(AppState.self) private var state
    /// open limit's "edit": the per-app opens screen (where depends on
    /// where the cards are)
    var onEditOpens: () -> Void
    /// onboarding: the card on screen IS the plan (swiping picks it), so
    /// "let's do it" always runs the plan they were looking at. (Ethan
    /// swiped to the daily limit, pressed go, and got open limit's
    /// "6 opens left · 15 min each" because only a tap picked.)
    var pickOnSwipe = false

    @State private var page: String = ""
    @State private var editing: String? = nil

    static let CARDS: [(kind: String, icon: String, title: String)] = [
        ("daily", "hourglass", "daily limit"),
        ("opens", "hand.tap.fill", "open limit"),
        ("blocktime", "moon.zzz.fill", "block time"),
    ]

    var body: some View {
        carousel
            .onAppear { if page.isEmpty { page = state.planRule.kind } }
            .onChange(of: page) { _, k in
                if pickOnSwipe, !k.isEmpty, state.planRule.kind != k { state.applyPlanRule(k) }
            }
            .sheet(item: Binding(get: { editing.map(EditSheet.init) }, set: { editing = $0?.id })) { e in
                editSheet(e.id)
                    .keyboardSafe()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
    }

    // MARK: the three cards: the next ones peek in at the sides, ‹ › and
    // the dots move between them, and a line says there's more

    /// how much of the cards either side shows
    static let PEEK: CGFloat = 34
    /// every card the same size, short enough for an iPhone SE
    static let HEIGHT: CGFloat = 282

    private var carousel: some View {
        let kinds = Self.CARDS.map(\.kind)
        let i = kinds.firstIndex(of: page) ?? 0
        return VStack(spacing: 10) {
            ZStack {
                ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(Self.CARDS, id: \.kind) { c in
                            card(c.kind, icon: c.icon, title: c.title)
                                .containerRelativeFrame(.horizontal)
                                .id(c.kind)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, Self.PEEK + 8, for: .scrollContent)
                /* room for the border and its shadow: nothing cut off */
                .contentMargins(.vertical, 6, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: Binding(get: { page.isEmpty ? nil : page },
                                            set: { if let k = $0 { page = k } }))
                .frame(height: Self.HEIGHT)
                /* .scrollPosition(id:) set before the first layout never
                   scrolls on an iPhone SE (it showed daily limit in the
                   middle while the dots said open limit). So after layout,
                   on the next runloop, scroll the picked plan to the middle:
                   the card on screen is always the picked one. */
                .onAppear {
                    let k = page.isEmpty ? state.planRule.kind : page
                    DispatchQueue.main.async { proxy.scrollTo(k, anchor: .center) }
                }
                }

                /* ‹ › over the peeking edges */
                HStack {
                    chevron("chevron.left", enabled: i > 0, label: "previous plan") { move(-1) }
                    Spacer()
                    chevron("chevron.right", enabled: i < kinds.count - 1, label: "next plan") { move(1) }
                }
                .padding(.horizontal, 4)
            }

            HStack(spacing: 10) {
                ForEach(kinds, id: \.self) { k in
                    Circle()
                        .fill(k == page ? RC.ink : RC.ink.opacity(0.28))
                        .frame(width: 11, height: 11)
                        .onTapGesture { withAnimation { page = k } }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("plan \(i + 1) of \(kinds.count)")
            Text(state.strictLocksPlan ? "strict mode is on. turn it off to switch plans." : "swipe to see other plans")
                .font(.fredoka(15, 600))
                .foregroundStyle(RC.ink2)
                .multilineTextAlignment(.center)
        }
    }

    private func move(_ by: Int) {
        let kinds = Self.CARDS.map(\.kind)
        let i = (kinds.firstIndex(of: page) ?? 0) + by
        guard kinds.indices.contains(i) else { return }
        withAnimation(.easeOut(duration: 0.3)) { page = kinds[i] }
    }

    private func chevron(_ symbol: String, enabled: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(RC.ink)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.white))
                .overlay(Circle().strokeBorder(RC.line, lineWidth: 2))
        }
        .buttonStyle(.tap)
        .opacity(enabled ? 1 : 0)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    // MARK: one rule

    private func card(_ kind: String, icon: String, title: String) -> some View {
        let on = state.planRule.kind == kind
        let pick = state.recommendedRule == kind
        return Button {
            state.applyPlanRule(kind)
            /* a peeking card tapped: bring it to the middle, so the card on
               screen is the plan that's on */
            if page != kind { withAnimation(.easeOut(duration: 0.3)) { page = kind } }
        } label: {
            VStack(spacing: 6) {
                Text("rilo's pick")
                    .font(.fredoka(13, 700))
                    .foregroundStyle(.white)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 10)
                    .background(Capsule().fill(RC.greenDeep))
                    .opacity(pick ? 1 : 0)
                    .accessibilityHidden(!pick)
                Image(systemName: icon)
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(on ? RC.greenDeep : RC.ink)
                    .frame(height: 42)
                    .accessibilityHidden(true)
                /* the title, the number, one short line. Nothing else */
                Text(title)
                    .font(.fredoka(24, 700))
                    .foregroundStyle(RC.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(state.planNumber(kind))
                    .font(.fredoka(28, 700))
                    .foregroundStyle(on ? RC.greenDeep : RC.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(state.planShort(kind))
                    .font(.fredoka(15, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                HStack {
                    Text(on ? "✓ on" : "tap to pick")
                        .font(.fredoka(16, 700))
                        .foregroundStyle(on ? RC.greenDeep : RC.ink2)
                    Spacer()
                    Button { edit(kind) } label: {
                        Text("edit")
                            .font(.fredoka(16, 600))
                            .foregroundStyle(RC.ink)
                            .underline()
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.tap)
                    .accessibilityLabel("edit \(title)")
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(RC.card))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(on ? RC.greenDeep : RC.line, lineWidth: on ? 3 : 2))
        }
        .buttonStyle(.tap(0.97))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func edit(_ kind: String) {
        if state.planRule.kind != kind { state.applyPlanRule(kind) }
        /* strict mode said no to the switch: don't edit a plan they're not on */
        guard state.planRule.kind == kind else { return }
        /* open limit: the per-app opens screen that's already there */
        if kind == "opens" { onEditOpens(); return }
        editing = kind
    }

    // MARK: edits

    private struct EditSheet: Identifiable { let id: String }

    @ViewBuilder
    private func editSheet(_ kind: String) -> some View {
        @Bindable var st = state
        ZStack {
            RC.card.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                Text(kind == "daily" ? "daily limit" : "block time")
                    .font(.fredoka(26, 700))
                    .foregroundStyle(RC.ink)
                if kind == "daily" {
                    Text("your blocked apps, all together, each day. when it's used up, they lock till tomorrow.")
                        .font(.fredoka(17, 600))
                        .foregroundStyle(RC.ink2)
                    HStack(spacing: 18) {
                        stepper("−") { state.setDailyLimit(state.planRule.dailyMins - 15) }
                        Text(Plan.fmtMins(Double(state.planRule.dailyMins)))
                            .font(.fredoka(40, 700))
                            .monospacedDigit()
                            .foregroundStyle(RC.ink)
                            .frame(maxWidth: .infinity)
                        stepper("+") { state.setDailyLimit(state.planRule.dailyMins + 15) }
                            .opacity(state.strictLocksPlan ? 0.35 : 1)
                            .disabled(state.strictLocksPlan)
                    }
                    if state.strictLocksPlan {
                        Text("strict mode: you can lower it, not raise it.")
                            .font(.inter(13, 600))
                            .foregroundStyle(RC.ink2)
                    }
                } else {
                    ScrollView(showsIndicators: false) {
                        ScheduleCard(bedtime: $st.bedtime, school: $st.school, focus: $st.focus,
                                     strictLock: state.strict.on && state.onboarded)
                    }
                }
                Spacer(minLength: 0)
                PillButton(title: "done", fill: RC.greenDeep, textColor: .white) {
                    state.syncScreenTime(force: true)
                    editing = nil
                }
            }
            .padding(24)
        }
    }

    private func stepper(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.fredoka(30, 700))
                .foregroundStyle(RC.ink)
                .frame(width: 58, height: 58)
                .background(Circle().fill(Color.white))
                .overlay(Circle().strokeBorder(RC.line, lineWidth: 2))
        }
        .buttonStyle(.tap)
        .accessibilityLabel(label == "+" ? "add 15 minutes" : "take away 15 minutes")
    }

}
