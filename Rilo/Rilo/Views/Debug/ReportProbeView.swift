#if DEBUG
import SwiftUI
import DeviceActivity
import FamilyControls

/// DEBUG ONLY (`-reportprobe`): is the RiloReport extension called and
/// drawn? Asks for Screen Time (individual) and shows the plain-text probe
/// (yellow, no custom fonts), Home's card and onboarding's average, each in
/// a bordered box with a red "not drawn" behind it.
struct ReportProbeView: View {
    @State private var status = "asking for screen time…"
    @State private var ready = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("report probe").font(.title2.bold())
                Text(status).font(.footnote)
                Text("extension in app: \(RiloReportContext.installed ? "yes" : "NO")").font(.footnote)
                if ready {
                    box("rilo.probe", RiloReportContext.probe, RiloReportContext.today, 60)
                    box("rilo.totalToday", RiloReportContext.totalToday, RiloReportContext.today, 80)
                    box("rilo.weekAverage", RiloReportContext.weekAverage, RiloReportContext.lastWeek, 220)
                }
            }
            .padding()
        }
        .background(Color.white)
        .task {
            do {
                try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                status = "screen time: \(AuthorizationCenter.shared.authorizationStatus)"
                ready = true
            } catch {
                status = "screen time failed: \(error)"
            }
        }
    }

    private func box(_ name: String, _ context: DeviceActivityReport.Context, _ filter: DeviceActivityFilter,
                     _ height: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).font(.caption.monospaced())
            ZStack {
                Text("not drawn").foregroundStyle(.red)
                DeviceActivityReport(context, filter: filter)
            }
            .frame(height: height)
            .border(Color.black)
        }
    }
}
/// You ▸ advanced (Debug builds): open the probe on the phone
struct ReportProbeLink: View {
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            Text("screen time report check").font(.fredoka(15, 600)).foregroundStyle(RC.greenDeep)
        }
        .buttonStyle(.tap)
        .sheet(isPresented: $open) { ReportProbeView() }
    }
}
#endif
