import AVFoundation
import Foundation

enum Switch: Int, CaseIterable, Identifiable {
    case pebble, walnut, linen, glacier, velvet, bubble, hush, coral
    static let displayOrder: [Switch] = [.walnut, .velvet, .bubble, .hush, .pebble, .linen, .coral, .glacier]
    var character: String {
        ["Thocky", "Thocky", "Poppy", "Clicky", "Creamy", "Poppy", "Silent", "Clacky"][rawValue]
    }
    var id: Int { rawValue }
    var name: String {
        ["Pebble", "Walnut", "Linen", "Glacier", "Velvet", "Bubble", "Hush", "Coral"][rawValue]
    }
    var source: String {
        [
            "Topre Hybrid", "MX Black PBT", "MX Brown PBT", "MX Blue ABS", "MX Red ABS", "MX Black ABS",
            "MX Red 필터", "MX Brown ABS",
        ][rawValue]
    }
    var type: String { ["무접점", "리니어", "택타일", "클릭키", "리니어", "리니어", "리니어", "택타일"][rawValue] }
    var tuning: Float { [0.96, 0.89, 1.02, 1.0, 0.92, 1.05, 0.92, 1.09][rawValue] }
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
                    pado_load(
                        p, UInt32(sound.rawValue), raw.bindMemory(to: UInt8.self).baseAddress, raw.count)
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
    private var engine = AVAudioEngine()
    private var pinnedDevice: AudioDeviceID?
    private let bank: SampleBank
    private let source: AVAudioSourceNode
    private let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
    var running: Bool { engine.isRunning }

    init(at root: URL) throws {
        let samples = try SampleBank(at: root)
        bank = samples
        // The source retains the bank for the entire lifetime of the render block.
        source = AVAudioSourceNode(format: format) { [samples] _, _, count, list in
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            guard buffers.count == 2, let l = buffers[0].mData, let r = buffers[1].mData
            else { return kAudio_ParamError }
            pado_render(
                samples.pointer, l.assumingMemoryBound(to: Float.self),
                r.assumingMemoryBound(to: Float.self), count)
            return noErr
        }
        connect()
    }
    private func connect() {
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        NotificationCenter.default.addObserver(
            self, selector: #selector(changed),
            name: .AVAudioEngineConfigurationChange, object: engine)
    }
    var onChange: (() -> Void)?
    @objc private func changed() {
        DispatchQueue.main.async { [weak self] in self?.onChange?() }
    }
    func start(on device: AudioDeviceID? = nil) throws {
        // Pin the output before starting so a default-device change cannot
        // redirect playing notes to the speakers while the main queue catches up.
        if let device {
            let unit = engine.outputNode.auAudioUnit
            if pinnedDevice != device || unit.deviceID != device {
                stop()
                try unit.setDeviceID(device)
                pinnedDevice = device
            }
        } else if pinnedDevice != nil {
            // A fresh output unit follows the system default again.
            stop()
            NotificationCenter.default.removeObserver(
                self, name: .AVAudioEngineConfigurationChange, object: engine)
            engine.detach(source)
            engine = AVAudioEngine()
            pinnedDevice = nil
            connect()
        }
        if !engine.isRunning {
            engine.prepare()
            try engine.start()
        }
    }
    #if DEVELOPMENT
        // Render the real AVAudioSourceNode graph without playing anything out loud.
        func verifyOffline() throws {
            try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 1024)
            defer {
                stop()
                engine.disableManualRenderingMode()
            }
            try start()
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1024)!
            for sound in Switch.allCases {
                play(sound, key: 0, up: false, gain: 0.4, pitch: 0, width: 0.8)
                var energy = [Double](repeating: 0, count: 2)
                for _ in 0..<8 {
                    let status = try engine.renderOffline(1024, to: buffer)
                    precondition(status == .success)
                    for channel in 0..<2 {
                        for i in 0..<Int(buffer.frameLength) {
                            let value = Double(buffer.floatChannelData![channel][i])
                            energy[channel] += value * value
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
        guard running, pinnedDevice == nil || pinnedDevice == engine.outputNode.auAudioUnit.deviceID else {
            return
        }
        let jitter = Float.random(in: -0.019...0.019)
        let rate = sound.tuning * Float(pow(2, pitch / 12)) * (1 + jitter)
        let level = Float(gain) * Float.random(in: 0.90...1.0)
        pado_note(bank.pointer, UInt32(sound.rawValue), key, up, rate, level, Float(width))
    }
}
