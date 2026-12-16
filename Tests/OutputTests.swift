import CoreAudio
import Foundation

func verifyBluetoothOutput() throws {
    let suite = "local.pado.tests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    // Simulate transport changes on the current device without changing the
    // Mac's default output or sending any notes to the audio thread.
    let device = OutputDevice.current()!
    var route: OutputDevice?
    let studio = Studio(defaults: defaults, currentOutput: { route })
    studio.prefs.bluetoothOnly = true
    precondition(studio.waitingForBluetooth && !studio.waitingForInput)
    studio.prefs.everywhere = false
    studio.show(true)
    precondition(studio.waitingForBluetooth && !studio.audioRunning)
    studio.demo()
    precondition(!studio.playing)
    let saved = try JSONDecoder().decode(Controls.self, from: defaults.data(forKey: "controls.v1")!)
    precondition(saved.bluetoothOnly == true && !saved.everywhere)

    route = OutputDevice(id: device.id, transport: kAudioDeviceTransportTypeBluetooth)
    studio.update()
    precondition(!studio.waitingForBluetooth && studio.audioRunning)
    studio.demo()
    precondition(studio.playing)
    route = OutputDevice(id: device.id, transport: kAudioDeviceTransportTypeBuiltIn)
    studio.update()
    precondition(studio.waitingForBluetooth && !studio.audioRunning && !studio.playing)
    precondition(studio.prefs.enabled && !studio.global)

    route = OutputDevice(id: device.id, transport: kAudioDeviceTransportTypeBluetoothLE)
    studio.update()
    precondition(studio.audioRunning && !studio.waitingForBluetooth && !studio.playing)
    route = OutputDevice(id: device.id, transport: kAudioDeviceTransportTypeUSB)
    studio.update()
    precondition(studio.waitingForBluetooth && !studio.audioRunning)
    studio.prefs.enabled = false
    route = OutputDevice(id: device.id, transport: kAudioDeviceTransportTypeBluetooth)
    studio.update()
    precondition(!studio.audioRunning && !studio.prefs.enabled)
    route = nil
    studio.prefs.enabled = true
    precondition(studio.waitingForBluetooth && !studio.audioRunning)
    studio.prefs.bluetoothOnly = false
    precondition(studio.audioRunning && !studio.waitingForBluetooth)
    route = device
    studio.prefs.bluetoothOnly = true
    precondition(studio.audioRunning == device.isBluetooth)
    print("Actual default output classified as Bluetooth: \(device.isBluetooth)")
    studio.show(false)
    precondition(!studio.audioRunning)
    print("Bluetooth-only playback, interruption, automatic resume and manual mute passed")
}
