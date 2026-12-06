// ACX Raid Macro for Mac - the "Not working?" window: the common problems, what to check, and one-click fixes.

import AppKit

struct HelpFix {
    let id: String
    let label: String
}

struct HelpTopic {
    let title: String
    let text: String
    let fixes: [HelpFix]
}

enum HelpTopics {
    static let checklist = 0
    static let cards = 1
    static let nextRetry = 2
    static let walking = 3
    static let enemies = 4
    static let chest = 5
    static let noStart = 6
    static let stopsAlone = 7

    static func build(hotkey: String, layout: String, layoutIsUS: Bool) -> [HelpTopic] {
        let n = "\n\n"
        let b = "\u{2022}  "
        let layoutNow = layoutIsUS
            ? "Right now it is " + layout + ", that is fine."
            : "Right now it is " + layout + ": switch it with the input menu in the menu bar."
        let autoAttack = "Auto Attack is ON in the game. Turn it on once every time you join the game (new session)."
        let uiNav = "UI Navigation is ON in the Roblox settings: press Esc in the game, open Settings and switch on \"UI Navigation Toggle\"."
        let key = hotkey + " (on a MacBook: fn + " + hotkey + ")"
        return [
            HelpTopic(title: "Checklist before the first run", text:
                "Check these things once. Almost every problem comes from one of them." + n +
                "1.  ACX Raid Macro is switched on under System Settings > Privacy & Security > Accessibility. After a new version of the app: remove it there and add it again." + n +
                "2.  Auto Sprint is ON in the game's settings. The walking in the macro is timed for sprinting." + n +
                "3.  " + autoAttack + n +
                "4.  " + uiNav + n +
                "5.  The keyboard layout is English (U.S. or ABC) while the macro runs. " + layoutNow + n +
                "6.  Start the raid and wait until you can move in Stage 1. Do not move and do not turn the camera, then press " + key + "." + n +
                "7.  While it runs, keep Roblox the active app and do not touch the keyboard or the mouse.",
                fixes: []),

            HelpTopic(title: "Cards (buffs) are not picked", text:
                "The macro picks the card with the Roblox UI navigation. Check these things:" + n +
                b + uiNav + n +
                b + "The keyboard layout is English (U.S. or ABC). " + layoutNow + n +
                b + "The menu navigation key is right. Press \\ in the game yourself: a selection frame has to appear on a button. " +
                    "If nothing appears, find the key that does it on your keyboard, then set it at Settings > Keys > Menu navigation key > Change." + n +
                b + "The frame appears, but the wrong card or no card is picked: raise \"Pause between menu key presses\".",
                fixes: [HelpFix(id: "menu+0.5", label: "Menu pause: +0.5 seconds")]),

            HelpTopic(title: "Next Stage or Retry is not pressed", text:
                "Most of the time the enemies of the last room, or the boss, are not dead yet when the macro presses the button." + n +
                b + autoAttack + n +
                b + "Next Stage is not pressed: add 5 to 10 seconds to the last room (Room 3, in Marines Room 4)." + n +
                b + "Retry is not pressed: add 5 to 10 seconds to the boss fight." + n +
                b + "The cards are not picked either: open \"Cards (buffs) are not picked\" on the left. It is the same menu key.",
                fixes: [HelpFix(id: "room3+5", label: "Last room: +5 seconds"), HelpFix(id: "boss+5", label: "Boss fight: +5 seconds")]),

            HelpTopic(title: "The character walks the wrong way", text:
                b + "Auto Sprint is ON in the game's settings. Without it every walk is too short." + n +
                b + "It only walks forward and never turns: choose \"Straight to Roblox\" at Settings > Keys > How keys are sent." + n +
                b + "Press " + key + " only when you can move in Stage 1, and do not move or turn the camera before you press it." + n +
                b + "Do not touch the keyboard or the mouse while the macro runs." + n +
                b + "It starts walking while the stage is still loading (slow Mac or internet): raise the loading times.",
                fixes: [HelpFix(id: "direct", label: "Send keys straight to Roblox"), HelpFix(id: "load+2", label: "Loading times: +2 seconds")]),

            HelpTopic(title: "It walks on before the enemies are dead", text:
                b + autoAttack + n +
                b + "Raise the fight time of that room: Settings > Fight time for each room." + n +
                b + "Or give every room more time with \"Extra seconds added to every fight\".",
                fixes: [HelpFix(id: "extra+5", label: "Every fight: +5 seconds")]),

            HelpTopic(title: "The chest is not opened", text:
                b + "You have no key for the big chest: Settings > Chest > Small chest only." + n +
                b + "The boss is still alive when the macro walks to the chest: add 5 to 10 seconds to the boss fight." + n +
                b + "You changed the interact key in the game: set the same key at Settings > Keys > Chest key.",
                fixes: [HelpFix(id: "smallchest", label: "Use the small chest only"), HelpFix(id: "boss+5", label: "Boss fight: +5 seconds")]),

            HelpTopic(title: "It does not start", text:
                b + "ACX Raid Macro has to be switched on under System Settings > Privacy & Security > Accessibility. After a new version of the app: remove it there, add it again, then quit the app and open it again." + n +
                b + "Roblox has to be the active app. Click into the game first, then press " + key + "." + n +
                b + "The hotkey does nothing: pick another one at Settings > Keys." + n +
                b + "Or click Start in this app. It switches to Roblox and starts after the countdown.",
                fixes: []),

            HelpTopic(title: "It stops by itself", text:
                "The macro stops as soon as Roblox is no longer the active app, so that it never presses keys in another app." + n +
                b + "Do not click on another window while it runs." + n +
                b + "Close apps that open pop-ups or notifications over the game." + n +
                b + "Last resort: switch off \"Stop when Roblox is no longer the active app\" in Settings.",
                fixes: []),
        ]
    }
}

