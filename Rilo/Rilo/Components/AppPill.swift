import SwiftUI

/// An app's icon and name on one line, in its own white pill with Rilo's
/// ink outline. For a real Screen Time pick only iOS can draw the name
/// (Label(token), via AppName), so it always sits on its own like this and
/// never inside one of Rilo's sentences.
struct AppPill: View {
    let app: String
    var iconSize: CGFloat = 32

    var body: some View {
        HStack(spacing: 10) {
            AppLogo(label: app, size: iconSize, radius: iconSize * 0.28)
            AppName(app: app)
                .font(.fredoka(19, 600))
                .foregroundStyle(RC.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.vertical, 8)
        .padding(.leading, 10)
        .padding(.trailing, 18)
        .background(Capsule().fill(Color.white))
        .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
        .accessibilityElement(children: .combine)
    }
}
