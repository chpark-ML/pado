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
        if LaunchOption.background.isSet {
            studio.prefs.everywhere = true
            studio.prefs.enabled = true
        }
        studio.update()
        if LaunchOption.background.isSet { studio.connect() }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.studio.update() }
        let firstLaunch = !UserDefaults.standard.bool(forKey: DefaultsKey.didShow)
        if firstLaunch || LaunchOption.show.isSet {
            UserDefaults.standard.set(true, forKey: DefaultsKey.didShow)
            if firstLaunch || !studio.pointerGlobal { studio.showInputSetup() }
            DispatchQueue.main.async { [weak self] in self?.show() }
        }
    }

    private func drawStatus() {
        let waiting = studio.waitingForInput
        let name =
            (waiting || studio.problem != nil)
            ? "exclamationmark.triangle"
            : (studio.prefs.enabled && !studio.waitingForBluetooth ? "keyboard" : "speaker.slash")
        let status =
            "Pado active=\(studio.prefs.enabled) global=\(studio.global) waiting=\(waiting) keyboard=\(studio.keyboardGlobal) pointer=\(studio.pointerGlobal)"
        if LaunchOption.reportStatus.isSet && lastStatus != status {
            lastStatus = status
            print(status)
            fflush(stdout)
        }
        let icon = NSImage(systemSymbolName: name, accessibilityDescription: InputAccess.appName)
        icon?.isTemplate = true
        item.button?.image = icon
        let message: String
        if let problem = studio.problem {
            message = problem
        } else if studio.waitingForBluetooth {
            message = "블루투스 출력 대기 중"
        } else if waiting {
            message = studio.hasInputAccess ? "키보드 연결 확인" : "키보드 입력 모니터링 설정"
        } else {
            message = "우클릭으로 전체 소리 켜기/끄기"
        }
        item.button?.toolTip = InputAccess.appName + " · " + message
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

/// Command-line switches used by the installer, tests and development tools.
enum LaunchOption: String {
    case background = "--background"  // turn on background playback and ask for permission
    case show = "--show"  // open the panel at launch, as the installer does
    case reportStatus = "--report-status"  // print status changes for scripted checks
    case art = "--art"  // development builds: render the icon and panel previews
    case smoke = "--smoke"  // development builds: run the smoke test

    var isSet: Bool { CommandLine.arguments.contains(rawValue) }
}
