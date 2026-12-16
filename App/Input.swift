import AppKit
import Carbon

// The monitor runs on the main run loop. Never translate key positions into text.
final class Input {
    var onKey: ((UInt32, Bool) -> Void)?
    var onPointer: ((PointerEvent) -> Void)?
    var requestedMask = InputSounds().eventMask
    private var installedMask: CGEventMask = 0
    var auditioning = false
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var local: Any?
    var global: Bool { tap.map { CFMachPortIsValid($0) && CGEvent.tapIsEnabled(tap: $0) } ?? false }
    private static let masks: [UInt32: UInt64] = [
        59: 1, 56: 2, 60: 4, 55: 8, 54: 16, 58: 32, 61: 64, 62: 8192,
        57: CGEventFlags.maskAlphaShift.rawValue, 63: CGEventFlags.maskSecondaryFn.rawValue,
    ]

    func listenLocally() {
        guard local == nil else { return }
        local = NSEvent.addLocalMonitorForEvents(matching: [
            .keyDown, .keyUp, .flagsChanged, .leftMouseDown, .leftMouseUp, .rightMouseDown,
            .rightMouseUp, .scrollWheel,
        ]) {
            [weak self] event in
            guard let self, NSApp.isActive, self.auditioning else { return event }
            if !self.global, let cg = event.cgEvent, self.requestedMask & (1 << cg.type.rawValue) != 0 {
                self.receive(cg, type: cg.type)
            }
            // The popover has no text fields. Keep navigation and shortcuts,
            // but avoid the system alert sound when auditioning letter keys.
            if event.type == .keyDown, !event.modifierFlags.contains(.command),
                !event.modifierFlags.contains(.control), event.keyCode < 51,
                ![36, 48, 49].contains(event.keyCode)
            {
                return nil
            }
            return event
        }
    }

    private func receive(_ e: CGEvent, type: CGEventType) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        guard !IsSecureEventInputEnabled() else { return }
        if type != .keyDown && type != .keyUp && type != .flagsChanged {
            if let native = NSEvent(cgEvent: e), let event = PointerEvent.read(native) {
                onPointer?(event)
            }
            return
        }
        guard e.getIntegerValueField(.keyboardEventAutorepeat) == 0 else { return }
        let code = UInt32(truncatingIfNeeded: e.getIntegerValueField(.keyboardEventKeycode))
        if type == .flagsChanged {
            guard let mask = Self.masks[code] else { return }
            onKey?(code, e.flags.rawValue & mask == 0)
        } else if type == .keyDown || type == .keyUp {
            onKey?(code, type == .keyUp)
        }
    }

    func setGlobal(_ enabled: Bool) {
        if enabled && global && installedMask == requestedMask { return }
        if tap != nil {
            if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
            if let tap { CFMachPortInvalidate(tap) }
            source = nil
            tap = nil
        }
        guard enabled, requestedMask != 0, CGPreflightListenEventAccess() else { return }
        installedMask = requestedMask
        guard
            let port = CGEvent.tapCreate(
                tap: .cgSessionEventTap, place: .headInsertEventTap,
                options: .listenOnly, eventsOfInterest: installedMask,
                callback: { _, type, event, context in
                    if let context {
                        Unmanaged<Input>.fromOpaque(context).takeUnretainedValue().receive(event, type: type)
                    }
                    return Unmanaged.passUnretained(event)
                }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return }
        let runSource = CFMachPortCreateRunLoopSource(nil, port, -1)
        tap = port
        source = runSource
        CFRunLoopAddSource(CFRunLoopGetMain(), runSource, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }
    deinit {
        setGlobal(false)
        if let local { NSEvent.removeMonitor(local) }
    }
}
