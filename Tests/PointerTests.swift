import AppKit

func verifyPointerInput() throws {
    var prefs = Preferences()
    let click = PointerEvent(action: PadoPress, touch: false)
    let swipe = PointerEvent.scroll(phase: .changed, momentum: [], precise: true, dx: -18, dy: 0)!
    let wheel = PointerEvent.scroll(phase: [], momentum: [], precise: false, dx: 0, dy: 1)!
    precondition(swipe.touch && swipe.distance == 18 && !wheel.touch)
    precondition(prefs.inputs.route(click) == nil && prefs.inputs.route(swipe) == nil)
    precondition(PointerEvent.scroll(phase: [], momentum: .changed, precise: true, dx: 3, dy: 8) == nil)
    precondition(PointerEvent.scroll(phase: .ended, momentum: [], precise: true, dx: 3, dy: 8) == nil)
    precondition(PointerEvent.scroll(phase: [], momentum: [], precise: false, dx: 0, dy: 0) == nil)
    prefs.inputs.keyboard = false
    precondition(prefs.inputs.eventMask == 0)
    prefs.inputs.trackpad.scroll = true
    precondition(prefs.inputs.eventMask == 1 << CGEventType.scrollWheel.rawValue)
    prefs.inputs.mouse.clicks = true
    prefs.inputs.mouse.volume = 0.63
    precondition(prefs.inputs.route(click)?.volume == 0.63 && prefs.inputs.route(wheel) == nil)
    precondition(prefs.inputs.route(swipe)?.trackpad == true)
    precondition(prefs.inputs.eventMask & (1 << CGEventType.mouseMoved.rawValue) == 0)
    precondition(prefs.inputs.eventMask & (1 << CGEventType.keyDown.rawValue) == 0)
    for type in [CGEventType.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp] {
        let right = type == .rightMouseDown || type == .rightMouseUp
        let up = type == .rightMouseUp || type == .leftMouseUp
        let cg = CGEvent(
            mouseEventSource: nil, mouseType: type, mouseCursorPosition: .zero,
            mouseButton: right ? .right : .left)!
        let event = PointerEvent.read(NSEvent(cgEvent: cg)!)!
        precondition(event.right == right && event.action == (up ? PadoRelease : PadoPress))
        precondition(prefs.inputs.eventMask & (1 << type.rawValue) != 0)
    }
    prefs.inputs.device = .trackpad
    precondition(prefs.inputs.route(wheel)?.trackpad == true && prefs.inputs.route(click) == nil)
    prefs.inputs.device = .mouse
    precondition(prefs.inputs.route(swipe) == nil)
    let saved = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(prefs))
    precondition(saved.inputs == prefs.inputs)
    prefs.resetLevels()
    precondition(prefs.inputs == InputSounds())
    print("Pointer routing, local events, momentum suppression and settings passed")
}
