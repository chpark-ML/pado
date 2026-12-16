import AppKit
import CoreAudio
import SwiftUI

@MainActor func exportArt() throws {
    let output = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(
        ".build")
    let renderer = ImageRenderer(content: IconArt())
    let icon = NSBitmapImageRep(cgImage: renderer.cgImage!)
    try icon.representation(using: .png, properties: [:])!.write(
        to: output.appendingPathComponent("Icon.png"))
    // Use a sample route so exported screenshots never include a personal device name.
    let suite = "local.pado.preview." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = Studio(
        defaults: defaults, access: InputAccess(granted: { false }),
        currentOutput: {
            OutputDevice(id: 0, transport: kAudioDeviceTransportTypeBluetooth, name: "AirPods Pro")
        })
    model.keyboardGlobal = true
    model.pointerGlobal = true
    let view = NSHostingView(rootView: Panel(model: model))
    view.appearance = NSAppearance(named: .darkAqua)
    let rect = NSRect(x: 0, y: 0, width: 368, height: 628)
    let window = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = view
    for mode in ["Preview", "Sounds", "Settings", "InputSetup", "Recovery"] {
        if mode == "Settings" { model.page = .settings }
        if mode == "Sounds" { model.tab = .mouse }
        if mode == "InputSetup" {
            model.keyboardGlobal = false
            model.showInputSetup()
        }
        if mode == "Recovery" {
            defaults.set(true, forKey: DefaultsKey.askedForBackground)
            model.page = .input
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        view.layoutSubtreeIfNeeded()
        let image = view.bitmapImageRepForCachingDisplay(in: rect)!
        view.cacheDisplay(in: rect, to: image)
        try image.representation(using: .png, properties: [:])!.write(
            to: output.appendingPathComponent(mode + ".png"))
    }
}
