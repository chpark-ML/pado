import AppKit
import Combine
import ServiceManagement

final class Studio: ObservableObject {
    @Published var prefs: Preferences {
        didSet {
            prefs.save(to: defaults)
            if prefs.enabled != oldValue.enabled || prefs.everywhere != oldValue.everywhere
                || prefs.bluetoothOnly != oldValue.bluetoothOnly
                || prefs.inputs.keyboard != oldValue.inputs.keyboard
                || prefs.inputs.pointerMask != oldValue.inputs.pointerMask
            {
                update()
            }
        }
    }
    @Published var keyboardGlobal = false
    @Published private(set) var pointerGlobal = false
    var global: Bool { keyboardGlobal || pointerGlobal }
    @Published private(set) var waitingForBluetooth = false
    @Published private(set) var output: OutputDevice?
    @Published var playing = false
    @Published var pulse = false
    @Published var problem: String?
    enum Tab { case keyboard, mouse }
    @Published var tab = Tab.keyboard {
        didSet { if oldValue != tab { stopPreview() } }
    }
    enum Page { case instrument, settings, input }
    @Published var page = Page.instrument {
        didSet { if page != .instrument { stopPreview() } }
    }
    @Published private(set) var hasInputAccess = false
    @Published private(set) var resettingAccess = false
    @Published private(set) var accessError: String?
    var previouslyRequested: Bool { defaults.bool(forKey: DefaultsKey.askedForBackground) }
    private let access: InputAccess
    @Published var login = SMAppService.mainApp.status == .enabled
    private var retry: Timer?
    private var outputMonitor: OutputDevice.Monitor?
    private let defaults: UserDefaults
    private let currentOutput: () -> OutputDevice?
    private var audio: Audio?
    private let input = Input()
    private var visible = false
    private var preview: Task<Void, Never>?
    private var pointerPreview: Task<Void, Never>?
    private var tapReturn: DispatchWorkItem?
    private var bounce: DispatchWorkItem?
    var onStatus: (() -> Void)?
    var sound: Preset { prefs.sound }
    var waitingForInput: Bool {
        prefs.enabled && prefs.inputs.keyboard && prefs.everywhere && !keyboardGlobal && !waitingForBluetooth
            && problem == nil
    }

    var waitingForPointer: Bool {
        prefs.enabled && prefs.everywhere && !prefs.inputs.pointerMask.isEmpty && !pointerGlobal
            && !waitingForBluetooth && problem == nil
    }

    #if DEVELOPMENT
        var audioRunning: Bool { audio?.running == true }
    #endif

    init(
        defaults: UserDefaults = .standard,
        access: InputAccess = InputAccess(),
        currentOutput: @escaping () -> OutputDevice? = OutputDevice.current
    ) {
        self.defaults = defaults
        self.access = access
        self.currentOutput = currentOutput
        output = currentOutput()
        prefs = Preferences.load(from: defaults)
        do {
            audio = try Audio(at: Bundle.main.resourceURL!)
            audio?.onChange = { [weak self] in self?.update() }
        } catch {
            problem = "음원을 불러올 수 없습니다."
        }
        input.onKey = { [weak self] code, up in
            guard let self, self.prefs.enabled, self.prefs.inputs.keyboard,
                self.keyboardGlobal || self.visible
            else { return }
            self.hit(code, up)
        }
        input.onPointer = { [weak self] event in
            guard let self, self.pointerGlobal || self.visible, self.prefs.enabled,
                !self.waitingForBluetooth, let route = self.prefs.inputs.route(event)
            else { return }
            self.audio?.pointer(event, levels: route)
        }
        input.listenLocally()
    }

    deinit { retry?.invalidate() }

    // MARK: Audio and input

