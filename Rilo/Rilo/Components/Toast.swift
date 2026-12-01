import SwiftUI

/// The ONE pop-up toast/banner every screen uses ("relocked early...",
/// "you're all set for ...", Rilo's over-the-promise line). It always:
///   - goes away by itself after `Toast.SECONDS` (3s)
///   - goes away right away on a tap, or a swipe toward its edge
///   - only takes touches where it's drawn, and none once it's gone
/// `key` restarts the 3s when a new toast replaces the old one.
struct RiloToast<Content: View>: View {
    enum Edge { case top, bottom }

    var edge: Edge = .bottom
    var key: AnyHashable = 0
    let onDismiss: () -> Void
    @ViewBuilder let content: Content

    @State private var drag: CGFloat = 0
    @State private var gone = false

    var body: some View {
        Button(action: dismiss) { content }
            .buttonStyle(.tap)
            .accessibilityHint("tap to clear")
            .offset(y: drag)
            .opacity(1 - min(0.6, abs(drag) / 120))
            .simultaneousGesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { v in
                        let dy = v.translation.height
                        /* it only follows the finger toward its own edge */
                        drag = edge == .top ? min(0, dy) : max(0, dy)
                    }
                    .onEnded { _ in
                        if abs(drag) > 30 { dismiss() } else { withAnimation(.spring(duration: 0.25)) { drag = 0 } }
                    })
            .task(id: key) {
                gone = false
                drag = 0
                if Toast.stays { return }
                try? await Task.sleep(for: .seconds(Toast.SECONDS))
                if !Task.isCancelled { dismiss() }
            }
            .allowsHitTesting(!gone)
    }

    private func dismiss() {
        guard !gone else { return }
        gone = true
        withAnimation(.easeOut(duration: 0.25)) { onDismiss() }
    }
}

enum Toast {
    /// every toast/banner goes by itself after this long
    static let SECONDS: Double = 3
    /// DEBUG -toaststay: toasts stay up (screenshots only)
    static var stays: Bool {
        #if DEBUG
        return DemoSeed.flag("-toaststay")
        #else
        return false
        #endif
    }
}

// MARK: "+10 xp": the one xp toast

/// Every time xp really goes up (AppState.awardXp is the one place it
/// does), this says so for 3s at the top of whatever screen is showing:
/// "+10 xp", "+15 xp · level 10", "+15 xp · level 10 · bamboo theme
/// unlocked". It only ever shows xp that was actually added, so it can't
/// promise anything (a capped "never mind" past the daily few shows nothing).
@Observable @MainActor
final class XpToast {
    static let shared = XpToast()

    /// the line showing now (nil = nothing)
    private(set) var text: String?
    /// bumps on every new toast so a second one restarts the 3s
    private(set) var key = 0
    /// the last xp shown (FlowCheck reads it)
    private(set) var lastAmount = 0

    /// `from`/`to`: the level before and after this xp
    func show(_ amount: Int, from: Int, to: Int) {
        guard amount > 0 else { return }
        var parts = ["+\(amount) xp"]
        if to > from { parts.append("level \(to)") }
        if let t = Themes.unlockedBetween(from, to).last { parts.append("\(t.name) theme unlocked") }
        let line = parts.joined(separator: " · ")
        lastAmount = amount
        withAnimation(.spring(duration: 0.3)) {
            text = line
            key += 1
        }
    }

    func clear() { text = nil }
}

/// Drawn once, over every screen (RootView).
struct XpToastOverlay: View {
    let toast = XpToast.shared

    var body: some View {
        if let text = toast.text {
            VStack {
                RiloToast(edge: .top, key: toast.key, onDismiss: { toast.clear() }) {
                    HStack(spacing: 6) {
                        Text("⭐")
                        Text(text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .font(.fredoka(16, 600))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(RC.ink))
                    .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(text)
                Spacer()
            }
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}
