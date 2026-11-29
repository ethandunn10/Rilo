import SwiftUI
import UserNotifications

/// You ▸ notifications: on or off, and "turn on" (iOS's prompt if they've
/// never answered, else iOS Settings for Rilo). Rilo works fully either
/// way: the shield opens Rilo itself; only the backup "tap here to unlock"
/// and reminders need notifications, and they just stay quiet when off.
struct NotificationsRow: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var status: UNAuthorizationStatus = .notDetermined

    private var on: Bool { status == .authorized || status == .provisional || status == .ephemeral }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: on ? "bell.fill" : "bell.slash")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(on ? RC.greenDeep : RC.ink2)
                .frame(width: 28)
                .accessibilityHidden(true)
            Text("notifications: \(on ? "on" : "off")")
                .font(.fredoka(17, 600))
                .foregroundStyle(RC.ink)
            Spacer()
            if !on {
                Button("turn on", action: turnOn)
                    .font(.fredoka(16, 700))
                    .foregroundStyle(RC.greenDeep)
                    .buttonStyle(.tap)
            }
        }
        .frame(minHeight: 44)
        .youCard(0.05)
        .task { await refresh() }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await refresh() } } }
    }

    private func refresh() async {
        let s = await UNUserNotificationCenter.current().notificationSettings()
        status = s.authorizationStatus
        RiloShared.notificationsOn = on
    }

    private func turnOn() {
        if status == .notDetermined {
            RiloNotifications.shared.askPermission { _ in Task { await refresh() } }
        } else if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
