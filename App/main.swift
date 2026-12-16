import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
#if DEVELOPMENT
    if LaunchOption.art.isSet {
        try MainActor.assumeIsolated { try exportArt() }
        exit(0)
    }
    if LaunchOption.smoke.isSet {
        try runSmokeTest()
        Task { @MainActor in
            await verifyInputAccess()
            exit(0)
        }
        RunLoop.main.run()
        exit(1)
    }
#endif
let delegate = AppDelegate()
app.delegate = delegate
app.run()
