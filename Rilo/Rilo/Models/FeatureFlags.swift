import Foundation

/// The tester switches. They only exist in DEBUG builds (Xcode's Run button
/// onto a simulator or your own phone). A RELEASE build (Archive, so every
/// TestFlight and App Store build) has none of them: Pro needs a real
/// purchase, skins unlock by level, and there's no demo panel and no demo
/// buttons. So there's nothing to remember to flip before shipping.
///
/// Everything reads them through `AppState.hasPro` (Pro features),
/// `Levels.UNLOCK_ALL` (skins) and `AppState.showDemoPanel`, never directly
/// from a screen.
nonisolated enum FeatureFlags {
    /// THE Screen Time switch.
    ///
    /// true  → real blocking with Apple's Screen Time: Apple's permission
    ///         prompt, Apple's app picker, real shields, real timers. Only
    ///         works on a real iPhone. ALWAYS true in Release (TestFlight +
    ///         App Store), and the default in Debug.
    /// false → pretend blocking, like the web demo: Rilo's own app list and
    ///         his own drawn shield. Works on the simulator. DEBUG only, via
    ///         the demo panel's "demo screen time" toggle or `-demoscreentime`.
    #if DEBUG
    static let REAL_SCREEN_TIME: Bool = !DEMO_SCREEN_TIME

    /// DEBUG only, and only for automated tests and screenshots: the
    /// `-demoscreentime` launch argument. There is no button or saved
    /// switch for it any more, so no one using the app can land in it.
    static let DEMO_SCREEN_TIME: Bool = ProcessInfo.processInfo.arguments.contains("-demoscreentime")
    #else
    static let REAL_SCREEN_TIME = true
    #endif

    /// THE payments switch, for every build (Debug, TestFlight, App Store).
    ///
    /// false → v1: Rilo is free with no payments at all. Everyone counts as
    ///         Pro everywhere (`AppState.hasPro`), the paywall never shows,
    ///         no Pro badges, locks or prices, and StoreKit is never asked
    ///         for products or purchases. Skins still unlock by level.
    /// true  → Rilo Pro is on sale: the paywall, the Pro gates and StoreKit
    ///         all come back exactly as they were. Nothing else to change.
    ///
    /// When Pro launches, early users keep everything free (APP_STORE.md).
    static let PAYMENTS = false

    /// Buddy mode (invite codes, friends see mood + streak). Not in v1: it
    /// has no server yet, so the friends would be fake. false → the You-tab
    /// row, the buddies screen, its tour step and the paywall perk are gone.
    static let BUDDIES = false

    /// The weekly step-down. OFF (THE PLAN RULES, Nov 29): the plan goes
    /// straight to the goal from day 1, nothing tightens by itself.
    static let STEP_DOWN = false

    #if DEBUG
    /// DEBUG only. true → every Pro feature, skin and theme is open for
    /// everyone, and the trial button lets you in even with no App Store
    /// products. false → real gating, like Release.
    static let TESTERS_UNLOCK_ALL = false

    /// What the app reads. `-gated` turns the real locks back on for one
    /// launch (to see or screenshot the free tier without editing the line
    /// above).
    static let UNLOCK_ALL: Bool =
        ProcessInfo.processInfo.arguments.contains("-gated") ? false : TESTERS_UNLOCK_ALL

    #else
    /// RELEASE (TestFlight + App Store): real gating. Fixed.
    static let UNLOCK_ALL = false
    #endif
}
