import SwiftUI
import DeviceActivity

/// A RiloReport report (drawn by iOS from the phone's own Screen Time) with
/// Rilo's states around it, so it is never blank and never loading forever:
///   waiting      "getting your screen time…" in plain words, behind the report (the report covers it when
///                it draws; it has its own solid background)
///   20s, nothing "couldn't load screen time — tap to try again" (a tap
///                asks iOS for the report again)
///   can't run    iOS older than the extension needs: says so plainly
/// The report's own "no screen time from iphone yet" covers the case where
/// iOS answered with no data.
struct ScreenTimeReport: View {
    let context: DeviceActivityReport.Context
    let filter: DeviceActivityFilter
    var loading = "getting your screen time…"

    static let GIVE_UP_AFTER: Double = 20

    @State private var attempt = 0
    @State private var timedOut = false

    var body: some View {
        if let why = RiloReportContext.cantRun {
            Text(why)
                .font(.fredoka(15, 600))
                .foregroundStyle(RC.ink2)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            ZStack(alignment: .leading) {
                Group {
                    if timedOut {
                        Text("couldn't load screen time — tap to try again")
                            .font(.fredoka(16, 600))
                            .foregroundStyle(RC.ink2)
                    } else {
                        /* plain words, no spinning leaf: this row is only 44pt
                           tall and the leaf got cut off (RILO_RULES.md §5) */
                        Text(loading)
                            .font(.fredoka(16, 600))
                            .foregroundStyle(RC.ink2)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                DeviceActivityReport(context, filter: filter)
                    .id(attempt)
            }
            /* after the wait, any tap asks iOS again (harmless if it did draw) */
            .overlay {
                if timedOut {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { retry() }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel("try loading screen time again")
                }
            }
            .task(id: attempt) {
                timedOut = false
                try? await Task.sleep(for: .seconds(Self.GIVE_UP_AFTER))
                if !Task.isCancelled { timedOut = true }
            }
        }
    }

    private func retry() {
        track("report", "retry")
        attempt += 1
    }
}
