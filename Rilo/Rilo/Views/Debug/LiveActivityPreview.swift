#if DEBUG
import SwiftUI

/// DEBUG ONLY (`-lapreview`): the Live Activity's layout (RiloWidget/
/// RiloLiveActivity.swift) drawn in the app, for screenshots. This Xcode's
/// simulators run without a window, so iOS's own Lock Screen and Dynamic
/// Island can't be captured; this is the same layout and colors, not the
/// system's rendering. Only the phone proves the real thing.
struct LiveActivityPreview: View {
    private let ink = Color(red: 0x12 / 255, green: 0x30 / 255, blue: 0x1A / 255)
    private let ink2 = Color(red: 0x2C / 255, green: 0x4A / 255, blue: 0x36 / 255)
    private let cream = Color(red: 0xFF / 255, green: 0xFB / 255, blue: 0xF1 / 255)
    private let greenDeep = Color(red: 0x2E / 255, green: 0x8B / 255, blue: 0x3E / 255)
    private let green = Color(red: 0x7E / 255, green: 0xD9 / 255, blue: 0x57 / 255)
    private let end = Date().addingTimeInterval(645)

    var body: some View {
        VStack(spacing: 28) {
            Text("lock screen").font(.caption).foregroundStyle(.white.opacity(0.7))
            HStack(spacing: 14) {
                panda(60)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("youtube").font(.system(size: 16, weight: .semibold, design: .rounded)).foregroundStyle(ink)
                        Text("·").foregroundStyle(ink2)
                        countdown(22, greenDeep)
                    }
                    circles(ink, 11)
                    Text("tap when you're done to relock it.")
                        .font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(ink2)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 14).padding(.horizontal, 16)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(cream))

            Text("dynamic island, expanded").font(.caption).foregroundStyle(.white.opacity(0.7))
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    panda(52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("youtube").font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                        countdown(26, green)
                    }
                    Spacer()
                }
                HStack {
                    circles(.white, 10)
                    Spacer()
                    Text("tap when you're done to relock it.")
                        .font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.8))
                }
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(.black))

            Text("dynamic island, compact").font(.caption).foregroundStyle(.white.opacity(0.7))
            HStack {
                panda(24)
                Spacer()
                Text(timerInterval: Date()...end, countsDown: true)
                    .font(.system(size: 14, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(green).frame(maxWidth: 52)
            }
            .padding(.horizontal, 14).frame(width: 240, height: 36)
            .background(Capsule().fill(.black))
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [Color(red: 0.15, green: 0.2, blue: 0.35), Color(red: 0.35, green: 0.3, blue: 0.45)],
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    private func panda(_ s: CGFloat) -> some View {
        Image(uiImage: UIImage(named: "rilo-shield-original-coach") ?? UIImage())
            .resizable().scaledToFit().frame(width: s, height: s)
    }

    private func countdown(_ size: CGFloat, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(timerInterval: Date()...end, countsDown: true).monospacedDigit().fixedSize()
            Text(" left")
        }
        .font(.system(size: size, weight: .bold, design: .rounded)).foregroundStyle(color)
    }

    private func circles(_ color: Color, _ size: CGFloat) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { i in
                let fill = min(1, max(0, 2.5 - Double(i)))
                ZStack {
                    Circle().strokeBorder(color, lineWidth: 1.5)
                    if fill >= 1 { Circle().fill(color) }
                    else if fill >= 0.5 { Circle().fill(color).mask(HStack(spacing: 0) { Rectangle(); Color.clear }) }
                }
                .frame(width: size, height: size)
            }
            Text("2½ left").font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(color.opacity(0.8))
        }
    }
}
#endif
