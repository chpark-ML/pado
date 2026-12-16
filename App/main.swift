import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var item: NSStatusItem!
    private let panel = NSPopover()
    private var studio: Studio!
    private var lastStatus = ""
    private var wakeObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        studio = Studio()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        panel.behavior = .transient
        panel.animates = false
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.contentViewController = NSHostingController(rootView: Panel(model: studio))
        panel.contentSize = NSSize(width: 368, height: 628)
        panel.delegate = self
        studio.onStatus = { [weak self] in self?.drawStatus() }
        if CommandLine.arguments.contains("--background") {
            studio.prefs.everywhere = true
            studio.prefs.enabled = true
        }
        studio.update()
        if studio.prefs.everywhere && studio.prefs.enabled && !CGPreflightListenEventAccess()
            && (!UserDefaults.standard.bool(forKey: "askedForBackground")
                || CommandLine.arguments.contains("--background"))
        {
            UserDefaults.standard.set(true, forKey: "askedForBackground")
            CGRequestListenEventAccess()
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.studio.update() }
        if !UserDefaults.standard.bool(forKey: "didShow") || CommandLine.arguments.contains("--show") {
            UserDefaults.standard.set(true, forKey: "didShow")
            DispatchQueue.main.async { [weak self] in self?.show() }
        }
    }

    private func drawStatus() {
        let waiting = studio.waitingForInput
        let name =
            waiting
            ? "exclamationmark.triangle"
            : (studio.prefs.enabled && !studio.waitingForBluetooth ? "keyboard" : "speaker.slash")
        if CommandLine.arguments.contains("--report-status") && lastStatus != name {
            lastStatus = name
            print("Pado active=\(studio.prefs.enabled) global=\(studio.global) waiting=\(waiting)")
            fflush(stdout)
        }
        let icon = NSImage(systemSymbolName: name, accessibilityDescription: "Pado")
        icon?.isTemplate = true
        item.button?.image = icon
        item.button?.toolTip =
            studio.waitingForBluetooth
            ? "Pado · 블루투스 출력 대기 중" : (waiting ? "Pado · 입력 모니터링 권한을 확인하세요" : "Pado · 우클릭으로 타건음 켜기/끄기")
    }
    @objc private func toggle() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            studio.prefs.enabled.toggle()
        } else if panel.isShown {
            panel.performClose(nil)
        } else {
            show()
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if item != nil { show() }
        return true
    }
    func applicationDidBecomeActive(_ notification: Notification) { studio?.update() }
    private func show() {
        guard let button = item.button else { return }
        studio.show(true)
        NSApp.activate(ignoringOtherApps: true)
        panel.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        panel.contentViewController?.view.window?.makeKey()
    }
    func popoverDidClose(_ notification: Notification) { studio.show(false) }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
#if DEVELOPMENT
    if CommandLine.arguments.contains("--art") {
        try MainActor.assumeIsolated { try exportArt() }
        exit(0)
    }
    if CommandLine.arguments.contains("--smoke") {
        precondition(Controls().sound.name == "Hush" && Controls(selection: -1).sound.name == "Hush")
        let legacy = Data(
            """
            {"selection":1,"volume":0.72,"pitch":0,"width":0.46,"release":0.48,
             "enabled":true,"everywhere":false,"modifiers":false,"builtIn":true,"mutedApps":{"test":"Test"}}
            """.utf8)
        let saved = try JSONDecoder().decode(Controls.self, from: legacy)
        precondition(saved.sound.name == "Walnut" && saved.volume == 0.72 && !saved.everywhere)
        let keys = try JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as! [String: Any]
        precondition(keys["modifiers"] == nil && keys["builtIn"] == nil && keys["mutedApps"] == nil)
        precondition(saved.bluetoothOnly == nil)
        print("Hush default and legacy settings passed")
        try verifyBluetoothOutput()
        let engine = try Audio(at: Bundle.main.resourceURL!)
        try engine.verifyOffline()
        try engine.start()
        guard engine.running else { exit(1) }
        print("All banks loaded, AVAudioEngine running")
        engine.stop()
        exit(0)
    }
#endif
let delegate = AppDelegate()
app.delegate = delegate
app.run()
