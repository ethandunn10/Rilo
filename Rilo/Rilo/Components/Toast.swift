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
