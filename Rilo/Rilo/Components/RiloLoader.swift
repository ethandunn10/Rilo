import SwiftUI

/// Rilo's "one sec": Rilo rocking side to side and bobbing, with a bamboo
/// leaf spinning over his head. Used anywhere Rilo waits on something
/// (the screen time card, onboarding's iphone hint). Not a plain spinner.
struct RiloLoader: View {
    var size: CGFloat = 44
    var text: String? = nil
    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: 12) {
            TimelineView(.animation(paused: reduce)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                let rock = sin(t * 4) * 8
                let bob = abs(sin(t * 4)) * -4
                /* the leaf sits INSIDE the loader's own frame (top right,
                   above Rilo's head), so a parent with a tight height
                   never cuts it off */
                ZStack {
                    RiloView(skin: state.chosenRilo, mood: "coach", size: size, motion: .none)
                        .rotationEffect(.degrees(reduce ? 0 : rock), anchor: .bottom)
                        .offset(y: reduce ? 0 : bob)
                        .frame(width: size * 1.3, height: size * 1.4, alignment: .bottom)
                    Image(systemName: "leaf.fill")
                        .font(.system(size: size * 0.3, weight: .bold))
                        .foregroundStyle(RC.greenDeep)
                        .rotationEffect(.degrees(reduce ? 0 : (t * 220).truncatingRemainder(dividingBy: 360)))
                        .frame(width: size * 0.44, height: size * 0.44)
                        .frame(width: size * 1.3, height: size * 1.4, alignment: .topTrailing)
                }
                .frame(width: size * 1.3, height: size * 1.4)
            }
            if let text {
                Text(text)
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text ?? "loading")
    }
}
