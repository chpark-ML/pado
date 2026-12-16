import Foundation

/// User settings, saved as JSON. The property names are the JSON keys: keep them, so settings
/// written by earlier versions (including keys that have since been removed) still decode.
struct Preferences: Codable {
    var selection = Preset.standard.id
    var volume = pado_default_levels().volume
    var pitch = pado_default_levels().pitch
    var width = pado_default_levels().width
    var release = pado_default_levels().release
    var enabled = true
    var everywhere = true
    var bluetoothOnly: Bool?
    var inputSounds: InputSounds?
    var inputs: InputSounds {
        get { inputSounds ?? InputSounds() }
        set { inputSounds = newValue }
    }

    var sound: Preset { Preset(id: selection) ?? .standard }
    var levels: PadoLevels { PadoLevels(volume: volume, pitch: pitch, release: release, width: width) }

    mutating func resetLevels() {
        inputs = InputSounds()
        let standard = pado_default_levels()
        (volume, pitch, release, width) = (standard.volume, standard.pitch, standard.release, standard.width)
    }

    static func load(from defaults: UserDefaults) -> Preferences {
        guard let data = defaults.data(forKey: DefaultsKey.preferences),
            let saved = try? JSONDecoder().decode(Preferences.self, from: data)
        else { return Preferences() }
        return saved
    }

    func save(to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: DefaultsKey.preferences)
        }
    }
}

/// UserDefaults keys already stored on users' Macs. Never rename them.
enum DefaultsKey {
    static let preferences = "controls.v1"
    static let askedForBackground = "askedForBackground"
    static let didShow = "didShow"
}
