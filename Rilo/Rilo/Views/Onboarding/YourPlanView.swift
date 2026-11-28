import SwiftUI

/// "<name>, here's what i'd do." Rilo recommends ONE blocking rule from
/// their answers; they swipe between the three cards and tap one:
///   daily limit   X hours a day in total on the picked apps
///   open limit    X opens a day, Y min each
///   block time    locked during school hours / after 10pm
/// Each card: a big icon, a title, one plain line, "edit". Nothing else.
/// AppState+Plan makes each rule really block.
struct YourPlanView: View {
    @Environment(AppState.self) private var state
    @State private var page: String = ""
    @State private var editing: String? = nil

    static let CARDS: [(kind: String, icon: String, title: String)] = [
        ("daily", "hourglass", "daily limit"),
        ("opens", "hand.tap.fill", "open limit"),
        ("blocktime", "moon.zzz.fill", "block time"),
    ]

    var body: some View {
        let name = state.name.trimmingCharacters(in: .whitespaces).lowercased()

        ZStack {
            SkyView(hills: .low).ignoresSafeArea()
            VStack(spacing: 14) {
                BackButton { state.goTo(.rather, dir: .back) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 22)
                RiloView(skin: AppState.OG_SKIN, mood: "proud", size: 110, talks: true)
                Text(name.isEmpty ? "here's what i'd do." : "\(name), here's what i'd do.")
                    .font(.fredoka(28, 700))
                    .foregroundStyle(RC.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, 22)

                carousel

                Spacer(minLength: 0)
                pinned
            }
            .padding(.top, WebLayout.top(52))
        }
        .onAppear {
            /* Rilo's pick, on and showing, the first time */
            if !state.planRule.chosen { state.applyPlanRule(state.recommendedRule) }
            if page.isEmpty { page = state.planRule.kind }
        }
        .sheet(item: Binding(get: { editing.map(EditSheet.init) }, set: { editing = $0?.id })) { e in
            editSheet(e.id)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: the three cards: the next ones peek in at the sides, ‹ › and
    // the dots move between them, and a line says there's more

    /// how much of the cards either side shows
    static let PEEK: CGFloat = 34

    private var carousel: some View {
        let kinds = Self.CARDS.map(\.kind)
        let i = kinds.firstIndex(of: page) ?? 0
        return VStack(spacing: 10) {
            ZStack {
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
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: Binding(get: { page.isEmpty ? nil : page },
                                            set: { if let k = $0 { page = k } }))
                .frame(height: 300)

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
            Text("swipe to see other plans")
                .font(.fredoka(15, 600))
                .foregroundStyle(RC.ink2)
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
        return Button { state.applyPlanRule(kind) } label: {
            VStack(spacing: 12) {
                Text("rilo's pick")
                    .font(.fredoka(13, 700))
                    .foregroundStyle(.white)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 10)
                    .background(Capsule().fill(RC.greenDeep))
                    .opacity(pick ? 1 : 0)
                    .accessibilityHidden(!pick)
                Image(systemName: icon)
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(on ? RC.greenDeep : RC.ink)
                    .frame(height: 60)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.fredoka(26, 700))
                    .foregroundStyle(RC.ink)
                Text(state.planLine(kind))
                    .font(.fredoka(17, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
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
            .padding(18)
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
        /* open limit: the per-app opens screen that's already there */
        if kind == "opens" { state.go(.limitsonboard); return }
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
                    Text("all your picked apps together, each day.")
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
                    }
                } else {
                    ScrollView(showsIndicators: false) {
                        ScheduleCard(bedtime: $st.bedtime, school: $st.school, focus: $st.focus)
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
        .accessibilityLabel(label == "+" ? "15 minutes more" : "15 minutes less")
    }

    private var pinned: some View {
        Button {
            if FeatureFlags.PAYMENTS { state.go(.paywall) } else { state.finishOnboardingFree() }
        } label: {
            Text(FeatureFlags.PAYMENTS ? "unlock my full plan" : "let's do it")
                .font(.fredoka(20, 600))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(Capsule().fill(RC.ink))
                .cssShadow(Color.rgba(10, 40, 20, 0.3), y: 10, blur: 26)
        }
        .buttonStyle(.tap(0.92))
        .padding(.top, 10)
        .padding(.horizontal, 22)
        .padding(.bottom, WebLayout.bottom(28))
    }
}

private extension View {
    /// padding 14/16 inside a 2px border, radius 26, card fill, ink outline + 4px ink drop
    func planCard() -> some View {
        padding(.vertical, 16)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sticker(fill: RC.card, radius: 26, drop: 4)
    }
}

/// the 15x15 padlock (YourPlan.jsx `Lock`)
struct PlanLockIcon: View {
    var body: some View {
        ZStack {
            SVGPath("M7.5 11H16.5A2.5 2.5 0 0 1 19 13.5V17.5A2.5 2.5 0 0 1 16.5 20H7.5A2.5 2.5 0 0 1 5 17.5V13.5A2.5 2.5 0 0 1 7.5 11Z")
                .stroke(RC.ink3, lineWidth: 2.2 * 15 / 24)
            SVGPath("M8.5 11V8a3.5 3.5 0 0 1 7 0v3")
                .stroke(RC.ink3, lineWidth: 2.2 * 15 / 24)
        }
        .frame(width: 15, height: 15)
        .accessibilityHidden(true)
    }
}

/// "that's more than your goal." — the limits allow more than the goal
private struct YourPlanOverDialog: View {
    let check: PlanCheck
    let onLeave: () -> Void
    let onFit: () -> Void
    @State private var shown = false

    var body: some View {
        ZStack {
            Color.rgba(12, 30, 18, 0.45).ignoresSafeArea()
                .opacity(shown ? 1 : 0)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 11) {
                    RiloView(skin: AppState.OG_SKIN, mood: "curious", size: 62)
                    Text("that's more than your goal.")
                        .font(.fredoka(17, 600))
                        .webLineHeight(17, 1.22)
                        .foregroundStyle(RC.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Text("your limits allow \(Plan.fmtMins(Double(check.allows))) a day — \(Plan.fmtMins(Double(check.by))) over the \(Plan.fmtMins(Double(check.goal))) you picked.")
                    .font(.inter(13, 600))
                    .webLineHeight(13, 1.4)
                    .foregroundStyle(Color(hex: "#43604D"))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button(action: onLeave) {
                        Text("leave it")
                            .font(.fredoka(15, 600))
                            .foregroundStyle(RC.ink)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .overlay(Capsule().strokeBorder(Color.rgba(18, 48, 26, 0.16), lineWidth: 2))
                    }
                    .buttonStyle(.tap)
                    Button(action: onFit) {
                        Text("fit them for me")
                            .font(.fredoka(15, 600))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Capsule().fill(RC.ink))
                    }
                    .buttonStyle(.tap(0.94))
                }
            }
            .padding(.top, 18)
            .padding(.horizontal, 18)
            .padding(.bottom, 16)
            .frame(maxWidth: 320)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(RC.card))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(Color.rgba(18, 48, 26, 0.12), lineWidth: 1.5))
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 14)
            .padding(20)
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityLabel("your limits are over your goal")
        .onAppear { withAnimation(.easeOut(duration: 0.3)) { shown = true } }
    }
}
