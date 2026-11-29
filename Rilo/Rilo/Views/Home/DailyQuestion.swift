import SwiftUI

/// Home's 🌙: opens the check-in (CheckInChatView): a few questions Rilo
/// hasn't asked before. Gone for the day once it's done.
struct DailyQuestionPill: View {
    @Environment(AppState.self) private var state
    @State private var open: Bool = {
        #if DEBUG
        return DemoSeed.flag("-openmoon")
        #else
        return false
        #endif
    }()

    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 6) {
                Text("🌙").font(.system(size: 15))
                Text("check in").font(.fredoka(15, 600)).foregroundStyle(RC.ink)
            }
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(Capsule().fill(Color.white.opacity(0.92)))
            .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
        }
        .buttonStyle(.tap)
        .accessibilityLabel("today's question")
        .sheet(isPresented: $open) { CheckInChatView().keyboardSafe().presentationDetents([.large]) }
    }
}
