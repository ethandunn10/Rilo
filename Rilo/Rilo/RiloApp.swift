import SwiftUI

@main
struct RiloApp: App {
    init() {
        RiloFonts.register()
        /* StoreKit: hear Transaction.updates from launch, check entitlements */
        ProStore.shared.start()
        /* before launch finishes, so a tapped reminder that opened the app
           still reaches it */
        RiloNotifications.shared.install()
        /* the keyboard can always go away: tap outside or drag down */
        KeyboardDismiss.install()
        /* the old "demo screen time" switch (the demo button, now gone):
           a phone that had it on goes back to real Screen Time */
        UserDefaults.standard.removeObject(forKey: "rilo.debug.demoScreenTime")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                /* follow the Text Size setting, up to what the layouts survive */
                .dynamicTypeSize(...RiloTextSize.cap)
                .scrollDismissesKeyboard(.interactively)
        }
    }
}
