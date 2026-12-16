import CoreAudio
import Foundation

enum Output {
    static func read(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
                     _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> UInt32? {
        var property = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: 0)
        var size: UInt32 = 4
        var value: UInt32 = 0
        guard AudioObjectGetPropertyData(object,&property,0,nil,&size,&value) == noErr else { return nil }
        return value
    }

    static var builtIn: AudioDeviceID? {
        var property = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices,
                                                   mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
        var bytes: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system,&property,0,nil,&bytes) == noErr, bytes > 0 else { return nil }
        var devices = [AudioDeviceID](repeating:0,count:Int(bytes)/4)
        let result = devices.withUnsafeMutableBytes { raw in
            AudioObjectGetPropertyData(system,&property,0,nil,&bytes,raw.baseAddress!)
        }
        guard result == noErr else { return nil }
        property.mSelector = kAudioDevicePropertyStreams
        property.mScope = kAudioDevicePropertyScopeOutput
        return devices.first { device in
            read(device,kAudioDevicePropertyTransportType) == kAudioDeviceTransportTypeBuiltIn &&
            AudioObjectGetPropertyDataSize(device,&property,0,nil,&bytes) == noErr && bytes > 0
        }
    }
}
