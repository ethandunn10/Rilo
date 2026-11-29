import SwiftUI
import UIKit

/// THE keyboard rule for every screen: the field you're typing in is always
/// visible, right above the keyboard.
///
/// SwiftUI already moves content out of the keyboard's way when it can
/// (scroll views scroll, `.safeAreaInset(.bottom)` bars ride the keyboard).
/// It can't when a screen doesn't scroll, ignores the keyboard's safe area,
/// or its field sits in a fixed layout (the "other" tile, the old night
/// check-in). So on top of that, `.keyboardSafe()` measures: once the
/// keyboard is up, if the focused field (the first responder) is still
/// under it, the whole screen slides up by exactly the overlap (+ room for
/// the field's box).
/// It drops back when the keyboard goes.
///
/// Applied ONCE at the root (RootView) and once on each sheet's content,
/// and it only lifts the screen that actually holds the focused field.
extension View {
    func keyboardSafe() -> some View { modifier(KeyboardSafe()) }
    /// gone while the keyboard is up (floating bars that would cover the field)
    func hiddenWhileTyping() -> some View { modifier(HiddenWhileTyping()) }
}

struct HiddenWhileTyping: ViewModifier {
    @State private var up = false
    func body(content: Content) -> some View {
        content
            .opacity(up ? 0 : 1)
            .allowsHitTesting(!up)
            .accessibilityHidden(up)
            .animation(.easeOut(duration: 0.15), value: up)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in up = true }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in up = false }
    }
}

struct KeyboardSafe: ViewModifier {
    @State private var lift: CGFloat = 0
    @State private var probe = ProbeBox()

    /// room between the field's text and the keyboard: the text box drawn
    /// around a field (padding + border) reaches ~14pt below its text
    static let GAP: CGFloat = 26

    func body(content: Content) -> some View {
        content
            .background(KeyboardProbe(box: probe).frame(width: 0, height: 0).allowsHitTesting(false))
            .offset(y: -lift)
            .animation(.easeOut(duration: 0.22), value: lift)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { n in
                check(n)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidChangeFrameNotification)) { n in
                check(n)
            }
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { _ in
                recheckSoon()
            }
            .onReceive(NotificationCenter.default.publisher(for: UITextView.textDidBeginEditingNotification)) { _ in
                recheckSoon()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                lift = 0
                probe.keyboardTop = nil
            }
    }

    private func check(_ n: Notification) {
        guard let end = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let screenH = probe.view?.window?.bounds.height ?? 10_000
        /* the keyboard is gone (or floating off the bottom) */
        if end.minY >= screenH - 1 { lift = 0; probe.keyboardTop = nil; return }
        probe.keyboardTop = end.minY
        recheckSoon()
    }

    /// after SwiftUI's own keyboard layout has settled
    private func recheckSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { measure() }
    }

    private func measure(scrolled: Bool = false) {
        let fr = UIResponder.riloCurrentFirstResponder as? UIView
        guard let top = probe.keyboardTop, let host = probe.hostView,
              let field = fr,
              field.isDescendant(of: host), let window = field.window else { return }
        /* where the field is laid out (SwiftUI's .offset only moves the
           drawing, not the UIKit frame, so this never includes our lift) */
        let frame = field.convert(field.bounds, to: window)
        let over = frame.maxY + Self.GAP - top
        /* 1. in a scroll view: scroll it into view first (no lift needed) */
        if over > 0, !scrolled, let scroll = Self.scrollView(around: field, below: host) {
            let inScroll = field.convert(field.bounds, to: scroll)
            let visibleH = top - scroll.convert(scroll.bounds, to: window).minY - Self.GAP
            if visibleH > inScroll.height {
                let targetY = max(0, min(inScroll.maxY + Self.GAP - visibleH,
                                         scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height))
                if targetY > scroll.contentOffset.y {
                    scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: targetY), animated: true)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { measure(scrolled: true) }
                    return
                }
            }
        }
        /* 2. still covered: slide the screen up by the overlap, never more
           than the keyboard and never pushing the field off the top */
        let kbH = window.bounds.height - top
        let next = min(max(0, over), kbH)
        let capped = min(next, max(0, frame.minY - window.safeAreaInsets.top - 8))
        if abs(capped - lift) > 1 { lift = capped }
    }

    static func log(_ s: String) {
        #if DEBUG
        FileHandle.standardError.write(Data("[keyboard] \(s)\n".utf8))
        #endif
    }

    /// the nearest scroll view around the field that scrolls up and down
    static func scrollView(around field: UIView, below host: UIView) -> UIScrollView? {
        var v = field.superview
        while let cur = v, cur !== host {
            if let s = cur as? UIScrollView, !(s is UITextView), s.isScrollEnabled,
               s.contentSize.height > s.bounds.height - 1 || s.alwaysBounceVertical {
                return s
            }
            v = cur.superview
        }
        return nil
    }
}

