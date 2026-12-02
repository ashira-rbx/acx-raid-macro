// ACX Raid Macro for Mac - sending keys and clicks, finding the game window, the global hotkey.

import AppKit
import ApplicationServices
import Carbon.HIToolbox
import CoreGraphics
import Foundation

enum Input {
    // Sends one key down or key up. "code" is a macOS virtual key code (a physical key position).
    static func key(_ code: Int, down: Bool) {
        let src = CGEventSource(stateID: .hidSystemState)
        guard let e = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(code), keyDown: down) else { return }
        e.post(tap: .cghidEventTap)
    }

    static func mouseMove(_ p: CGPoint) {
        let src = CGEventSource(stateID: .hidSystemState)
        guard let e = CGEvent(mouseEventSource: src, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left) else { return }
        e.post(tap: .cghidEventTap)
    }

    static func mouseLeft(_ p: CGPoint, down: Bool) {
        let src = CGEventSource(stateID: .hidSystemState)
        guard let e = CGEvent(mouseEventSource: src, mouseType: down ? .leftMouseDown : .leftMouseUp,
                              mouseCursorPosition: p, mouseButton: .left) else { return }
        e.setIntegerValueField(.mouseEventClickState, value: 1)
        e.post(tap: .cghidEventTap)
    }

    // macOS only lets an app press keys in other apps after the user allowed it under
    // System Settings > Privacy & Security > Accessibility.
    static func trusted(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let opts = [key: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(opts)
    }

    static func frontPid() -> pid_t {
        return NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0
    }

    static func findRoblox() -> NSRunningApplication? {
        let apps = NSWorkspace.shared.runningApplications
        for a in apps where a.bundleIdentifier == "com.roblox.RobloxPlayer" { return a }
        for a in apps {
            let name = (a.localizedName ?? "").lowercased()
            if a.activationPolicy == .regular && (name == "roblox" || name == "robloxplayer") { return a }
        }
        return nil
    }

    static func activate(_ app: NSRunningApplication) {
        app.activate(options: [.activateIgnoringOtherApps])
    }

    private static func isDisplaySized(_ r: CGRect) -> Bool {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var n: UInt32 = 0
        if CGGetActiveDisplayList(16, &ids, &n) != .success { return false }
        for i in 0..<Int(n) {
            let d = CGDisplayBounds(ids[i])
            if abs(r.width - d.width) < 2 && abs(r.height - d.height) < 2 { return true }
        }
        return false
    }

    // The window frame of the app's front window and whether it is full screen, asked through Accessibility.
    private static func axWindow(pid: pid_t) -> (frame: CGRect, fullScreen: Bool)? {
        let app = AXUIElementCreateApplication(pid)
        var ref: CFTypeRef?
        var win: AXUIElement?
        for attr in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            if AXUIElementCopyAttributeValue(app, attr as CFString, &ref) == .success, let r = ref,
               CFGetTypeID(r) == AXUIElementGetTypeID() {
                win = (r as! AXUIElement)
                break
            }
        }
        guard let w = win else { return nil }
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(w, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(w, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let pr = posRef, let sr = sizeRef,
              CFGetTypeID(pr) == AXValueGetTypeID(), CFGetTypeID(sr) == AXValueGetTypeID() else { return nil }
        var pos = CGPoint.zero
        var size = CGSize.zero
        if !AXValueGetValue(pr as! AXValue, .cgPoint, &pos) { return nil }
        if !AXValueGetValue(sr as! AXValue, .cgSize, &size) { return nil }
        if size.width < 100 || size.height < 100 { return nil }
        var fsRef: CFTypeRef?
        var full = false
        if AXUIElementCopyAttributeValue(w, "AXFullScreen" as CFString, &fsRef) == .success, let f = fsRef as? Bool {
            full = f
        }
        return (CGRect(origin: pos, size: size), full)
    }

    // The biggest normal window of the app, from the window list (needs no permission).
    private static func listWindow(pid: pid_t) -> CGRect? {
        let opts: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else { return nil }
        var best: CGRect?
        for w in list {
            guard let owner = w[kCGWindowOwnerPID as String] as? Int, owner == Int(pid) else { continue }
            if let layer = w[kCGWindowLayer as String] as? Int, layer != 0 { continue }
            guard let b = w[kCGWindowBounds as String] as? [String: Any],
                  let r = CGRect(dictionaryRepresentation: b as CFDictionary) else { continue }
            if r.width < 200 || r.height < 150 { continue }
            if best == nil || r.width * r.height > best!.width * best!.height { best = r }
        }
        return best
    }

    static let titleBarHeight: CGFloat = 28

    // The part of the screen the game draws in (screen points, origin top left), used for click positions.
    static func gameArea(pid: pid_t) -> CGRect? {
        var frame: CGRect
        var full: Bool
        if let ax = axWindow(pid: pid) {
            frame = ax.frame
            full = ax.fullScreen || isDisplaySized(ax.frame)
        } else if let r = listWindow(pid: pid) {
            frame = r
            full = isDisplaySized(r)
        } else {
            return nil
        }
        if !full && frame.height > titleBarHeight + 100 {
            frame.origin.y += titleBarHeight
            frame.size.height -= titleBarHeight
        }
        return frame
    }
}

// A global hotkey that works while the game is the active app. Posts a notification when pressed.
final class HotKey {
    static let pressed = Notification.Name("AcxRaidMacroHotKeyPressed")

    private var ref: EventHotKeyRef?
    private var handlerInstalled = false

    func register(keyCode: Int) -> Bool {
        unregister()
        if !handlerInstalled {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { (_, _, _) -> OSStatus in
                NotificationCenter.default.post(name: HotKey.pressed, object: nil)
                return noErr
            }, 1, &spec, nil, nil)
            handlerInstalled = true
        }
        let id = EventHotKeyID(signature: OSType(0x4143_5852), id: 1)
        var r: EventHotKeyRef?
        let status = RegisterEventHotKey(UInt32(keyCode), 0, id, GetApplicationEventTarget(), 0, &r)
        ref = r
        return status == noErr && r != nil
    }

    func unregister() {
        if let r = ref {
            UnregisterEventHotKey(r)
            ref = nil
        }
    }
}
