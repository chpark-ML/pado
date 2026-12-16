import AppKit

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
    var pointerMask: NSEvent.EventTypeMask = []
    var pointerAvailable = true
    weak var monitoredInput: Input?
    let access = InputAccess(
        granted: { granted },
        setMonitoring: { _, enabled in enabled && tapAvailable },
        setPointerMonitoring: { input, mask in
            monitoredInput = input
            pointerMask = mask
            return !mask.isEmpty && pointerAvailable
        },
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
    // A closed panel and a pending keyboard grant must not stop pointer sounds.
    model.show(false)
    precondition(model.pointerGlobal && !model.keyboardGlobal && model.waitingForInput && model.audioRunning)
    precondition(pointerMask.contains(.rightMouseUp) && pointerMask.contains(.scrollWheel))
    precondition(!pointerMask.contains(.keyDown) && requests == 0)
    pointerAvailable = false
    model.update()
    precondition(model.waitingForPointer && !model.pointerGlobal)
    pointerAvailable = true
    model.update()
    precondition(!model.waitingForPointer && model.pointerGlobal)
    model.setBackground(false)
    precondition(pointerMask.isEmpty && !model.pointerGlobal && !model.audioRunning)
    model.prefs.inputs.click.enabled = false
    model.prefs.inputs.scroll.enabled = false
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
    model.tab = .mouse
    model.show(true)
    model.prefs.inputs.click.volume = 0
    model.prefs.inputs.scroll.volume = 0
    model.prefs.inputs.click.enabled = true
    model.prefs.inputs.scroll.enabled = true
    monitoredInput?.onPointer?(PointerEvent(action: PadoPress, right: true))
    precondition(model.pressedRight == true)
    monitoredInput?.onPointer?(PointerEvent(action: PadoRelease, right: true))
    precondition(model.pressedRight == nil)
    monitoredInput?.onPointer?(PointerEvent(action: PadoScroll, distance: 4, direction: -1))
    precondition(model.wheelTick == -1)
    model.previewPointer(scroll: true)
    for _ in 0..<20 where model.wheelTick == -1 {
        try? await Task.sleep(nanoseconds: 5_000_000)
    }
    precondition(model.wheelTick >= 0 && model.playing)
    model.show(false)
    precondition(!model.playing)
    model.prefs.inputs.click.enabled = false
    model.prefs.inputs.scroll.enabled = false
    model.prefs.inputs.keyboard = false
    precondition(!model.global && !model.waitingForInput)
    model.prefs.inputs.scroll.enabled = true
    precondition(model.pointerGlobal && !model.keyboardGlobal && !model.waitingForInput)
    precondition(requests == 2 && resets == 2)
    model.prefs.inputs.keyboard = true
    precondition(model.keyboardGlobal && model.pointerGlobal)
    model.prefs.inputs.scroll.enabled = false
    precondition(model.keyboardGlobal && !model.pointerGlobal && pointerMask.isEmpty)
    model.prefs.enabled = false
    model.showInputSetup()
    precondition(!model.global && model.page == .instrument && !model.waitingForInput)
    print("Input setup, opt-out, scoped recovery, grant race and background reconnect passed")
}
