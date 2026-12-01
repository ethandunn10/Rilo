import SwiftUI

/// Connect what's really on their phone: Calendar (Apple
/// Calendar, which includes Google / Outlook calendars synced to the phone)
/// and Reminders (changed only when they ask Rilo or edit on the Plan
/// tab). Each "connect" is iOS's own permission prompt, with
/// Rilo's loader while it's up. Nothing else (Notes has no way in; Google
/// Tasks and Notion would need a server), and no pretend "connected".
/// Onboarding shows it once (skippable); You ▸ calendar opens it too.
struct ConnectionsView: View {
    @Environment(AppState.self) private var state
    var onboarding = false

    @State private var waiting: String? = nil
    @State private var refused: Set<String> = []

    var body: some View {
        let _ = state.followUpTick
        ZStack {
            SkyView(hills: .low)
            VStack(spacing: 16) {
                BackButton {
                    /* opened from the plan's empty card → back to the plan */
                    let back: Screen = onboarding ? .goalpick : (state.cameFrom == .plan ? .plan : .you)
                    if state.cameFrom == .plan { state.cameFrom = nil }
                    state.goTo(back, dir: .back)
                }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                RiloView(skin: onboarding ? AppState.OG_SKIN : state.chosenRilo, mood: "curious", size: 130, talks: true)
                Text("connect your calendar and reminders")
                    .font(.fredoka(28, 700))
                    .foregroundStyle(RC.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("so i can plan around your day. it all stays on your phone.")
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 10) {
                    row(id: "calendar", icon: "calendar", title: "calendar",
                        sub: "apple, google and outlook calendars on this phone",
                        on: state.calendar.on && state.calendarService.hasAccess) { await state.connectRealCalendar() }
                    row(id: "reminders", icon: "checklist", title: "reminders",
                        sub: "what's due today", on: state.remindersOn) { await state.connectReminders() }
                }
                Spacer(minLength: 0)
                if onboarding {
                    /* one way on: "skip for now" until something's
                       connected, then "continue" */
                    if (state.calendar.on && state.calendarService.hasAccess) || state.remindersOn {
                        PillButton(title: "continue", fill: RC.greenDeep, textColor: .white) { state.go(.aboutyou) }
                    } else {
                        Button("skip for now") { state.go(.aboutyou) }
                            .font(.fredoka(17, 600))
                            .foregroundStyle(RC.ink)
                            .frame(minHeight: 58)
                            .buttonStyle(.tap)
                    }
                }
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(34))
        }
    }

    private func row(id: String, icon: String, title: String, sub: String, on: Bool,
                     connect: @escaping () async -> Bool) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(RC.greenDeep)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(RC.green.opacity(0.25)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.fredoka(18, 700)).foregroundStyle(RC.ink)
                Text(refused.contains(id) ? "not allowed. turn it on in settings ▸ rilo." : sub)
                    .font(.fredoka(13, 500))
                    .foregroundStyle(RC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            if waiting == id {
                RiloLoader(size: 30)
            } else if on {
                Label("connected", systemImage: "checkmark.circle.fill")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 24))
                    .foregroundStyle(RC.greenDeep)
                    .accessibilityLabel("\(title) connected")
            } else if refused.contains(id) {
                Button("settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .font(.fredoka(15, 700))
                .foregroundStyle(RC.greenDeep)
                .buttonStyle(.tap)
            } else {
                Button("connect") {
                    waiting = id
                    Task { @MainActor in
                        let ok = await connect()
                        if !ok { refused.insert(id) }
                        waiting = nil
                    }
                }
                .font(.fredoka(15, 700))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(Capsule().fill(RC.greenDeep))
                .buttonStyle(.tap)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .sticker(fill: RC.card, radius: 20, drop: 3)
    }
}
