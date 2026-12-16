import AppKit

struct PointerLevels: Codable, Equatable {
    var clicks = false
    var scroll = false
    var volume = 0.4
}

struct InputSounds: Codable, Equatable {
    enum Device: String, Codable { case automatic, trackpad, mouse }
    var keyboard = true
    var trackpad = PointerLevels()
    var mouse = PointerLevels()
    var device = Device.automatic

    func route(_ event: PointerEvent) -> (trackpad: Bool, volume: Double)? {
        let pad = device == .automatic ? event.touch : device == .trackpad
        let levels = pad ? trackpad : mouse
        guard event.action == PadoScroll ? levels.scroll : levels.clicks else { return nil }
        return (pad, levels.volume)
    }

    var eventMask: CGEventMask {
        var types: [CGEventType] = keyboard ? [.keyDown, .keyUp, .flagsChanged] : []
        let active = device == .automatic ? [mouse, trackpad] : [device == .mouse ? mouse : trackpad]
        if active.contains(where: { $0.clicks }) {
            types += [.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp]
        }
        if active.contains(where: { $0.scroll }) { types.append(.scrollWheel) }
        return types.reduce(0) { $0 | (1 << $1.rawValue) }
    }
}

// macOS exposes touch and gesture hints, not a reliable physical device ID.
// Drop location, window and other event data before handing off to the mixer.
struct PointerEvent {
    let action: PadoAction
    let touch: Bool
    var right = false
    var distance: Float = 0

    static func scroll(
        phase: NSEvent.Phase, momentum: NSEvent.Phase, precise: Bool,
        dx: Double, dy: Double
    ) -> Self? {
        guard momentum.isEmpty, phase.intersection([.ended, .cancelled, .mayBegin]).isEmpty else {
            return nil
        }
        let delta = max(abs(dx), abs(dy))
        guard delta > 0 else { return nil }
        return Self(action: PadoScroll, touch: precise && !phase.isEmpty, distance: Float(delta))
    }

    static func read(_ event: NSEvent) -> Self? {
        switch event.type {
        case .scrollWheel:
            return scroll(
                phase: event.phase, momentum: event.momentumPhase,
                precise: event.hasPreciseScrollingDeltas,
                dx: event.scrollingDeltaX, dy: event.scrollingDeltaY)
        case .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp:
            let up = event.type == .leftMouseUp || event.type == .rightMouseUp
            return Self(
                action: up ? PadoRelease : PadoPress, touch: event.subtype == .touch,
                right: event.type == .rightMouseDown || event.type == .rightMouseUp)
        default: return nil
        }
    }
}
