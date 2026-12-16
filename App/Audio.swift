import AVFoundation
import Foundation

private final class SampleBank {
    let pointer: OpaquePointer
    init(at root: URL) throws {
        guard let p = pado_create() else { throw CocoaError(.fileReadUnknown) }
        pointer = p
        do {
            for preset in Preset.all {
                let data = try Data(contentsOf: root.appendingPathComponent(preset.name + ".bank"))
                let ok = data.withUnsafeBytes { raw in
                    pado_load(p, UInt32(preset.id), raw.bindMemory(to: UInt8.self).baseAddress, raw.count)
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
            let levels = PadoLevels(volume: 0.4, pitch: 0, release: 1, width: 0.8)
            for preset in Preset.all {
                play(preset, key: 0, up: false, levels: levels)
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
            for tone in 0..<Int(PADO_TONE_COUNT) {
                for action in [PadoPress, PadoRelease, PadoScroll] {
                    pado_reset(bank.pointer)
                    pointer(PointerEvent(action: action, distance: 24), levels: PointerLevels(tone: tone))
                    var energy = 0.0
                    for _ in 0..<5 {
                        let status = try engine.renderOffline(1024, to: buffer)
                        precondition(status == .success)
                        for i in 0..<Int(buffer.frameLength) {
                            let value = Double(buffer.floatChannelData![0][i])
                            energy += value * value
                        }
                    }
                    precondition(energy > 0.001)
                }
            }
            print("Offline keyboard and pointer stereo render passed")
        }
    #endif
    func stop() {
        engine.stop()
        pado_reset(bank.pointer)
    }
    private var canPlay: Bool {
        running && (pinnedDevice == nil || pinnedDevice == engine.outputNode.auAudioUnit.deviceID)
    }

    func pointer(_ event: PointerEvent, levels: PointerLevels) {
        guard canPlay else { return }
        pado_pointer(
            bank.pointer, UInt32(levels.tone), event.action, event.right, Float(levels.volume),
            event.distance, DispatchTime.now().uptimeNanoseconds / 1_000_000, Float(levels.pitch))
    }

    func play(_ preset: Preset, key: UInt32, up: Bool, levels: PadoLevels) {
        guard canPlay else { return }
        pado_strike(
            bank.pointer, UInt32(preset.id), key, up, levels, Float.random(in: -1...1),
            Float.random(in: 0...1))
    }
}