final class HelpWindow: NSObject {
    let win: NSWindow

    var applyFix: ((String) -> String)?
    var buildInfo: (() -> String)?
    var askChanged: ((Bool) -> Void)?

    private let topics: [HelpTopic]
    private let emptyText: String
    private var radios: [NSButton] = []
    private var fixButtons: [NSButton] = []
    private var fixIds: [String] = ["", ""]
    private var textLabel: NSTextField!
    private var resultLabel: NSTextField!
    private var askCheck: NSButton!

    // passive: opened by the app itself after a stop. It then does not take the keyboard away from the game.
    init(topics: [HelpTopic], headline: String, detail: String, warning: String?, topic: Int, passive: Bool, askOnStop: Bool) {
        self.topics = topics
        emptyText = "Pick on the left what goes wrong.\n\n" +
            "For every problem you get the things to check, and for most of them a button that changes the setting for you.\n\n" +
            (passive ? "The macro works and you only stopped it? Then just close this window."
                     : "New here? Open the checklist at the top of the list first.")
        let W: CGFloat = 780
        let top: CGFloat = warning == nil ? 86 : 138
        let bottom = top + 480
        let H = bottom + 56
        win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                       styleMask: [.titled, .closable],
                       backing: .buffered, defer: false)
        super.init()
        win.title = "ACX Raid Macro  -  Not working?"
        win.isReleasedWhenClosed = false
        let root = FlippedView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        win.contentView = root

        label(root, headline, 18, 14, W - 36, 22, size: 16, bold: true)
        label(root, detail, 18, 42, W - 36, 36, size: 12, wrap: true)

        if let w = warning {
            let box = NSBox(frame: NSRect(x: 16, y: 86, width: W - 32, height: 44))
            box.boxType = .custom
            box.titlePosition = .noTitle
            box.borderWidth = 0
            box.cornerRadius = 6
            box.fillColor = NSColor(calibratedRed: 1.0, green: 0.94, blue: 0.78, alpha: 1)
            root.addSubview(box)
            let l = label(root, w, 26, 91, W - 52, 34, size: 12, wrap: true)
            l.textColor = NSColor(calibratedRed: 0.43, green: 0.24, blue: 0.0, alpha: 1)
        }

