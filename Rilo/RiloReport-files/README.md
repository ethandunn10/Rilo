# RiloReport (Device Activity Report extension)

Files for the new `RiloReport` target. They are kept out of the app's folders
so the app doesn't compile them until the target exists.

1. Xcode ▸ File ▸ New ▸ Target ▸ **Device Activity Report Extension**.
   Product name `RiloReport`, embed in `Rilo`. Bundle ID `com.ethandunn.Rilo.RiloReport`.
2. Delete the template's .swift files in the new `RiloReport` folder, then drag
   in `RiloReportExtension.swift`, `Fredoka-Bold.ttf`, `Fredoka-SemiBold.ttf`
   from here (target: RiloReport only).
3. RiloReport target ▸ Signing & Capabilities: add **Family Controls** and
   **App Groups** (`group.com.ethandunn.Rilo`), same team as the other targets.
4. General ▸ Minimum Deployments: iOS 27.0 (same as the app). Supported
   destinations: iPhone only.
5. Build and run. Home switches to the total-screen-time card by itself as
   soon as RiloReport.appex is inside Rilo.app (HomeView+Cards).
