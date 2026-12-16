import AppKit

struct PointerLevels: Codable, Equatable {
    var tone = Int(PADO_DEFAULT_POINTER_TONE)
    var enabled = true
    var volume = Double(PADO_DEFAULT_SCROLL_PERCENT) / 100
    var pitch = 0.0
}

struct InputSounds: Codable, Equatable {
    var keyboard = true
    var click = PointerLevels(volume: Double(PADO_DEFAULT_CLICK_PERCENT) / 100)
    var scroll = PointerLevels()

    init() {}

    // Previous 1.5 previews stored levels by device. Keep enabled actions and
    // prefer the mouse gain for automatic mode when both devices played them.
    private enum CodingKeys: String, CodingKey { case keyboard, click, scroll }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        keyboard = try values.decode(Bool.self, forKey: .keyboard)
        if values.contains(.click) {
            click = try values.decode(PointerLevels.self, forKey: .click)
            scroll = try values.decode(PointerLevels.self, forKey: .scroll)
            if !(0..<Int(PADO_TONE_COUNT)).contains(click.tone) {
                click.tone = Int(PADO_DEFAULT_POINTER_TONE)
            }
            if !(0..<Int(PADO_TONE_COUNT)).contains(scroll.tone) {
                scroll.tone = Int(PADO_DEFAULT_POINTER_TONE)
            }
            return
        }
        struct Legacy: Decodable {
            struct Levels: Decodable {
                let clicks, scroll: Bool
                let volume: Double
            }
            let device: String
            let mouse, trackpad: Levels
        }
        let old = try Legacy(from: decoder)
        let active =
            old.device == "automatic"
            ? [old.mouse, old.trackpad]
            : [old.device == "mouse" ? old.mouse : old.trackpad]
        click.enabled = active.contains { $0.clicks }
        scroll.enabled = active.contains { $0.scroll }
        click.volume = (active.first { $0.clicks } ?? active[0]).volume
        scroll.volume = (active.first { $0.scroll } ?? active[0]).volume
    }

    func route(_ event: PointerEvent) -> PointerLevels? {
        let levels = event.action == PadoScroll ? scroll : click
        return levels.enabled ? levels : nil
    }

    var pointerMask: NSEvent.EventTypeMask {
        var mask: NSEvent.EventTypeMask = []
        if click.enabled {
            mask.formUnion([.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp])
        }
        if scroll.enabled { mask.insert(.scrollWheel) }
        return mask
    }
}

struct PointerEvent {
    let action: PadoAction
    var right = false
    var distance: Float = 0
    var direction = 1

    static func scroll(
        phase: NSEvent.Phase, momentum: NSEvent.Phase, dx: Double, dy: Double
    ) -> Self? {
        guard momentum.isEmpty, phase.intersection([.ended, .cancelled, .mayBegin]).isEmpty else {
            return nil
        }
        let delta = abs(dx) > abs(dy) ? dx : dy
        guard delta != 0 else { return nil }
        return Self(action: PadoScroll, distance: Float(abs(delta)), direction: delta < 0 ? -1 : 1)
    }

    static func read(_ event: NSEvent) -> Self? {
        switch event.type {
        case .scrollWheel:
            return scroll(
                phase: event.phase, momentum: event.momentumPhase,
                dx: event.scrollingDeltaX, dy: event.scrollingDeltaY)
        case .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp:
            let up = event.type == .leftMouseUp || event.type == .rightMouseUp
            return Self(
                action: up ? PadoRelease : PadoPress,
                right: event.type == .rightMouseDown || event.type == .rightMouseUp)
        default: return nil
        }
    }
}
