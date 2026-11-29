import SwiftUI

/// An app's icon and name on one line, in its own white pill with Rilo's
/// ink outline: the unlock, open and session screens all use it.
///
/// For a real Screen Time pick only iOS can draw the name (Label(token),
/// via AppName), and on the phone that label grows to fill whatever space
/// it's offered: inside a scroll view it became a giant oval. So every
/// size here is pinned: 56pt tall, a 32pt icon, the name one line in a
/// box that can't grow past the screen's width, and the pill hugs that.
struct AppPill: View {
    let app: String

    static let HEIGHT: CGFloat = 56
    static let ICON: CGFloat = 32

    var body: some View {
        /* Apple's label (a real Screen Time pick) can't tell SwiftUI how
           wide its text is: asked for its natural width it says almost
           nothing, which cut "Instagram" to "Ir". So it gets all the room
           there is (the screen minus margins) and never truncates. A name
           Rilo knows itself hugs its text. */
        let apple = Apps.isHiddenName(app)
        HStack(spacing: 10) {
            AppLogo(label: app, size: Self.ICON, radius: 9)
                .frame(width: Self.ICON, height: Self.ICON)
            if apple {
                AppName(app: app)
                    .font(.fredoka(19, 600))
                    .foregroundStyle(RC.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 26)
            } else {
                AppName(app: app)
                    .font(.fredoka(19, 600))
                    .foregroundStyle(RC.ink)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 20)
        .frame(height: Self.HEIGHT)
        .background(Capsule().fill(Color.white))
        .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
        /* centered, never wider than the screen minus its margins */
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
