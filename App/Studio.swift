import AppKit
import Combine
import ServiceManagement

struct Controls: Codable {
    var selection = Preset.standard.id
    var volume = pado_default_levels().volume
    var pitch = pado_default_levels().pitch
    var width = pado_default_levels().width
    var release = pado_default_levels().release
    var enabled = true
    var everywhere = true
    var bluetoothOnly: Bool?
    var sound: Preset { Preset(id: selection) ?? .standard }
    var levels: PadoLevels { PadoLevels(volume: volume, pitch: pitch, release: release, width: width) }

    mutating func resetLevels() {
        let standard = pado_default_levels()
        (volume, pitch, release, width) = (standard.volume, standard.pitch, standard.release, standard.width)
    }
}

final class Studio: ObservableObject {
    @Published var prefs: Controls {
        didSet {
            if let data = try? JSONEncoder().encode(prefs) {
                defaults.set(data, forKey: "controls.v1")
            }
            if prefs.enabled != oldValue.enabled || prefs.everywhere != oldValue.everywhere
                || prefs.bluetoothOnly != oldValue.bluetoothOnly
            {
                update()
            }
        }
    }
    @Published var global = false
    @Published private(set) var waitingForBluetooth = false
    @Published private(set) var output: OutputDevice?
    @Published var playing = false
    @Published var pulse = false
    @Published var problem: String?
    @Published var settings = false
    @Published var login = SMAppService.mainApp.status == .enabled
    private var retry: Timer?
    private var outputMonitor: OutputDevice.Monitor?
    private let defaults: UserDefaults
    private let currentOutput: () -> OutputDevice?
    private var audio: Audio?
    private let input = Input()
    private var visible = false
    private var preview: Task<Void, Never>?
    private var tapReturn: DispatchWorkItem?
    private var bounce: DispatchWorkItem?
    var onStatus: (() -> Void)?
    var sound: Preset { prefs.sound }
    var waitingForInput: Bool {
        prefs.enabled && prefs.everywhere && !global && !waitingForBluetooth
    }

    #if DEVELOPMENT
        var audioRunning: Bool { audio?.running == true }
    #endif

    init(
        defaults: UserDefaults = .standard,
        currentOutput: @escaping () -> OutputDevice? = OutputDevice.current
    ) {
        self.defaults = defaults
        self.currentOutput = currentOutput
        output = currentOutput()
        if let data = defaults.data(forKey: "controls.v1"),
            let saved = try? JSONDecoder().decode(Controls.self, from: data)
        {
            prefs = saved
        } else {
            prefs = Controls()
        }
        do {
            audio = try Audio(at: Bundle.main.resourceURL!)
            audio?.onChange = { [weak self] in self?.update() }
        } catch {
            problem = "음원을 불러올 수 없습니다."
        }
        input.onKey = { [weak self] code, up in
            guard let self, self.prefs.enabled, self.global || self.visible else { return }
            self.hit(code, up)
        }
        input.listenLocally()
    }

    deinit { retry?.invalidate() }

    func show(_ value: Bool) {
        visible = value
        if !visible {
            settings = false
            stopPreview()
        }
        update()
    }

    func update() {
        let restricted = prefs.enabled && prefs.bluetoothOnly == true
        let observeOutput = visible || restricted
        if observeOutput && outputMonitor == nil {
            outputMonitor = OutputDevice.Monitor { [weak self] in self?.update() }
        } else if !observeOutput {
            outputMonitor = nil
        }
        if observeOutput { output = currentOutput() }
        waitingForBluetooth = restricted && output?.isBluetooth != true
        let canPlay = prefs.enabled && !waitingForBluetooth
        if !canPlay { stopPreview() }
        // Keep swallowing local letter keys to prevent the system alert while muted.
        input.auditioning = visible && prefs.enabled
        let permitted = prefs.everywhere && CGPreflightListenEventAccess()
        let shouldRun = canPlay && (visible || permitted)
        if shouldRun {
            do {
                try audio?.start(on: restricted ? output?.id : nil)
                if audio != nil { problem = nil }
            } catch { problem = "오디오 출력을 확인해 주세요." }
        } else if audio?.running == true || waitingForBluetooth {
            audio?.stop()
            if audio != nil { problem = nil }
        }
        input.setGlobal(shouldRun && permitted && audio?.running == true)
        global = input.global
        // macOS can grant permission while the popover is closed. Retry until
        // the event tap and audio route are both ready, without prompting again.
        let retryOutput =
            (observeOutput && (output == nil || outputMonitor?.registered != true))
            || (visible && output?.name == nil) || (restricted && shouldRun && audio?.running == false)
        if retryOutput || waitingForInput {
            if retry == nil {
                retry = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
                    self?.update()
                }
                retry?.tolerance = 0.5
            }
        } else {
            retry?.invalidate()
            retry = nil
        }
        onStatus?()
    }

    func connect() {
        prefs.enabled = true
        prefs.everywhere = true
        if !CGPreflightListenEventAccess() {
            CGRequestListenEventAccess()
        }
        update()
        if waitingForInput,
            let url = URL(
                string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
        {
            NSWorkspace.shared.open(url)
        }
    }

    func setLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            login = SMAppService.mainApp.status == .enabled
            if SMAppService.mainApp.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch { problem = "로그인 항목을 변경할 수 없습니다." }
    }

    private func hit(_ key: UInt32, _ up: Bool) {
        guard prefs.enabled, !waitingForBluetooth else { return }
        audio?.play(sound, key: key, up: up, levels: prefs.levels)
        if visible && !up {
            bounce?.cancel()
            pulse = true
            let reset = DispatchWorkItem { [weak self] in self?.pulse = false }
            bounce = reset
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.068, execute: reset)
        }
    }

    func tap() {
        guard prefs.enabled, !waitingForBluetooth else { return }
        let key = UInt32(PADO_PREVIEW_KEY)
        hit(key, false)
        tapReturn?.cancel()
        let release = DispatchWorkItem { [weak self] in self?.hit(key, true) }
        tapReturn = release
        DispatchQueue.main.asyncAfter(
            deadline: .now() + .milliseconds(Int(PADO_KEY_HOLD_MS)), execute: release)
    }

    func select(_ sound: Preset) {
        stopPreview()
        prefs.selection = sound.id
        tap()
    }

    func stopPreview() {
        tapReturn?.cancel()
        preview?.cancel()
        preview = nil
        playing = false
    }

    func demo() {
        if playing {
            stopPreview()
            return
        }
        prefs.enabled = true
        guard !waitingForBluetooth else { return }
        playing = true
        preview = Task { @MainActor [weak self] in
            for index in 0..<UInt32(PADO_DEMO_STEPS) {
                let step = pado_demo_step(index)!.pointee
                guard !Task.isCancelled else { return }
                self?.hit(UInt32(step.key), false)
                try? await Task.sleep(for: .milliseconds(Int(PADO_KEY_HOLD_MS)))
                guard !Task.isCancelled else { return }
                self?.hit(UInt32(step.key), true)
                try? await Task.sleep(for: .milliseconds(Int(step.gap_ms)))
            }
            if !Task.isCancelled { self?.playing = false }
        }
    }
}
