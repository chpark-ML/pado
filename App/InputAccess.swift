import AppKit

// Only the foreground, user-initiated flow can request or reset access.
// A retry (including one while the panel is closed) only checks the current grant.
struct InputAccess {
    var granted: () -> Bool = { CGPreflightListenEventAccess() }
    var setMonitoring: (Input, Bool) -> Bool = { input, enabled in
        input.setKeyboardMonitoring(enabled)
        return input.keyboardGlobal
    }
    var setPointerMonitoring: (Input, NSEvent.EventTypeMask) -> Bool = { input, mask in
        input.setPointerMonitoring(mask)
    }
    var request: () -> Void = { _ = CGRequestListenEventAccess() }
    var openSettings: () -> Bool = {
        guard
            let url = URL(
                string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
        else { return false }
        return NSWorkspace.shared.open(url)
    }

    static var appName: String {
        #if DEVELOPMENT
            if LaunchOption.art.isSet { return "Pado" }
        #endif
        return Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Pado"
    }

    static func resetArguments(for bundleID: String?) -> [String]? {
        #if DEVELOPMENT
            let expected = "local.pado.keys.dev"
        #elseif SOURCE_BUILD
            let expected = "local.pado.keys.source"
        #else
            let expected = "local.pado.keys"
        #endif
        guard bundleID == expected else { return nil }
        return ["reset", "ListenEvent", expected]
    }

    var reset: () async -> Bool = {
        guard let arguments = resetArguments(for: Bundle.main.bundleIdentifier) else { return false }
        return await withCheckedContinuation { result in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
            process.arguments = arguments
            process.terminationHandler = { task in
                result.resume(returning: task.terminationReason == .exit && task.terminationStatus == 0)
            }
            do { try process.run() } catch { result.resume(returning: false) }
        }
    }
}
