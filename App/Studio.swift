import AppKit
import Combine
import ServiceManagement

struct Controls: Codable {
    var selection = Switch.hush.rawValue
    var volume = 0.40
    var pitch = 0.0
    var width = 0.46
    var release = 0.48
    var enabled = true
    var everywhere = true
    var bluetoothOnly: Bool?
    var sound: Switch { Switch(rawValue: selection) ?? .hush }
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
    var sound: Switch { prefs.sound }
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
        let gain = prefs.volume * (up ? prefs.release : 1)
        audio?.play(sound, key: key, up: up, gain: gain, pitch: prefs.pitch, width: prefs.width)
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
        hit(38, false)
        tapReturn?.cancel()
        let release = DispatchWorkItem { [weak self] in self?.hit(38, true) }
        tapReturn = release
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.065, execute: release)
    }

    func select(_ sound: Switch) {
        stopPreview()
        prefs.selection = sound.rawValue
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
            // A short, repeatable pattern makes side-by-side comparisons easy.
            for (key, gap) in [
                (0, 58), (3, 39), (8, 74), (40, 44), (49, 140), (34, 36), (38, 55), (37, 60), (12, 38),
                (36, 200),
            ] {
                guard !Task.isCancelled else { return }
                self?.hit(UInt32(key), false)
                try? await Task.sleep(nanoseconds: 66_000_000)
                guard !Task.isCancelled else { return }
                self?.hit(UInt32(key), true)
                try? await Task.sleep(nanoseconds: UInt64(gap) * 1_000_000)
            }
            if !Task.isCancelled { self?.playing = false }
        }
    }
}
