import Foundation

/// Pro, purchases and the tester switch.
///
/// `isPro` is the saved "they bought it" flag (StoreKit sets it from the
/// entitlement). `hasPro` is what every Pro gate reads: bought, OR the
/// tester switch FeatureFlags.UNLOCK_ALL is on, OR payments are off
/// (FeatureFlags.PAYMENTS = false: v1 is free, so everyone has Pro).
extension AppState {
    /// every Pro gate reads this, never `isPro` directly
    var hasPro: Bool { isPro || FeatureFlags.UNLOCK_ALL || !FeatureFlags.PAYMENTS }

    /// Payments off: the end of onboarding skips the paywall. Same exit as
    /// its "continue": the "ready to get your time back?" step.
    func finishOnboardingFree() {
        track("plan", "let's do it")
        planChoice = "free"
        go(.ready)
    }

    /// "let's go" on the ready step: the plan's shields go up (every picked
    /// app), Rilo's run-up, then the tour on home.
    func readyGo() {
        /* a tap while the ready step is still sliding in would play Rilo's
           run-up over this screen and never reach home: ignore it */
        guard !isSliding, screen == .ready else { return }
        track("onboarding", "ready")
        handoff = true
        go(.home)
        syncScreenTime(force: true)
    }

    /// back from the ready step: the step before it
    func readyBack() {
        /* (already pro: the paywall would offer a trial they have) */
        goTo(FeatureFlags.PAYMENTS && !isPro ? .paywall : .habitsonboard, dir: .back)
    }

    /// StoreKit says whether there's an active Rilo Pro subscription (on
    /// launch, whenever a transaction changes, and when the app comes back
    /// to the front). Pro follows it, both ways.
    func applyEntitlement(_ entitled: Bool) {
        if isPro != entitled { isPro = entitled }
    }

    /// "restore purchases" found their subscription: same exit as the trial
    /// button (Pro on, then onward like Paywall.jsx's onNext)
    func paywallRestored() {
        track("paywall", "restored")
        planChoice = "trial"
        isPro = true
        go(paywallLeaving() ? .ready : paywallNext)
    }
}
