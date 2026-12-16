import Foundation

@MainActor func verifyInputAccess() async {
    let suite = "local.pado.tests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    precondition(InputAccess.resetArguments(for: nil) == nil)
    precondition(InputAccess.resetArguments(for: "local.pado.keys") == nil)
    precondition(InputAccess.resetArguments(for: "local.pado.keys.source") == nil)
    precondition(InputAccess.resetArguments(for: "another.app") == nil)
    precondition(
        InputAccess.resetArguments(for: Bundle.main.bundleIdentifier) == [
            "reset", "ListenEvent", "local.pado.keys.dev",
        ])

    // Exercise the real panel state and timer without touching privacy settings,
    // opening System Settings or installing an event tap on the test machine.
    var granted = false
    var tapAvailable = false
    var settingsAvailable = false
    var resetWorks = false
    var requests = 0
    var opened = 0
    var resets = 0
    var events: [String] = []
    let access = InputAccess(
        granted: { granted },
        setMonitoring: { _, enabled in enabled && tapAvailable },
        request: {
            events.append("request")
            requests += 1
        },
        openSettings: {
            opened += 1
            return settingsAvailable
        },
        reset: {
            resets += 1
            events.append("start")
            await Task.yield()
            events.append("finish")
            return resetWorks
        }
    )
    let model = Studio(defaults: defaults, access: access)
    model.update()
    model.showInputSetup()
    precondition(model.page == .input && !model.previouslyRequested)
    await model.resetInputAccess()
    precondition(requests == 0 && opened == 0 && resets == 0)
    model.setBackground(false)
    precondition(model.page == .instrument && !model.waitingForInput && !model.prefs.everywhere)
    model.setBackground(true)
    precondition(model.page == .input && requests == 0)

    model.connect()
    precondition(model.previouslyRequested && model.accessError != nil && requests == 1 && opened == 1)
    settingsAvailable = true
    await model.resetInputAccess()
    precondition(resets == 1 && model.accessError != nil && requests == 1 && !model.resettingAccess)
    events.removeAll()
    resetWorks = true
    await model.resetInputAccess()
    precondition(resets == 2 && requests == 2 && opened == 2 && model.accessError == nil)
    precondition(events == ["start", "finish", "request"])

    // A grant that arrived during confirmation must never be reset. A failed
    // event tap is retried without sending the user back to Privacy settings.
    granted = true
    await model.resetInputAccess()
    precondition(resets == 2 && model.hasInputAccess && model.waitingForInput)
    model.connect()
    precondition(opened == 2 && requests == 2)
    model.show(false)
    tapAvailable = true
    for _ in 0..<60 where !model.global {
        try? await Task.sleep(nanoseconds: 100_000_000)
    }
    precondition(model.global && !model.waitingForInput && model.page == .instrument)
    precondition(requests == 2 && resets == 2 && opened == 2)
    model.prefs.inputs.keyboard = false
    precondition(!model.global && !model.waitingForInput)
    model.prefs.inputs.trackpad.scroll = true
    precondition(model.global && requests == 2 && resets == 2)
    model.prefs.enabled = false
    model.showInputSetup()
    precondition(!model.global && model.page == .instrument && !model.waitingForInput)
    print("Input setup, opt-out, scoped recovery, grant race and background reconnect passed")
}
