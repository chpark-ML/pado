/// A sound preset from the shared table in Core/Presets.c. `id` is the bank index
/// that is saved in preferences.
struct Preset: Identifiable, Hashable {
    let id: Int

    init?(id: Int) {
        guard (0..<Int(PADO_BANK_COUNT)).contains(id) else { return nil }
        self.id = id
    }

    static let all = (0..<Int(PADO_BANK_COUNT)).compactMap(Preset.init(id:))
    static let displayOrder = (0..<UInt32(PADO_BANK_COUNT)).compactMap {
        Preset(id: Int(pado_display_order($0)))
    }
    static let standard = Preset(id: Int(PADO_DEFAULT_PRESET))!

    var entry: PadoPreset { pado_preset(UInt32(id))!.pointee }
    var name: String { String(cString: entry.name) }
    var kind: String { String(cString: entry.kind) }
    var character: String { String(cString: entry.character) }
    var source: String { String(cString: entry.source) }
}
