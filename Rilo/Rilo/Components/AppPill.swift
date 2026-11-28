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
    /// the name's box: room for a long name, never the whole screen
    static let NAME_MAX: CGFloat = 220

    var body: some View {
        HStack(spacing: 10) {
            AppLogo(label: app, size: Self.ICON, radius: 9)
                .frame(width: Self.ICON, height: Self.ICON)
            AppName(app: app)
                .font(.fredoka(19, 600))
                .foregroundStyle(RC.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                /* the name's own width, up to NAME_MAX (fixedSize asks for its
                   natural size, the frame caps it), and one line tall */
                .frame(maxWidth: Self.NAME_MAX, alignment: .leading)
                .fixedSize()
                .frame(height: 26)
                .clipped()
        }
        .padding(.leading, 12)
        .padding(.trailing, 20)
        .frame(height: Self.HEIGHT)
        .background(Capsule().fill(Color.white))
        .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
        /* centered, and never wider than the screen minus its margins */
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
