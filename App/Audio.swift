import AVFoundation
import Foundation

enum Switch: Int, CaseIterable, Identifiable {
    case pebble, walnut, linen, glacier, velvet, bubble, hush, coral
    static let displayOrder: [Switch] = [.walnut,.velvet,.bubble,.hush,.pebble,.linen,.coral,.glacier]
    var character: String { ["Thocky","Thocky","Poppy","Clicky","Creamy","Poppy","Silent","Clacky"][rawValue] }
    var id: Int { rawValue }
    var name: String { ["Pebble", "Walnut", "Linen", "Glacier", "Velvet", "Bubble", "Hush", "Coral"][rawValue] }
    var source: String { ["Topre Hybrid","MX Black PBT","MX Brown PBT","MX Blue ABS","MX Red ABS","MX Black ABS","MX Red 필터","MX Brown ABS"][rawValue] }
    var type: String { ["무접점","리니어","택타일","클릭키","리니어","리니어","리니어","택타일"][rawValue] }
    var tuning: Float { [0.96,0.89,1.02,1.0,0.92,1.05,0.92,1.09][rawValue] }
}

private final class SampleBank {
    let pointer: OpaquePointer
    init(at root: URL) throws {
        guard let p = pado_create() else { throw CocoaError(.fileReadUnknown) }
        pointer = p
        do {
            for sound in Switch.allCases {
                let data = try Data(contentsOf: root.appendingPathComponent(sound.name + ".bank"))
                let ok = data.withUnsafeBytes { raw in
                    pado_load(p, UInt32(sound.rawValue), raw.bindMemory(to: UInt8.self).baseAddress, raw.count)
                }
                guard ok else { throw CocoaError(.fileReadCorruptFile) }
            }
        } catch {
            pado_destroy(p)
            throw error
        }
    }
    deinit { pado_destroy(pointer) }
}

final class Audio {
    private let engine = AVAudioEngine()
    private let bank: SampleBank
    private let source: AVAudioSourceNode
    var running: Bool { engine.isRunning }

    let useBuiltIn: Bool
    init(at root: URL, useBuiltIn: Bool = false) throws {
        self.useBuiltIn = useBuiltIn
        let samples = try SampleBank(at: root)
        bank = samples
        let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
        // The source retains the bank for the entire lifetime of the render block.
        source = AVAudioSourceNode(format: format) { [samples] _, _, count, list in
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            guard buffers.count == 2, let l = buffers[0].mData, let r = buffers[1].mData
            else { return kAudio_ParamError }
            pado_render(samples.pointer, l.assumingMemoryBound(to: Float.self),
                        r.assumingMemoryBound(to: Float.self), count)
            return noErr
        }
        if useBuiltIn {
            guard let id = Output.builtIn else { throw CocoaError(.featureUnsupported) }
            try engine.outputNode.auAudioUnit.setDeviceID(id)
        }
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        NotificationCenter.default.addObserver(self, selector: #selector(changed),
            name: .AVAudioEngineConfigurationChange, object: engine)
    }
    var onChange: (() -> Void)?
    @objc private func changed() {
        DispatchQueue.main.async { [weak self] in self?.onChange?() }
    }
    func start() throws {
        if useBuiltIn {
            guard let id = Output.builtIn else { throw CocoaError(.featureUnsupported) }
            let unit = engine.outputNode.auAudioUnit
            if unit.deviceID != id {
                stop()
                try unit.setDeviceID(id)
            }
        }
        if !engine.isRunning {
            engine.prepare()
            try engine.start()
        }
    }
    #if DEVELOPMENT
    var outputID: AudioDeviceID { engine.outputNode.auAudioUnit.deviceID }
    // Render the real AVAudioSourceNode graph without playing anything out loud.
    func verifyOffline() throws {
        let format = AVAudioFormat(standardFormatWithSampleRate:48000, channels:2)!
        try engine.enableManualRenderingMode(.offline, format:format, maximumFrameCount:1024)
        defer { stop(); engine.disableManualRenderingMode() }
        try start()
        let buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:1024)!
        for sound in Switch.allCases {
            play(sound,key:0,up:false,gain:0.4,pitch:0,width:0.8)
            var energy = [Double](repeating:0, count:2)
            for _ in 0..<8 {
                let status = try engine.renderOffline(1024,to:buffer)
                precondition(status == .success)
                for channel in 0..<2 {
                    for i in 0..<Int(buffer.frameLength) {
                        let value = Double(buffer.floatChannelData![channel][i])
                        energy[channel] += value*value
                    }
                }
            }
            precondition(energy[0] > energy[1] && energy[1] > 0.01)
        }
        print("Offline stereo render passed")
    }
    #endif
    func stop() {
        engine.stop()
        pado_reset(bank.pointer)
    }
    func play(_ sound: Switch, key: UInt32, up: Bool, gain: Double, pitch: Double, width: Double) {
        guard running else { return }
        let jitter = Float.random(in: -0.019...0.019)
        let rate = sound.tuning * Float(pow(2, pitch / 12)) * (1 + jitter)
        let level = Float(gain) * Float.random(in: 0.90...1.0)
        pado_note(bank.pointer, UInt32(sound.rawValue), key, up, rate, level, Float(width))
    }
}