        // left: the problems
        for (i, t) in topics.enumerated() {
            let r = NSButton(radioButtonWithTitle: t.title, target: self, action: #selector(topicClicked(_:)))
            r.frame = NSRect(x: 18, y: top + 6 + CGFloat(i) * 30, width: 270, height: 20)
            r.tag = i
            root.addSubview(r)
            radios.append(r)
        }

        // right: what to check
        let textFrame = NSRect(x: 300, y: top, width: W - 316, height: bottom - top - 72)
        let box = NSBox(frame: textFrame)
        box.boxType = .custom
        box.titlePosition = .noTitle
        box.borderWidth = 1
        box.borderColor = NSColor.separatorColor
        box.cornerRadius = 6
        box.fillColor = NSColor.textBackgroundColor
        root.addSubview(box)
        textLabel = label(root, "", textFrame.minX + 12, textFrame.minY + 10, textFrame.width - 24, textFrame.height - 20, size: 13, wrap: true)

        for i in 0..<2 {
            let fb = NSButton(title: "", target: self, action: #selector(fixClicked(_:)))
            fb.bezelStyle = .rounded
            fb.frame = NSRect(x: 296 + CGFloat(i) * 236, y: bottom - 64, width: 232, height: 30)
            fb.tag = i
            root.addSubview(fb)
            fixButtons.append(fb)
        }
        resultLabel = label(root, "", 300, bottom - 28, W - 316, 18, size: 12)
        resultLabel.textColor = NSColor.systemGreen
        resultLabel.lineBreakMode = .byTruncatingTail

        // bottom row
        askCheck = NSButton(checkboxWithTitle: "Open this window when the macro is stopped early", target: self, action: #selector(askClicked))
        askCheck.frame = NSRect(x: 18, y: bottom + 18, width: 400, height: 20)
        askCheck.state = askOnStop ? .on : .off
        root.addSubview(askCheck)
        let copy = NSButton(title: "Copy info for Discord", target: self, action: #selector(copyClicked))
        copy.bezelStyle = .rounded
        copy.frame = NSRect(x: 444, y: bottom + 12, width: 186, height: 30)
        root.addSubview(copy)
        let close = NSButton(title: passive ? "It works, close" : "Close", target: self, action: #selector(closeClicked))
        close.bezelStyle = .rounded
        close.frame = NSRect(x: 632, y: bottom + 12, width: 134, height: 30)
        close.keyEquivalent = "\u{1b}"
        root.addSubview(close)

        selectTopic(topic)
    }

    @discardableResult
    private func label(_ parent: NSView, _ text: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                       size: CGFloat, bold: Bool = false, wrap: Bool = false) -> NSTextField {
        let l = wrap ? NSTextField(wrappingLabelWithString: text) : NSTextField(labelWithString: text)
        l.frame = NSRect(x: x, y: y, width: w, height: h)
        l.font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size)
        l.isSelectable = false
        parent.addSubview(l)
        return l
    }

    func show(over parent: NSWindow, passive: Bool) {
        let pf = parent.frame
        let size = win.frame.size
        var origin = NSPoint(x: pf.midX - size.width / 2, y: pf.midY - size.height / 2)
        if let vf = parent.screen?.visibleFrame {
            origin.x = min(max(origin.x, vf.minX), vf.maxX - size.width)
            origin.y = min(max(origin.y, vf.minY), vf.maxY - size.height)
        }
        win.setFrameOrigin(origin)
        win.level = parent.level
        if passive {
            win.orderFrontRegardless()
        } else {
            win.makeKeyAndOrderFront(nil)
        }
    }

    func close() {
        win.close()
    }

    func selectTopic(_ index: Int) {
        for (i, r) in radios.enumerated() { r.state = i == index ? .on : .off }
        resultLabel.stringValue = ""
        if index < 0 || index >= topics.count {
            textLabel.stringValue = emptyText
            for fb in fixButtons { fb.isHidden = true }
            return
        }
        let t = topics[index]
        textLabel.stringValue = t.text
        for (k, fb) in fixButtons.enumerated() {
            if k < t.fixes.count {
                fb.isHidden = false
                fb.title = t.fixes[k].label
                fixIds[k] = t.fixes[k].id
            } else {
                fb.isHidden = true
                fixIds[k] = ""
            }
        }
    }

    // Used by the window pictures of the build check.
    func pressFix(_ k: Int) {
        if k < 0 || k >= fixIds.count || fixIds[k].isEmpty { return }
        resultLabel.stringValue = applyFix?(fixIds[k]) ?? ""
    }

    @objc private func topicClicked(_ sender: NSButton) {
        selectTopic(sender.tag)
    }

    @objc private func fixClicked(_ sender: NSButton) {
        pressFix(sender.tag)
    }

    @objc private func askClicked() {
        askChanged?(askCheck.state == .on)
    }

    @objc private func copyClicked() {
        let text = buildInfo?() ?? ""
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        resultLabel.stringValue = "Copied. Paste it in Discord and write what goes wrong."
    }

    @objc private func closeClicked() {
        win.close()
    }
}
