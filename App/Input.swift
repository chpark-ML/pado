import AppKit
import Carbon

// The monitor runs on the main run loop. Never translate key positions into text.
final class Input {
    var onKey: ((UInt32, Bool) -> Void)?
    var onPointer: ((PointerEvent) -> Void)?
    private var pointerMonitor: Any?
    private var pointerMask: NSEvent.EventTypeMask = []
    var auditioning = false
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var local: Any?
    var keyboardGlobal: Bool { tap.map { CFMachPortIsValid($0) && CGEvent.tapIsEnabled(tap: $0) } ?? false }
    private static let masks: [UInt32: UInt64] = [
        59: 1, 56: 2, 60: 4, 55: 8, 54: 16, 58: 32, 61: 64, 62: 8192,
        57: CGEventFlags.maskAlphaShift.rawValue, 63: CGEventFlags.maskSecondaryFn.rawValue,
    ]

    func listenLocally() {
        guard local == nil else { return }
        local = NSEvent.addLocalMonitorForEvents(matching: [
            // Primary clicks operate the panel. Don't layer them over card previews.
            .keyDown, .keyUp, .flagsChanged, .rightMouseDown, .rightMouseUp, .scrollWheel,
        ]) {
            [weak self] event in
            guard let self, NSApp.isActive, self.auditioning else { return event }
            switch event.type {
            case .keyDown, .keyUp, .flagsChanged:
                if !self.keyboardGlobal, let cg = event.cgEvent { self.receive(cg, type: cg.type) }
            default:
                self.receivePointer(event)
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

    // AppKit delivers events from other apps to the global monitor and our
    // own events to the local one. Never subscribe to keys through this path.
    func setPointerMonitoring(_ mask: NSEvent.EventTypeMask) -> Bool {
        if mask == pointerMask, pointerMonitor != nil { return true }
        if let pointerMonitor { NSEvent.removeMonitor(pointerMonitor) }
        pointerMonitor = nil
        pointerMask = mask
        guard !mask.isEmpty else { return false }
        pointerMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            self?.receivePointer(event)
        }
        return pointerMonitor != nil
    }

    private func receivePointer(_ event: NSEvent) {
        guard !IsSecureEventInputEnabled(), let pointer = PointerEvent.read(event) else { return }
        onPointer?(pointer)
    }

    private func receive(_ e: CGEvent, type: CGEventType) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        guard !IsSecureEventInputEnabled() else { return }
        guard e.getIntegerValueField(.keyboardEventAutorepeat) == 0 else { return }
        let code = UInt32(truncatingIfNeeded: e.getIntegerValueField(.keyboardEventKeycode))
        if type == .flagsChanged {
            guard let mask = Self.masks[code] else { return }
            onKey?(code, e.flags.rawValue & mask == 0)
        } else if type == .keyDown || type == .keyUp {
            onKey?(code, type == .keyUp)
        }
    }

    func setKeyboardMonitoring(_ enabled: Bool) {
        if enabled && keyboardGlobal { return }
        if tap != nil {
            if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
            if let tap { CFMachPortInvalidate(tap) }
            source = nil
            tap = nil
        }
        guard enabled, CGPreflightListenEventAccess() else { return }
        let keys: [CGEventType] = [.keyDown, .keyUp, .flagsChanged]
        let keyMask = keys.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard
            let port = CGEvent.tapCreate(
                tap: .cgSessionEventTap, place: .headInsertEventTap,
                options: .listenOnly, eventsOfInterest: keyMask,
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
        setKeyboardMonitoring(false)
        if let pointerMonitor { NSEvent.removeMonitor(pointerMonitor) }
        if let local { NSEvent.removeMonitor(local) }
    }
}
