import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var item: NSStatusItem!
    private let panel = NSPopover()
    private var studio: Studio!
    private var wakeObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        studio = Studio()
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.sendAction(on:[.leftMouseUp,.rightMouseUp])
        panel.behavior = .transient
        panel.animates = false
        panel.appearance = NSAppearance(named:.darkAqua)
        panel.contentViewController = NSHostingController(rootView:Panel(model:studio))
        panel.contentSize = NSSize(width:368,height:548)
        panel.delegate = self
        studio.onStatus = { [weak self] in self?.drawStatus() }
        studio.update()
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName:NSWorkspace.didWakeNotification,object:nil,queue:.main
        ) { [weak self] _ in self?.studio.update() }
        if !UserDefaults.standard.bool(forKey:"didShow") || CommandLine.arguments.contains("--show") {
            UserDefaults.standard.set(true,forKey:"didShow")
            DispatchQueue.main.async { [weak self] in self?.show() }
        }
    }

    private func drawStatus() {
        let name = studio.prefs.enabled && !studio.blocked ? "keyboard" : "speaker.slash"
        let icon = NSImage(systemSymbolName:name,accessibilityDescription:"Pado")
        icon?.isTemplate = true
        item.button?.image = icon
        item.button?.toolTip = "Pado · 우클릭으로 타건음 켜기/끄기"
    }
    @objc private func toggle() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            studio.prefs.enabled.toggle()
        } else if panel.isShown {
            panel.performClose(nil)
        } else { show() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if item != nil { show() }
        return true
    }
    func applicationDidBecomeActive(_ notification: Notification) { studio?.update() }
    private func show() {
        guard let button = item.button else { return }
        studio.show(true)
        NSApp.activate(ignoringOtherApps:true)
        panel.show(relativeTo:button.bounds,of:button,preferredEdge:.minY)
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
