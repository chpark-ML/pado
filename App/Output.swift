import CoreAudio
import Foundation

struct OutputDevice {
    let id: AudioDeviceID
    let transport: UInt32
    let name: String?

    var isBluetooth: Bool {
        transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE
    }

    private static let system = AudioObjectID(kAudioObjectSystemObject)
    private static var defaultOutput: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                   mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
    }

    static func current() -> OutputDevice? {
        var property = defaultOutput
        var size = UInt32(MemoryLayout<UInt32>.size)
        var id = AudioDeviceID(kAudioObjectUnknown)
        guard AudioObjectGetPropertyData(system, &property, 0, nil, &size, &id) == noErr,
              id != kAudioObjectUnknown else { return nil }
        property.mSelector = kAudioDevicePropertyTransportType
        var transport: UInt32 = 0
        guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &transport) == noErr else { return nil }
        return OutputDevice(id: id, transport: transport, name: name(of: id))
    }

    private static func name(of id: AudioDeviceID) -> String? {
        var property = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertyName,
                                                  mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
        var size = UInt32(MemoryLayout<CFString>.size)
        var value: Unmanaged<CFString>?
        guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &value) == noErr,
              let value else { return nil }
        return value.takeRetainedValue() as String
    }

    // The engine may be stopped while muted, so its configuration notifications
    // alone cannot tell us when Bluetooth becomes the default again.
    final class Monitor {
        private let listener: AudioObjectPropertyListenerBlock
        let registered: Bool

        init(onChange: @escaping () -> Void) {
            listener = { _, _ in onChange() }
            var property = defaultOutput
            registered = AudioObjectAddPropertyListenerBlock(system, &property, .main, listener) == noErr
        }

        deinit {
            var property = defaultOutput
            if registered { AudioObjectRemovePropertyListenerBlock(system, &property, .main, listener) }
        }
    }
}
