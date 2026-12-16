import AppKit

func verifyPointerInput() throws {
    var prefs = Preferences()
    let click = PointerEvent(action: PadoPress)
    let swipe = PointerEvent.scroll(phase: .changed, momentum: [], dx: -18, dy: 0)!
    let wheel = PointerEvent.scroll(phase: [], momentum: [], dx: 0, dy: 1)!
    precondition(swipe.distance == 18 && wheel.distance == 1)
    precondition(prefs.inputs.route(click) == nil && prefs.inputs.route(swipe) == nil)
    precondition(PointerEvent.scroll(phase: [], momentum: .changed, dx: 3, dy: 8) == nil)
    precondition(PointerEvent.scroll(phase: .ended, momentum: [], dx: 3, dy: 8) == nil)
    precondition(PointerEvent.scroll(phase: [], momentum: [], dx: 0, dy: 0) == nil)
    prefs.inputs.keyboard = false
    precondition(prefs.inputs.pointerMask.isEmpty)
    prefs.inputs.scroll.enabled = true
    precondition(prefs.inputs.pointerMask == .scrollWheel)
    prefs.inputs.click.enabled = true
    prefs.inputs.click.volume = 0.63
    precondition(
        prefs.inputs.route(click)?.volume == 0.63 && prefs.inputs.route(wheel)?.tone == Int(PADO_WHEEL))
    precondition(prefs.inputs.route(swipe) == prefs.inputs.route(wheel))
    precondition(!prefs.inputs.pointerMask.contains(.mouseMoved))
    precondition(!prefs.inputs.pointerMask.contains(.keyDown))
    for type in [CGEventType.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp] {
        let right = type == .rightMouseDown || type == .rightMouseUp
        let up = type == .rightMouseUp || type == .leftMouseUp
        let cg = CGEvent(
            mouseEventSource: nil, mouseType: type, mouseCursorPosition: .zero,
            mouseButton: right ? .right : .left)!
        let event = PointerEvent.read(NSEvent(cgEvent: cg)!)!
        precondition(event.right == right && event.action == (up ? PadoRelease : PadoPress))
        precondition(prefs.inputs.pointerMask.rawValue & (1 << type.rawValue) != 0)
    }
    let legacy = Data(
        """
        {"device":"automatic","keyboard":false,"mouse":{"clicks":true,"scroll":false,"volume":0.93},
        "trackpad":{"clicks":false,"scroll":true,"volume":0.63}}
        """.utf8)
    let migrated = try JSONDecoder().decode(InputSounds.self, from: legacy)
    precondition(!migrated.keyboard && migrated.click.enabled && migrated.scroll.enabled)
    precondition(migrated.click.volume == 0.93 && migrated.scroll.volume == 0.63)
    precondition(migrated.click.tone == Int(PADO_CLICK) && migrated.scroll.tone == Int(PADO_WHEEL))
    prefs.inputs.scroll.tone = Int(PADO_POP_GLIDE)
    prefs.inputs.scroll.pitch = -2
    precondition(prefs.inputs.route(swipe) == prefs.inputs.route(wheel))
    precondition(prefs.inputs.route(click)?.tone == Int(PADO_CLICK))
    let saved = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(prefs))
    precondition(saved.inputs == prefs.inputs)
    prefs.resetLevels()
    precondition(prefs.inputs == InputSounds())
    print("Pointer routing, local events, momentum suppression and settings passed")
}
