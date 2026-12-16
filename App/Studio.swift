import AppKit
import Combine
import ServiceManagement

struct Controls: Codable {
    var selection = Switch.walnut.rawValue
    var volume = 0.40
    var pitch = 0.0
    var width = 0.46
    var release = 0.48
    var modifiers = true
    var enabled = true
    var everywhere = true
    var builtIn: Bool?
    var mutedApps: [String:String]?
    var sound: Switch { Switch(rawValue: selection) ?? .walnut }
}

final class Studio: ObservableObject {
    @Published var prefs: Controls {
        didSet {
            if let data = try? JSONEncoder().encode(prefs) {
                UserDefaults.standard.set(data, forKey: "controls.v1")
            }
            if prefs.enabled != oldValue.enabled || prefs.everywhere != oldValue.everywhere ||
                prefs.mutedApps != oldValue.mutedApps {
                update()
            }
        }
    }
    @Published var global = false
    @Published var playing = false
    @Published var pulse = false
    @Published var problem: String?
    @Published var settings = false
    @Published var login = SMAppService.mainApp.status == .enabled
    @Published var blocked = false
    @Published var appChoices: [String:String] = [:]
    private var retry: Timer?
    private var workspaceObserver: NSObjectProtocol?
    private var audio: Audio?
    private let input = Input()
    private var visible = false
    private var preview: Task<Void, Never>?
    private var tapReturn: DispatchWorkItem?
    private var bounce: DispatchWorkItem?
    var onStatus: (() -> Void)?
    var sound: Switch { prefs.sound }

    init() {
        if let data = UserDefaults.standard.data(forKey: "controls.v1"),
           let saved = try? JSONDecoder().decode(Controls.self, from: data) {
            prefs = saved
        } else { prefs = Controls() }
        do {
            audio = try Audio(at: Bundle.main.resourceURL!,useBuiltIn:prefs.builtIn == true)
            audio?.onChange = { [weak self] in self?.update() }
        } catch {
            if prefs.builtIn == true {
                prefs.builtIn = false
                audio = try? Audio(at: Bundle.main.resourceURL!)
                audio?.onChange = { [weak self] in self?.update() }
            }
            if audio == nil { problem = "음원을 불러올 수 없습니다." }
        }
        input.onKey = { [weak self] code, up in
            guard let self, self.prefs.enabled, self.global || self.visible else { return }
            if !self.prefs.modifiers && (54...62).contains(code) { return }
            self.hit(code, up)
        }
        input.listenLocally()
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self, self.prefs.everywhere, self.prefs.mutedApps?.isEmpty == false else { return }
            self.update()
        }
    }

    func loadAppChoices() {
        var apps = prefs.mutedApps ?? [:]
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            if let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier,
               let name = app.localizedName { apps[id] = name }
        }
        appChoices = apps
    }

    func muteApp(_ id: String, _ muted: Bool) {
        var apps = prefs.mutedApps ?? [:]
        apps[id] = muted ? appChoices[id] : nil
        prefs.mutedApps = apps
    }

    func show(_ value: Bool) {
        visible = value
        if !visible {
            settings = false
            stopPreview()
        }
        update()
    }

    func update() {
        if !prefs.enabled { stopPreview() }
        input.auditioning = visible && prefs.enabled
        let active = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        blocked = prefs.everywhere && prefs.mutedApps?[active] != nil
        let permitted = prefs.everywhere && !blocked && CGPreflightListenEventAccess()
        let shouldRun = prefs.enabled && (visible || permitted)
        if shouldRun {
            do {
                try audio?.start()
                if audio != nil { problem = nil }
            } catch { problem = "오디오 출력을 확인해 주세요." }
        } else if audio?.running == true {
            audio?.stop()
        }
        input.setGlobal(shouldRun && permitted && audio?.running == true)
        global = input.global
        // macOS can grant permission while the popover is closed. Retry until
        // the event tap and audio route are both ready, without prompting again.
        if prefs.enabled && prefs.everywhere && !blocked && !global {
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
        if !global, let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    func routeToBuiltIn(_ enabled: Bool) {
        stopPreview()
        let previous = audio
        previous?.stop()
        do {
            // Recreate the graph on return to System Default so it tracks
            // future device changes. Never change the system-wide route.
            let next = try Audio(at: Bundle.main.resourceURL!,useBuiltIn:enabled)
            if prefs.enabled { try next.start() }
            next.onChange = { [weak self] in self?.update() }
            previous?.onChange = nil
            audio = next
            prefs.builtIn = enabled
            update()
        } catch {
            update()
            problem = "출력을 변경하지 못했습니다."
        }
    }

    func setLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            login = SMAppService.mainApp.status == .enabled
            if SMAppService.mainApp.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch { problem = "로그인 항목을 변경할 수 없습니다." }
    }

    private func hit(_ key: UInt32, _ up: Bool) {
        guard prefs.enabled else { return }
        let gain = prefs.volume * (up ? prefs.release : 1)
        audio?.play(sound, key: key, up: up, gain: gain, pitch: prefs.pitch, width: prefs.width)
        if visible && !up {
            bounce?.cancel()
            pulse = true
            let reset = DispatchWorkItem { [weak self] in self?.pulse = false }
            bounce = reset
            DispatchQueue.main.asyncAfter(deadline: .now()+0.068, execute: reset)
        }
    }

    func tap() {
        guard prefs.enabled else { return }
        hit(38,false)
        tapReturn?.cancel()
        let release = DispatchWorkItem { [weak self] in self?.hit(38,true) }
        tapReturn = release
        DispatchQueue.main.asyncAfter(deadline: .now()+0.065, execute: release)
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
        if playing { stopPreview(); return }
        prefs.enabled = true
        playing = true
        preview = Task { @MainActor [weak self] in
            // A short, repeatable pattern makes side-by-side comparisons easy.
            for (key,gap) in [(0,58),(3,39),(8,74),(40,44),(49,140),(34,36),(38,55),(37,60),(12,38),(36,200)] {
                guard !Task.isCancelled else { return }
                self?.hit(UInt32(key),false)
                try? await Task.sleep(nanoseconds: 66_000_000)
                guard !Task.isCancelled else { return }
                self?.hit(UInt32(key),true)
                try? await Task.sleep(nanoseconds: UInt64(gap)*1_000_000)
            }
            if !Task.isCancelled { self?.playing = false }
        }
    }
}
