import Foundation

/// Checks preference compatibility, Bluetooth-only routing and the real audio graph.
/// Development builds only.
func runSmokeTest() throws {
    precondition(Preferences().sound.name == "Hush" && Preferences(selection: -1).sound.name == "Hush")
    let legacy = Data(
        """
        {"selection":1,"volume":0.72,"pitch":0,"width":0.46,"release":0.48,
         "enabled":true,"everywhere":false,"modifiers":false,"builtIn":true,"mutedApps":{"test":"Test"}}
        """.utf8)
    let saved = try JSONDecoder().decode(Preferences.self, from: legacy)
    precondition(saved.sound.name == "Walnut" && saved.volume == 0.72 && !saved.everywhere)
    let keys = try JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as! [String: Any]
    precondition(keys["modifiers"] == nil && keys["builtIn"] == nil && keys["mutedApps"] == nil)
    precondition(saved.bluetoothOnly == nil)
    precondition(
        saved.inputs == InputSounds() && saved.inputs.keyboard && !saved.inputs.mouse.clicks
            && !saved.inputs.mouse.scroll && !saved.inputs.trackpad.clicks && !saved.inputs.trackpad.scroll)
    try verifyPointerInput()
    print("Hush default and legacy settings passed")
    try verifyBluetoothOutput()
    let engine = try Audio(at: Bundle.main.resourceURL!)
    try engine.verifyOffline()
    try engine.start()
    guard engine.running else { exit(1) }
    print("All banks loaded, AVAudioEngine running")
    engine.stop()
}
