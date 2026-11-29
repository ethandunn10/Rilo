import SwiftUI

/// You ▸ your apps ▸ "let rilo open them for you". Apple's Screen Time
/// picker gives Rilo a sealed token for each app, never its name, so after
/// the breathing Rilo can't know which app to open. Here they tell it once
/// ("this one is instagram"); from then on Rilo opens it directly
/// (instagram://). Saved on the phone (AppMatch, App Group) only.
struct OpenAppsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var tick = 0

    static var NAMES: [String] {
        let first = AppMatch.KNOWN.map(\.id)
        return first + AppLaunch.SCHEMES.keys.filter { !first.contains($0) && $0 != "twitter" }.sorted()
    }

    var body: some View {
        let _ = tick
        let picks = state.tracked.filter { Apps.isHiddenName($0) && !$0.hasPrefix("cat-") }
        ZStack {
            SkyView(hills: .low).ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("open your apps").font(.fredoka(26, 700)).foregroundStyle(RC.ink)
                        Spacer()
                        Button("done") { dismiss() }.font(.fredoka(17, 600)).foregroundStyle(RC.greenDeep)
                    }
                    Text("apple doesn't tell rilo which app is which. say it once and after the breathing rilo opens the app for you.")
                        .font(.fredoka(14, 500))
                        .foregroundStyle(RC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    if picks.isEmpty {
                        Text("no single apps picked (whole categories can't be opened directly).")
                            .font(.fredoka(15, 600)).foregroundStyle(RC.ink2)
                    }
                    ForEach(picks, id: \.self) { key in
                        HStack(spacing: 10) {
                            AppLogo(label: key, size: 30, radius: 8).frame(width: 30, height: 30)
                            AppName(app: key)
                                .font(.fredoka(17, 600)).foregroundStyle(RC.ink)
                                .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).frame(height: 24)
                            Menu {
                                ForEach(Self.NAMES, id: \.self) { n in
                                    Button(n) { AppMatch.set(n, for: key); tick += 1 }
                                }
                                if AppMatch.all[key] != nil {
                                    Button("forget it", role: .destructive) { AppMatch.set(nil, for: key); tick += 1 }
                                }
                            } label: {
                                Text(AppMatch.all[key] ?? "which app?")
                                    .font(.fredoka(15, 600))
                                    .foregroundStyle(AppMatch.all[key] == nil ? .white : RC.ink)
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 40)
                                    .background(Capsule().fill(AppMatch.all[key] == nil ? RC.greenDeep : .white))
                                    .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
                            }
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white.opacity(0.85)))
                    }
                }
                .padding(20)
            }
        }
    }
}

/// the row on You ▸ your apps
struct OpenAppsRow: View {
    @Environment(AppState.self) private var state
    @State private var open = false

    var body: some View {
        let picks = state.tracked.filter { Apps.isHiddenName($0) && !$0.hasPrefix("cat-") }
        let named = picks.filter { AppMatch.all[$0] != nil }.count
        if !picks.isEmpty {
            Button { open = true } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("let rilo open them for you").font(.fredoka(16, 600)).foregroundStyle(RC.ink)
                        Text(named == picks.count ? "all set: rilo opens them right after the breathing"
                             : "\(picks.count - named) to name, once")
                            .font(.fredoka(13, 500)).foregroundStyle(RC.ink2)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(RC.ink2)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.tap)
            .sheet(isPresented: $open) { OpenAppsView().keyboardSafe() }
        }
    }
}
