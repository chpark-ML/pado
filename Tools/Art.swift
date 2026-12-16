import AppKit
import SwiftUI

@MainActor func exportArt() throws {
    let output = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(".build")
    let renderer = ImageRenderer(content:IconArt())
    let icon = NSBitmapImageRep(cgImage:renderer.cgImage!)
    try icon.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent("Icon.png"))
    let model = Studio()
    let view = NSHostingView(rootView:Panel(model:model))
    view.appearance = NSAppearance(named:.darkAqua)
    let rect = NSRect(x:0,y:0,width:368,height:548)
    let window = NSWindow(contentRect:rect, styleMask:.borderless, backing:.buffered, defer:false)
    window.contentView = view
    for mode in ["Preview","Settings"] {
        model.settings = mode == "Settings"
        RunLoop.current.run(until:Date().addingTimeInterval(0.15))
        view.layoutSubtreeIfNeeded()
        let image = view.bitmapImageRepForCachingDisplay(in:rect)!
        view.cacheDisplay(in:rect,to:image)
        try image.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(mode + ".png"))
    }
}