    func show(_ value: Bool) {
        visible = value
        if !visible {
            if page == .settings { page = .instrument }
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
        let pointerMask: NSEvent.EventTypeMask = prefs.everywhere && canPlay ? prefs.inputs.pointerMask : []
        hasInputAccess = prefs.everywhere && prefs.inputs.keyboard && access.granted()
        let shouldRun = canPlay && (visible || hasInputAccess || !pointerMask.isEmpty)
        if shouldRun {
            do {
                try audio?.start(on: restricted ? output?.id : nil)
                if audio != nil { problem = nil }
            } catch { problem = "오디오 출력을 확인해 주세요." }
        } else if audio?.running == true || waitingForBluetooth {
            audio?.stop()
            if audio != nil { problem = nil }
        }
        let ready = shouldRun && audio?.running == true
        keyboardGlobal = access.setMonitoring(input, ready && hasInputAccess)
        pointerGlobal = access.setPointerMonitoring(input, ready ? pointerMask : [])
        if keyboardGlobal && !previouslyRequested {
            defaults.set(true, forKey: DefaultsKey.askedForBackground)
        }
        if !waitingForInput {
            if page == .input { page = .instrument }
            accessError = nil
        }
        // macOS can grant permission while the popover is closed. Retry until
        // the event tap and audio route are both ready, without prompting again.
        let retryOutput =
            (observeOutput && (output == nil || outputMonitor?.registered != true))
            || (visible && output?.name == nil) || (shouldRun && audio?.running == false)
        let retryInput = waitingForInput && (visible || previouslyRequested || hasInputAccess)
        if retryOutput || retryInput || waitingForPointer {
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

    // MARK: Settings

    func showInputSetup() {
        guard waitingForInput else { return }
        stopPreview()
        page = .input
    }

    func setBackground(_ value: Bool) {
        if value { prefs.enabled = true }
        prefs.everywhere = value
        if value { showInputSetup() }
    }

    func connect() {
        guard waitingForInput, !resettingAccess else { return }
        accessError = nil
        if !access.granted() {
            defaults.set(true, forKey: DefaultsKey.askedForBackground)
            access.request()
        }
        update()
        if waitingForInput && !hasInputAccess && !access.openSettings() {
            accessError = "시스템 설정 → 개인정보 보호 및 보안 → 입력 모니터링에서 ‘\(InputAccess.appName)’ 항목을 켜세요."
        }
    }

    @MainActor func resetInputAccess() async {
        // Recheck after confirmation in case the user just granted access.
        update()
        guard waitingForInput, !hasInputAccess, previouslyRequested, !resettingAccess else { return }
        resettingAccess = true
        accessError = nil
        let success = await access.reset()
        resettingAccess = false
        update()
        guard waitingForInput && !hasInputAccess else { return }
        if success {
            connect()
        } else {
            accessError = "권한을 초기화하지 못했습니다. 입력 모니터링에서 ‘\(InputAccess.appName)’ 항목을 껐다가 다시 켜세요."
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

    // MARK: Playback and previews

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

    func previewPointer(scroll: Bool) {
        guard prefs.enabled, !waitingForBluetooth else { return }
        pointerPreview?.cancel()
        let levels = scroll ? prefs.inputs.scroll : prefs.inputs.click
        let glide = levels.tone == PADO_POP_GLIDE
        pointerPreview = Task { @MainActor [weak self] in
            let steps = scroll ? (glide ? 12 : 4) : 2
            let interval = scroll && glide ? 32 : 90
            for step in 0..<steps {
                guard let self, !Task.isCancelled, self.prefs.enabled, !self.waitingForBluetooth else {
                    return
                }
                let action = scroll ? PadoScroll : (step == 0 ? PadoPress : PadoRelease)
                let distance = 5 + 22 * sin(Float.pi * Float(step) / Float(steps))
                let event = PointerEvent(action: action, distance: distance)
                self.audio?.pointer(event, levels: levels)
                try? await Task.sleep(for: .milliseconds(interval))
            }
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
        pointerPreview?.cancel()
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
