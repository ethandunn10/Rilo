import SwiftUI

/// Home's 🌙: one question a day (rotating: "what'd you get into today?",
/// "anything new you want to try?", "what's your goal this week?"). Their
/// answer goes into their hobbies or goals, so Rilo's suggestions come
/// from it. Gone for the day once answered.
struct DailyQuestionPill: View {
    @Environment(AppState.self) private var state
    @State private var open = false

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
        .sheet(isPresented: $open) { DailyQuestionSheet().presentationDetents([.medium]) }
    }
}

struct DailyQuestionSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var answer = ""
    @FocusState private var focused: Bool

    var body: some View {
        let q = state.dailyQuestion
        VStack(spacing: 16) {
            RiloView(skin: state.chosenRilo, mood: "curious", size: 100, talks: false)
            Text(q.q)
                .font(.fredoka(26, 700))
                .foregroundStyle(RC.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            TextField(q.goal ? "e.g. run a mile under 8" : "e.g. skating, guitar", text: $answer)
                .font(.fredoka(18, 600))
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(save)
                .padding(.horizontal, 18)
                .frame(height: 52)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
            PillButton(title: "save", fill: RC.greenDeep, textColor: .white,
                       disabled: answer.trimmingCharacters(in: .whitespaces).isEmpty, action: save)
            Text("it goes into what rilo knows about you. stays on your phone.")
                .font(.fredoka(13, 500))
                .foregroundStyle(RC.ink2)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RC.card.ignoresSafeArea())
        .onAppear { focused = true }
    }

    private func save() {
        guard !answer.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        state.answerDailyQuestion(answer)
        dismiss()
    }
}