/// where this modifier lives in UIKit (so it only lifts its own screen)
final class ProbeBox {
    weak var view: UIView?
    var keyboardTop: CGFloat?

    /// the nearest SwiftUI hosting view above the probe: the root, or a sheet
    var hostView: UIView? {
        var v = view?.superview
        var last: UIView? = nil
        while let cur = v {
            if String(describing: type(of: cur)).contains("HostingView") { return cur }
            last = cur
            v = cur.superview
        }
        return last
    }
}

private struct KeyboardProbe: UIViewRepresentable {
    let box: ProbeBox
    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.isUserInteractionEnabled = false
        box.view = v
        return v
    }
    func updateUIView(_ uiView: UIView, context: Context) { box.view = uiView }
}

extension UIResponder {
    private nonisolated(unsafe) static weak var found: UIResponder?

    /// the field being typed in (UIKit's first responder)
    static var riloCurrentFirstResponder: UIResponder? {
        found = nil
        UIApplication.shared.sendAction(#selector(riloFindFirstResponder), to: nil, from: nil, for: nil)
        return found
    }

    @objc private func riloFindFirstResponder() { UIResponder.found = self }
}

#if DEBUG
/// DEBUG `-focusfield N` (+ `-focusdelay S`, default 4): after S seconds,
/// put the cursor in the Nth text field on screen (top to bottom, 0 first)
/// so the keyboard comes up. One switch for every screen's keyboard
/// screenshot, instead of a hook per screen.
enum FocusField {
    @MainActor static func runIfAsked() {
        guard let n = DemoSeed.arg("-focusfield").flatMap(Int.init) else { return }
        let delay = DemoSeed.arg("-focusdelay").flatMap(Double.init) ?? 4
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            var fields: [(UIView, CGFloat)] = []
            func walk(_ v: UIView) {
                if (v is UITextField || v is UITextView) && !v.isHidden && v.alpha > 0.01, let w = v.window,
                   (v as? UITextView)?.isEditable ?? true {
                    fields.append((v, v.convert(v.bounds, to: w).minY))
                }
                v.subviews.forEach(walk)
            }
            windows.forEach(walk)
            let sorted = fields.sorted { $0.1 < $1.1 }.map(\.0)
            FileHandle.standardError.write(Data("[focusfield] \(sorted.count) fields, focusing #\(n)\n".utf8))
            if sorted.indices.contains(n) { sorted[n].becomeFirstResponder() }
            /* -tapoutafter S: S seconds later, the same thing a tap outside does */
            if let s = DemoSeed.arg("-tapoutafter").flatMap(Double.init) {
                DispatchQueue.main.asyncAfter(deadline: .now() + s) {
                    windows.forEach { w in
                        if w.gestureRecognizers?.contains(where: { $0.name == "rilo.tapOutside" }) == true { w.endEditing(true) }
                    }
                    FileHandle.standardError.write(Data("[focusfield] tapped outside\n".utf8))
                }
            }
        }
    }
}
#endif

/// THE "the keyboard can always go away" rule, app-wide: while the keyboard
/// is up, a tap anywhere that isn't a text field closes it (the tap still
/// reaches the button under it), and dragging any scroll view down closes it
/// too (`.scrollDismissesKeyboard(.interactively)` at the root). Installed
/// once from RiloApp.
@MainActor
enum KeyboardDismiss {
    private static var installed = false
    private static let delegate = TapOutsideDelegate()

    static func install() {
        guard !installed else { return }
        installed = true
        NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillShowNotification,
                                               object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { attach() }
        }
    }

    /// the app's windows (never the keyboard's own) get one tap catcher each
    private static func attach() {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        for w in windows where !(w.gestureRecognizers ?? []).contains(where: { $0.name == "rilo.tapOutside" }) {
            let tap = UITapGestureRecognizer(target: delegate, action: #selector(TapOutsideDelegate.tapped(_:)))
            tap.name = "rilo.tapOutside"
            tap.cancelsTouchesInView = false
            tap.delegate = delegate
            w.addGestureRecognizer(tap)
        }
    }

    /// close the keyboard (send, done, tapping away)
    static func close() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

private final class TapOutsideDelegate: NSObject, UIGestureRecognizerDelegate {
    @objc func tapped(_ g: UITapGestureRecognizer) { g.view?.endEditing(true) }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        /* taps in a field (moving the cursor, picking a word) keep it open */
        var v = touch.view
        while let cur = v {
            if cur is UITextField || cur is UITextView { return false }
            v = cur.superview
        }
        return true
    }

    func gestureRecognizer(_ g: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}

extension View {
    /// a multi-line field (axis: .vertical) puts a new line on return instead
    /// of submitting, so the keyboard never closes. This makes return send.
    func returnSends(_ text: Binding<String>, _ send: @escaping () -> Void) -> some View {
        onChange(of: text.wrappedValue) { _, v in
            guard v.contains("\n") else { return }
            text.wrappedValue = v.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
            send()
        }
    }
}
