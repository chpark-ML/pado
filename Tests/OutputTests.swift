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
    studio.prefs.inputs.click.enabled = true
    studio.prefs.inputs.scroll.enabled = true
    studio.previewPointer(scroll: true)
    studio.previewPointer(scroll: false)
    studio.select(.standard)
    precondition(!studio.audioRunning && !studio.playing)
    let saved = try JSONDecoder().decode(
        Preferences.self, from: defaults.data(forKey: DefaultsKey.preferences)!)
    precondition(saved.bluetoothOnly == true && !saved.everywhere)

    route = OutputDevice(id: device.id, transport: kAudioDeviceTransportTypeBluetooth, name: "Headphones")
    studio.update()
    precondition(!studio.waitingForBluetooth && studio.audioRunning)
    studio.select(.standard)
    precondition(studio.playing)
    let before = studio.prefs.inputs
    studio.tab = .mouse
    precondition(!studio.playing && studio.prefs.inputs == before)
    studio.previewPointer(scroll: false)
    precondition(studio.playing)
    studio.previewPointer(scroll: true)
    precondition(studio.playing)
    studio.page = .settings
    precondition(!studio.playing)
    studio.show(false)
    precondition(studio.page == .instrument && studio.tab == .mouse && studio.prefs.inputs == before)
    studio.show(true)
    studio.tab = .keyboard
    studio.select(.standard)
    precondition(studio.playing)
    route = OutputDevice(id: device.id, transport: kAudioDeviceTransportTypeBuiltIn, name: "Mac speakers")
    studio.update()
    precondition(studio.waitingForBluetooth && !studio.audioRunning && !studio.playing)
    precondition(studio.prefs.enabled && !studio.global && studio.output?.name == "Mac speakers")

    route = OutputDevice(id: device.id, transport: kAudioDeviceTransportTypeBluetoothLE, name: "Earbuds")
    studio.update()
    precondition(studio.audioRunning && !studio.waitingForBluetooth && !studio.playing)
    route = OutputDevice(id: device.id, transport: kAudioDeviceTransportTypeUSB, name: "USB DAC")
    studio.update()
    precondition(studio.waitingForBluetooth && !studio.audioRunning)
    studio.prefs.enabled = false
    route = OutputDevice(id: device.id, transport: kAudioDeviceTransportTypeBluetooth, name: "Headphones")
    studio.update()
    precondition(!studio.audioRunning && !studio.prefs.enabled && studio.output?.name == "Headphones")
    route = nil
    studio.prefs.enabled = true
    precondition(studio.waitingForBluetooth && !studio.audioRunning)
    studio.prefs.bluetoothOnly = false
    precondition(studio.audioRunning && !studio.waitingForBluetooth)
    precondition(studio.output == nil)
    route = OutputDevice(id: device.id, transport: kAudioDeviceTransportTypeUSB, name: "External speaker")
    studio.update()
    precondition(studio.output?.name == "External speaker" && studio.audioRunning)
    route = device
    studio.prefs.bluetoothOnly = true
    precondition(studio.audioRunning == device.isBluetooth)
    precondition(studio.output?.name?.isEmpty == false)
    print("Actual default output classified as Bluetooth: \(device.isBluetooth)")
    studio.show(false)
    precondition(!studio.audioRunning)
    print("Bluetooth-only playback, interruption, automatic resume and manual mute passed")
}
