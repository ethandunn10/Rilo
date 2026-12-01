#if DEBUG
import Foundation

/// DEBUG ONLY: `-screen home -unlockwalk`. Walks the REAL unlock screens
/// (CheckInView on screen, not just AppState) the way a person would, a
/// pause between taps, four times over; the breathing is 5 s every time
/// (15 s strict); pass 15 s. Every step logs when it changes and when its screen is
/// really drawn ("shown …", UnlockLog), and at the end the log is checked
/// for each step being shown in order. Results: stderr "[unlockwalk] …".
@MainActor
enum UnlockWalk {
    static func run(_ state: AppState) async {
        /* -walkslow: 3s between taps, for screenshots of each step */
        let slow = DemoSeed.arguments.contains("-walkslow")
        func pause(_ s: Double) async { try? await Task.sleep(for: .seconds(slow && s >= 1 && s < 2 ? 3 : s)) }
        func say(_ line: String) { FileHandle.standardError.write(Data("[unlockwalk] \(line)\n".utf8)) }

        await pause(2)
        UnlockLog.clear()
        let app = state.tracked.first(where: { state.settingOf($0).mode == .limited }) ?? state.tracked.first ?? "tiktok"
        state.applySetting(app, AppSetting(mode: .limited, opens: 6, minutes: 10))
        state.opens = OpenCounts(date: state.dateKey)
        var fail = 0
        for (n, want) in [5, 5, 5, 5].enumerated() {
            state.goTo(.home); await pause(1)
            state.checkIn(app, via: "walk \(n + 1)")
            /* -walkfromapp: as if the shield opened Rilo (the "◀ app" arrow) */
            if DemoSeed.arguments.contains("-walkfromapp") { state.unlockFromApp = true }
            await pause(1.2)
            state.unlockTapped(); await pause(1.2)
            state.insteadStillNeed(); await pause(1.2)
            state.unlockReasonPicked(CheckInView.REASONS[n % CheckInView.REASONS.count]); await pause(1)
            let wait = state.strict.on ? state.breatheWait - Limits.WAIT_STRICT + Limits.WAIT_NORMAL : state.breatheWait
            if wait != want { fail += 1; say("FAIL open \(n + 1): wait \(wait)s, want \(want)s") }
            /* the screen's own timer ends the breathing */
            await pause(Double(state.breatheWait) + 1)
            if state.unlockStep != .open { fail += 1; say("FAIL open \(n + 1): after breathing on \(state.unlockStep)") }
            if state.session.app != app || state.session.startedAt <= 0 { fail += 1; say("FAIL open \(n + 1): no session started") }
            await pause(1.5)
            state.finishSession(app, minutesUsed: 1); await pause(1)
        }
        /* every walk shows every step's screen, in order */
        let shown = UnlockLog.lines.compactMap { l -> String? in
            guard let r = l.range(of: "shown ") else { return nil }
            return String(l[r.upperBound...])
        }
        /* no "you're in" page any more: the app opens, or Home + its banner */
        let walk = ["unlock", "instead", "reason", "breathe"]
        let expected = Array(repeating: walk, count: 4).flatMap { $0 }
        let seen = shown.filter { walk.contains($0) }
        if seen != expected { fail += 1; say("FAIL screens shown: \(seen.joined(separator: " "))") }
        for l in UnlockLog.lines { say("log \(l)") }
        say(fail == 0 ? "all passed (4 walks, every step shown, 5 s each)" : "\(fail) failed")
        state.goTo(.home)
    }
}
#endif
