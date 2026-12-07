// ACX Raid Macro for Mac - the window.

import AppKit

final class FlippedView: NSView {
    override var isFlipped: Bool { return true }
}

enum AppMode {
    case normal
    case snapshot(String)   // draw every tab into PNG files in this folder, then quit (used by the build check)
    case inputTest          // press keys into our own window and check they arrive (used by the build check)
}

final class MacroApp: NSObject, NSApplicationDelegate, NSWindowDelegate, NSTextFieldDelegate {
    static let appTitle = "ACX Raid Macro"
    static let versionText = "version 1.9 for Mac"

    var mode = AppMode.normal

    var profile = Profile.builtIn()
    var profilePath: String?
    let runner = Runner()
    let hotKey = HotKey()

    var window: NSWindow!
    var tabs: NSTabView!
    var profileLabel: NSTextField!
    var raidPopup: NSPopUpButton!
    var room4Views: [NSView] = []   // the fourth column of fight times, shown for raids with four rooms
    var startButton: NSButton!
    var statusLabel: NSTextField!
    var summaryLabel: NSTextField!
    var navKeyLabel: NSTextField!
    var chestKeyLabel: NSTextField!
    var hotkeyPopup: NSPopUpButton!
    var keyModePopup: NSPopUpButton!
    var chestBig: NSButton!
    var chestSmall: NSButton!
    var guardCheck: NSButton!
    var topCheck: NSButton!
    var stepsView: NSTextView!
    var sectionPopup: NSPopUpButton!
    var logView: NSTextView!
    var numFields: [(String, NSTextField)] = []

    var appliedStepsText = ""
    var capturing: String?
    var lastMessage = ""
    var startupNote = ""
    var wasRunning = false
    var timer: Timer?

    // the "Not working?" window
    var helpWindow: HelpWindow?
    var lastRunWasTest = false
    var lastRunInfo = "no run yet."
    var keyMonitor: Any?

    // input test
    var testEvents: [String] = []
    var testClicks: [String] = []
    var testStarted = false
    var testDone = false
    var testDirect = false
    var testBadFlags = false

    var isSpecialMode: Bool {
        if case .normal = mode { return false }
        return true
    }

    // ------------------------------------------------------------------ start up

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        if !isSpecialMode { loadStartupProfile() }
        buildWindow()
        refreshAll()

        NotificationCenter.default.addObserver(self, selector: #selector(hotkeyFired), name: HotKey.pressed, object: nil)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] ev in
            guard let me = self else { return ev }
            return me.handleKeyDown(ev)
        }
        timer = Timer.scheduledTimer(timeInterval: 0.1, target: self, selector: #selector(tick), userInfo: nil, repeats: true)

        switch mode {
        case .snapshot(let dir):
            window.orderFront(nil)
            renderSnapshots(dir)
            exit(0)
        case .inputTest:
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            beginInputTest()
        case .normal:
            registerHotkey()
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            addLog(MacroApp.appTitle + " - " + MacroApp.versionText + ". Made by Ashira RBX.")
            if !startupNote.isEmpty { addLog(startupNote) }
            if Input.trusted(prompt: true) {
                lastMessage = "Ready. Go into the raid and press " + profile.get("hotkey") + " to start."
            } else {
                lastMessage = "First allow this app under System Settings > Privacy & Security > Accessibility. Then quit the app and open it again."
                addLog("This app is not allowed to press keys yet. Open System Settings > Privacy & Security > Accessibility and switch on ACX Raid Macro, then quit the app and open it again.")
            }
            if !pref("intro_seen", false) {
                UserDefaults.standard.set(true, forKey: "intro_seen")
                showHelp(topic: HelpTopics.checklist, mode: 2, reason: nil)
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        runner.stop()
        var n = 0
        while runner.isRunning && n < 100 {
            Thread.sleep(forTimeInterval: 0.01)
            n += 1
        }
        if !isSpecialMode {
            readFields()
            saveState()
        }
    }

    func buildMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About " + MacroApp.appTitle, action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "Hide " + MacroApp.appTitle, action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "Quit " + MacroApp.appTitle, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem()
        main.addItem(editItem)
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(NSMenuItem.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        NSApp.mainMenu = main
    }

    // ------------------------------------------------------------------ small helpers for building the window

    @discardableResult
    func addLabel(_ parent: NSView, _ text: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat = 17,
                  bold: Bool = false, size: CGFloat = 13, gray: Bool = false, wrap: Bool = false) -> NSTextField {
        let l = wrap ? NSTextField(wrappingLabelWithString: text) : NSTextField(labelWithString: text)
        l.frame = NSRect(x: x, y: y, width: w, height: h)
        l.font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size)
        if gray { l.textColor = NSColor.secondaryLabelColor }
        l.isSelectable = false
        parent.addSubview(l)
        return l
    }

    @discardableResult
    func addButton(_ parent: NSView, _ title: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.bezelStyle = .rounded
        b.frame = NSRect(x: x, y: y, width: w, height: 28)
        parent.addSubview(b)
        return b
    }

    @discardableResult
    func addNumber(_ parent: NSView, _ key: String, _ x: CGFloat, _ y: CGFloat) -> NSTextField {
        let f = NSTextField(string: "")
        f.frame = NSRect(x: x, y: y, width: 64, height: 22)
        f.alignment = .right
        f.delegate = self
        f.target = self
        f.action = #selector(fieldAction(_:))
        parent.addSubview(f)
        numFields.append((key, f))
        return f
    }

    func addRow(_ parent: NSView, _ text: String, _ key: String, _ x: CGFloat, _ y: CGFloat, _ labelWidth: CGFloat) {
        addLabel(parent, text, x, y + 3, labelWidth)
        addNumber(parent, key, x + labelWidth + 6, y)
    }

    func makeTextArea(_ frame: NSRect, editable: Bool, mono: Bool) -> (NSScrollView, NSTextView) {
        let scroll = NSTextView.scrollableTextView()
        scroll.frame = frame
        scroll.borderType = .bezelBorder
        scroll.hasVerticalScroller = true
        let tv = scroll.documentView as! NSTextView
        tv.isEditable = editable
        tv.isSelectable = true
        tv.isRichText = false
        tv.allowsUndo = editable
        tv.font = mono ? NSFont.monospacedSystemFont(ofSize: 12, weight: .regular) : NSFont.systemFont(ofSize: 13)
        tv.textColor = NSColor.labelColor
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.textContainerInset = NSSize(width: 6, height: 6)
        return (scroll, tv)
    }

    // ------------------------------------------------------------------ the window

    func buildWindow() {
        let W: CGFloat = 860
        let H: CGFloat = 704
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                          styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = MacroApp.appTitle + "  -  by Ashira RBX  (" + MacroApp.versionText + ")"
        window.isReleasedWhenClosed = false
        window.delegate = self
        let root = FlippedView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        window.contentView = root
        window.center()

        // top bar
        addLabel(root, "Raid:", 16, 16, 38)
        raidPopup = NSPopUpButton(frame: NSRect(x: 54, y: 11, width: 130, height: 26), pullsDown: false)
        for r in Raids.all { raidPopup.addItem(withTitle: r.name) }
        raidPopup.target = self
        raidPopup.action = #selector(raidChanged)
        root.addSubview(raidPopup)
        profileLabel = addLabel(root, "", 192, 16, 142)
        profileLabel.lineBreakMode = .byTruncatingMiddle
        addButton(root, "Not working?", 338, 10, 128, #selector(helpClicked))
        addButton(root, "Open…", 466, 10, 84, #selector(openProfile))
        addButton(root, "Save", 550, 10, 70, #selector(saveProfile))
        addButton(root, "Save as…", 620, 10, 96, #selector(saveProfileAs))
        addButton(root, "Reset to default", 716, 10, 134, #selector(resetProfile))

        // tabs
        tabs = NSTabView(frame: NSRect(x: 8, y: 44, width: W - 16, height: 566))
        root.addSubview(tabs)
        let cs = tabs.contentRect.size
        func addTab(_ title: String) -> NSView {
            let item = NSTabViewItem(identifier: title)
            item.label = title
            let v = FlippedView(frame: NSRect(origin: .zero, size: cs))
            item.view = v
            tabs.addTabViewItem(item)
            return v
        }
        buildSettings(addTab("Settings"))
        buildSteps(addTab("Steps (advanced)"), cs)
        buildHelp(addTab("Help"), cs)
        buildLog(addTab("Log"), cs)

        // bottom bar
        let by: CGFloat = 618
        startButton = NSButton(title: "Start", target: self, action: #selector(toggleFromButton))
        startButton.isBordered = false
        startButton.wantsLayer = true
        startButton.layer?.cornerRadius = 10
        startButton.frame = NSRect(x: 16, y: by, width: 220, height: 68)
        root.addSubview(startButton)

        statusLabel = addLabel(root, "", 250, by, 420, 68, size: 12, wrap: true)

        let logo = NSImageView(frame: NSRect(x: 682, y: by + 2, width: 64, height: 64))
        logo.imageScaling = .scaleProportionallyUpOrDown
        if let url = Bundle.main.url(forResource: "logo", withExtension: "png"), let img = NSImage(contentsOf: url) {
            logo.image = img
        }
        root.addSubview(logo)
        addLabel(root, "Made by", 752, by + 14, 100, 16, size: 11, gray: true)
        addLabel(root, "Ashira RBX", 752, by + 30, 100, 20, bold: true, size: 14)
    }

    func buildSettings(_ v: NSView) {
        let x0: CGFloat = 16
        let x1: CGFloat = 424

        // ---- left column
        addLabel(v, "Keys", x0, 10, 300, bold: true)
        addLabel(v, "Menu navigation key:", x0, 39, 150)
        navKeyLabel = addLabel(v, "", x0 + 152, 39, 150, bold: true)
        let b1 = addButton(v, "Change…", x0 + 300, 33, 90, #selector(changeKey(_:)))
        b1.tag = 0
        addLabel(v, "Chest key (interact):", x0, 69, 150)
        chestKeyLabel = addLabel(v, "", x0 + 152, 69, 150, bold: true)
        let b2 = addButton(v, "Change…", x0 + 300, 63, 90, #selector(changeKey(_:)))
        b2.tag = 1
        addLabel(v, "Start / stop hotkey:", x0, 99, 150)
        hotkeyPopup = NSPopUpButton(frame: NSRect(x: x0 + 150, y: 94, width: 90, height: 26), pullsDown: false)
        for i in 1...12 { hotkeyPopup.addItem(withTitle: "F\(i)") }
        hotkeyPopup.target = self
        hotkeyPopup.action = #selector(hotkeyChanged)
        v.addSubview(hotkeyPopup)
        addLabel(v, "On a MacBook hold fn while you press the F key (fn + F8).", x0, 126, 390, 16, size: 11, gray: true)

        addLabel(v, "How keys are sent:", x0, 153, 150)
        keyModePopup = NSPopUpButton(frame: NSRect(x: x0 + 150, y: 148, width: 240, height: 26), pullsDown: false)
        keyModePopup.addItem(withTitle: "Normal")
        keyModePopup.addItem(withTitle: "Straight to Roblox")
        keyModePopup.target = self
        keyModePopup.action = #selector(keyModeChanged)
        v.addSubview(keyModePopup)

        addLabel(v, "Fight time for each room (seconds)", x0, 192, 380, bold: true)
        for r in 0..<4 {
            let l = addLabel(v, "Room \(r + 1)", x0 + 86 + CGFloat(r) * 80, 218, 64, size: 12, gray: true)
            l.alignment = .center
            if r == 3 { room4Views.append(l) }
        }
        for s in 1...3 {
            let y = 240 + CGFloat(s - 1) * 28
            addLabel(v, "Stage \(s)", x0, y + 3, 80)
            for r in 1...4 {
                let field = addNumber(v, "fight_s\(s)_r\(r)", x0 + 86 + CGFloat(r - 1) * 80, y)
                if r == 4 { room4Views.append(field) }
            }
        }
        addRow(v, "Boss fight:", "fight_boss", x0, 330, 240)
        addRow(v, "Extra seconds added to every fight:", "extra_fight", x0, 358, 240)

        summaryLabel = addLabel(v, "", x0, 402, 390, 36, size: 12, gray: true, wrap: true)

        // ---- right column
        addLabel(v, "Menus and loading (seconds)", x1, 10, 380, bold: true)
        addRow(v, "Pause between menu key presses:", "menu_delay", x1, 36, 300)
        addRow(v, "Wait after picking the card:", "card_wait", x1, 64, 300)
        addRow(v, "Loading the next stage:", "load_stage", x1, 92, 300)
        addRow(v, "Loading the boss stage:", "load_boss", x1, 120, 300)
        addRow(v, "Loading after Retry:", "load_retry", x1, 148, 300)

        addLabel(v, "Chest", x1, 190, 380, bold: true)
        chestBig = NSButton(radioButtonWithTitle: "Big and small chest (needs a key)", target: self, action: #selector(chestChanged(_:)))
        chestBig.frame = NSRect(x: x1, y: 214, width: 380, height: 20)
        chestBig.tag = 0
        v.addSubview(chestBig)
        chestSmall = NSButton(radioButtonWithTitle: "Small chest only (no key needed)", target: self, action: #selector(chestChanged(_:)))
        chestSmall.frame = NSRect(x: x1, y: 238, width: 380, height: 20)
        chestSmall.tag = 1
        v.addSubview(chestSmall)
        addRow(v, "Chest key presses (big chest):", "e_presses", x1, 266, 300)
        addRow(v, "Clicks to continue (big chest):", "clicks", x1, 294, 300)

        addLabel(v, "Other", x1, 336, 380, bold: true)
        addRow(v, "Length of a key tap (milliseconds):", "tap_ms", x1, 362, 300)
        addRow(v, "Number of runs (0 = until you stop it):", "loops", x1, 390, 300)
        addRow(v, "Countdown after clicking Start (seconds):", "countdown", x1, 418, 300)
        guardCheck = NSButton(checkboxWithTitle: "Stop when Roblox is no longer the active app", target: self, action: #selector(checkChanged(_:)))
        guardCheck.frame = NSRect(x: x1, y: 448, width: 380, height: 20)
        v.addSubview(guardCheck)
        topCheck = NSButton(checkboxWithTitle: "Keep this window on top", target: self, action: #selector(checkChanged(_:)))
        topCheck.frame = NSRect(x: x1, y: 472, width: 380, height: 20)
        v.addSubview(topCheck)
    }

    func buildSteps(_ v: NSView, _ cs: NSSize) {
        addLabel(v, "Every line is one step. Change the text, then click Apply. Text after ; is only a note.", 12, 8, cs.width - 24, 16, size: 12)
        addLabel(v, "hold KEY MS   |   press KEY [COUNT [GAP]]   |   down KEY   |   up KEY   |   wait MS   |   click X% Y% [COUNT [GAP]]",
                 12, 26, cs.width - 24, 16, size: 11, gray: true)
        let (scroll, tv) = makeTextArea(NSRect(x: 12, y: 48, width: cs.width - 24, height: cs.height - 48 - 46), editable: true, mono: true)
        stepsView = tv
        v.addSubview(scroll)
        let y = cs.height - 38
        addButton(v, "Apply", 8, y, 90, #selector(applyStepsClicked))
        addButton(v, "Undo my edits", 98, y, 130, #selector(revertStepsClicked))
        addLabel(v, "Test one section:", cs.width - 446, y + 6, 120).alignment = .right
        sectionPopup = NSPopUpButton(frame: NSRect(x: cs.width - 322, y: y + 1, width: 220, height: 26), pullsDown: false)
        v.addSubview(sectionPopup)
        addButton(v, "Test", cs.width - 100, y, 92, #selector(testSectionClicked))
    }

    func buildHelp(_ v: NSView, _ cs: NSSize) {
        let (scroll, tv) = makeTextArea(NSRect(x: 12, y: 12, width: cs.width - 24, height: cs.height - 24), editable: false, mono: false)
        tv.string = MacroApp.helpText
        v.addSubview(scroll)
    }

    func buildLog(_ v: NSView, _ cs: NSSize) {
        let (scroll, tv) = makeTextArea(NSRect(x: 12, y: 12, width: cs.width - 24, height: cs.height - 24), editable: false, mono: true)
        logView = tv
        v.addSubview(scroll)
    }

    static let helpText =
        "FIRST START ON A MAC\n" +
        "macOS only lets an app press keys in a game after you allowed it.\n" +
        "Open System Settings > Privacy & Security > Accessibility and switch on ACX Raid Macro. Then quit this app and open it again.\n" +
        "After you download a newer version of this app, remove it from that list (the minus button) and add it again.\n" +
        "\n" +
        "HOW TO USE\n" +
        "1. Turn on Auto Sprint in the game's settings. The walking in the macro is timed for sprinting.\n" +
        "2. Turn on Auto Attack in the game. Do this once every time you join the game (new session).\n" +
        "3. Pick your raid in the Raid list at the top left. Every raid keeps its own times, steps and chest choice.\n" +
        "4. Start the raid in Anime Champions X and wait until you can move in Stage 1.\n" +
        "5. Press the hotkey (F8 unless you changed it; on a MacBook hold fn as well). The macro starts right away.\n" +
        "    Or click Start here: the app switches to Roblox and starts after the countdown.\n" +
        "6. Press the hotkey again to stop. Without a stop the macro repeats the raid forever.\n" +
        "Roblox has to stay the active app. If you switch away, the macro stops and lets go of all keys.\n" +
        "\n" +
        "WHAT TO CHANGE WHEN SOMETHING GOES WRONG\n" +
        "The button \"Not working?\" at the top lists the common problems, what to check and one-click fixes.\n" +
        "- It walks on before the enemies are dead: Settings > Fight time. Raise one room, or use \"Extra seconds\" for all of them.\n" +
        "- The card, Next Stage or Retry is not selected: raise \"Pause between menu key presses\".\n" +
        "- Some keys do nothing in the game (for example it only walks forward): Settings > Keys > How keys are sent > Straight to Roblox.\n" +
        "- The UI navigation does not open: Settings > Keys > Menu navigation key > Change, then press the key that opens it for you.\n" +
        "- You have no key for the big chest: Settings > Chest > Small chest only (no key needed).\n" +
        "- It starts walking while the stage is still loading: raise the loading times.\n" +
        "\n" +
        "CHANGING THE MACRO ITSELF\n" +
        "The Steps tab shows every key press as text. Change it and click Apply.\n" +
        "A time is a number of milliseconds, or the name of a setting such as fight_s1_r1 or menu_delay,\n" +
        "optionally with + or - milliseconds (fight_boss-6400). \"Test\" plays only the chosen section once.\n" +
        "NAV is the menu navigation key and INTERACT is the chest key from the Settings tab.\n" +
        "Click positions are percentages of the game window, so they fit every screen size.\n" +
        "\n" +
        "SHARING\n" +
        "\"Save as\" writes all settings and steps to a small .acxmacro file. Others load it with \"Open\".\n" +
        "The same files work in the Windows app.\n" +
        "\n" +
        "Made by Ashira RBX."

    // ------------------------------------------------------------------ profile <-> window

    static let intKeys = ["e_presses", "clicks", "tap_ms", "loops", "countdown"]

    func refreshFields() {
        for (key, f) in numFields {
            let text = fmtNum(profile.getD(key), 3)
            if f.stringValue != text { f.stringValue = text }
        }
    }

    func refreshAll() {
        refreshFields()
        refreshKeys()
        raidPopup.selectItem(at: Raids.index(of: profile.get("raid")))
        let fourRooms = Raids.find(profile.get("raid")).rooms >= 4
        for view in room4Views { view.isHidden = !fourRooms }
        var hk = profile.get("hotkey").uppercased()
        if hotkeyPopup.itemTitles.firstIndex(of: hk) == nil { hk = "F8"; profile.set("hotkey", hk) }
        hotkeyPopup.selectItem(withTitle: hk)
        keyModePopup.selectItem(at: profile.getI("mac_key_mode") == 1 ? 1 : 0)
        let small = profile.get("chest") == "small"
        chestBig.state = small ? .off : .on
        chestSmall.state = small ? .on : .off
        guardCheck.state = profile.getI("focus_guard") != 0 ? .on : .off
        topCheck.state = profile.getI("topmost") != 0 ? .on : .off
        window.level = profile.getI("topmost") != 0 ? .floating : .normal
        appliedStepsText = profile.sectionsText()
        stepsView.string = appliedStepsText
        refreshSections()
        refreshSummary()
        refreshProfileLabel()
        refreshRunUI(running: runner.isRunning)
    }

    func refreshKeys() {
        navKeyLabel.stringValue = KeyTable.display(code: profile.getI("mac_nav_key"))
        chestKeyLabel.stringValue = KeyTable.display(code: profile.getI("mac_interact_key"))
    }

    func refreshSections() {
        let sel = sectionPopup.indexOfSelectedItem
        sectionPopup.removeAllItems()
        for (i, sec) in profile.sections.enumerated() {
            sectionPopup.addItem(withTitle: "\(i + 1). " + sec.name)
        }
        if sel >= 0 && sel < sectionPopup.numberOfItems { sectionPopup.selectItem(at: sel) }
    }

    func refreshSummary() {
        let chest = profile.get("chest") == "small" ? "small chest only" : "big and small chest"
        summaryLabel.stringValue = "One run takes about " + Profile.formatDuration(profile.loopMs()) + " with these settings (" + chest + ")."
    }

    func refreshProfileLabel() {
        if let p = profilePath {
            profileLabel.stringValue = (p as NSString).lastPathComponent
        } else {
            profileLabel.stringValue = "Built-in macro"
        }
    }

    func readFields() {
        for (key, f) in numFields {
            let text = f.stringValue.replacingOccurrences(of: ",", with: ".")
            guard var d = parseNum(text) else { continue }
            if d < 0 { continue }
            if MacroApp.intKeys.contains(key) { d = d.rounded() }
            let limit: Double = (key == "e_presses" || key == "clicks" || key == "loops") ? 10000 : (key == "tap_ms" ? 2000 : 3600)
            if d > limit { d = limit }
            if key == "tap_ms" && d < 20 { d = 20 }
            profile.setD(key, d)
        }
        refreshFields()
        refreshSummary()
    }

    @objc func fieldAction(_ sender: Any?) {
        readFields()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        readFields()
    }

    @objc func chestChanged(_ sender: NSButton) {
        profile.set("chest", sender.tag == 1 ? "small" : "big")
        chestBig.state = sender.tag == 1 ? .off : .on
        chestSmall.state = sender.tag == 1 ? .on : .off
        refreshSummary()
    }

    @objc func checkChanged(_ sender: NSButton) {
        profile.set("focus_guard", guardCheck.state == .on ? "1" : "0")
        profile.set("topmost", topCheck.state == .on ? "1" : "0")
        window.level = topCheck.state == .on ? .floating : .normal
    }

    @objc func hotkeyChanged() {
        if let t = hotkeyPopup.titleOfSelectedItem { profile.set("hotkey", t) }
        registerHotkey()
        refreshRunUI(running: runner.isRunning)
    }

    @objc func keyModeChanged() {
        profile.set("mac_key_mode", keyModePopup.indexOfSelectedItem == 1 ? "1" : "0")
    }

    func registerHotkey() {
        let name = profile.get("hotkey")
        guard let k = KeyTable.find(name) else { return }
        if !hotKey.register(keyCode: k.code) {
            addLog("Could not set " + name + " as the hotkey. Another app may be using it. Pick another one in Settings.")
        }
    }

    // ------------------------------------------------------------------ choosing a key

    @objc func changeKey(_ sender: NSButton) {
        if runner.isRunning { return }
        refreshKeys()
        capturing = sender.tag == 0 ? "mac_nav_key" : "mac_interact_key"
        let l: NSTextField = sender.tag == 0 ? navKeyLabel! : chestKeyLabel!
        l.stringValue = "press the key now…"
        window.makeFirstResponder(nil)
    }

    func handleKeyDown(_ ev: NSEvent) -> NSEvent? {
        if testStarted { return ev }
        guard let key = capturing else { return ev }
        capturing = nil
        if ev.keyCode != 53 {   // Esc cancels
            profile.set(key, String(Int(ev.keyCode)))
        }
        refreshKeys()
        return nil
    }

    // ------------------------------------------------------------------ steps editor

    @discardableResult
    func applySteps() -> Bool {
        let text = stepsView.string
        if text == appliedStepsText { return true }
        do {
            var p = try Profile.parse(text)
            if p.sections.isEmpty {
                showAlert("The steps could not be used", "There is no [section] in the text.")
                return false
            }
            p.s = profile.s
            profile = p
            appliedStepsText = text
            refreshSections()
            refreshSummary()
            return true
        } catch let e as ProfileError {
            showAlert("The steps could not be used", e.message)
        } catch {
            showAlert("The steps could not be used", "\(error)")
        }
        return false
    }

    @objc func applyStepsClicked() {
        if applySteps() { addLog("Steps applied.") }
    }

    @objc func revertStepsClicked() {
        stepsView.string = appliedStepsText
    }

    @objc func testSectionClicked() {
        if runner.isRunning { return }
        let i = sectionPopup.indexOfSelectedItem
        if i < 0 { return }
        start(section: i, countdown: max(3, profile.getI("countdown")))
    }

    // ------------------------------------------------------------------ profile files

    static func statePath() -> String {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory())
        return base.appendingPathComponent("AcxRaidMacro").appendingPathComponent("last.acxmacro").path
    }

    func loadStartupProfile() {
        let path = MacroApp.statePath()
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return }
        if Profile.savedSettingsVer(text) < Profile.settingsVerNumber {
            // Saved by a version before 1.6. The game changed since then, so the old steps no longer pick a card or press Next Stage,
            // and old times were a common reason for failed runs: start from the new built-in macro.
            // Only what belongs to this computer is kept, and the old file is kept as a copy.
            let dir = (path as NSString).deletingLastPathComponent
            let copy = (dir as NSString).appendingPathComponent("before-1.6.acxmacro")
            let copied = (try? text.write(toFile: copy, atomically: true, encoding: .utf8)) != nil
            var fresh = Profile.builtIn()
            if let old = try? Profile.parse(text) { fresh.keepPersonal(from: old) }
            profile = fresh
            saveState()
            startupNote = "Version 1.6: the game got a new button, so your saved steps and times were replaced with the new macro.\n" +
                "Your keys, your hotkey and your chest choice were kept."
            if copied { startupNote += "\nA copy of your old save: " + copy }
            return
        }
        guard var p = try? Profile.parse(text), !p.sections.isEmpty else { return }
        if p.upgradeUntouchedSteps() { startupNote = "The macro steps were updated to the new version. Your settings were kept." }
        profile = p
    }

    // The saved settings of a raid that is not the one on screen.
    static func raidStatePath(_ raid: String) -> String {
        let dir = (statePath() as NSString).deletingLastPathComponent
        return (dir as NSString).appendingPathComponent("raid-" + raid + ".acxmacro")
    }

    @objc func raidChanged() {
        let i = raidPopup.indexOfSelectedItem
        if i < 0 || i >= Raids.all.count { return }
        switchRaid(Raids.all[i].id)
    }

    // Every raid keeps its own steps, times and chest choice: the raid that was on screen is saved in its own file,
    // and the other raid comes back the way it was left (the first time: its built-in macro).
    // The keys and the "Running" settings go along.
    func switchRaid(_ raid: String) {
        let to = Raids.find(raid)
        let from = Raids.find(profile.get("raid")).id
        if to.id == from { return }
        if runner.isRunning {
            raidPopup.selectItem(at: Raids.index(of: from))
            addLog("Stop the macro before you switch the raid.")
            return
        }
        if !commit() {
            raidPopup.selectItem(at: Raids.index(of: from))
            return
        }
        let dir = (MacroApp.statePath() as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true, attributes: nil)
        try? profile.serialize().write(toFile: MacroApp.raidStatePath(from), atomically: true, encoding: .utf8)

        var next = Profile.builtIn(to.id)
        var saved = false
        var upgraded = false
        if let text = try? String(contentsOfFile: MacroApp.raidStatePath(to.id), encoding: .utf8),
           Profile.savedSettingsVer(text) >= Profile.settingsVerNumber,
           let q = try? Profile.parse(text), q.get("raid") == to.id, !q.sections.isEmpty {
            next = q
            saved = true
            upgraded = next.upgradeUntouchedSteps()   // built-in steps of an older version: take the new ones
        }
        if !saved { next.set("chest", profile.get("chest")) }
        next.keepShared(from: profile)
        profile = next
        profilePath = nil
        refreshAll()
        saveState()
        let how: String = saved ? ", with the steps and times you last used for it." : ", with its built-in steps and times."
        addLog("Raid: " + to.name + how + " One raid takes about " + Profile.formatDuration(profile.loopMs()) + ".")
        if upgraded { addLog("The macro steps of this raid were updated to the new version. Your times were kept.") }
    }

    func saveState() {
        let path = MacroApp.statePath()
        let dir = (path as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true, attributes: nil)
        try? profile.serialize().write(toFile: path, atomically: true, encoding: .utf8)
    }

    func commit() -> Bool {
        window.makeFirstResponder(nil)
        readFields()
        return applySteps()
    }

    @objc func openProfile() {
        if runner.isRunning { return }
        let panel = NSOpenPanel()
        panel.message = "Choose a .acxmacro file"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() != .OK { return }
        guard let url = panel.url else { return }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            var p = try Profile.parse(text)
            if p.sections.isEmpty { throw ProfileError(message: "This file has no macro steps in it.") }
            let oldFile = Profile.savedSettingsVer(text) < Profile.settingsVerNumber
            let upgraded = p.upgradeUntouchedSteps()
            profile = p
            profilePath = url.path
            refreshAll()
            addLog("Opened " + url.lastPathComponent + ".")
            if upgraded {
                addLog("The file had the built-in steps of an older version. They were replaced with the new steps. The settings in the file were kept.")
            } else if oldFile {
                addLog("This file is from before version 1.6. If the game's Updates window opens during the raid, click Reset to default.")
            }
        } catch let e as ProfileError {
            showAlert("This file could not be opened", e.message)
        } catch {
            showAlert("This file could not be opened", error.localizedDescription)
        }
    }

    @objc func saveProfile() {
        guard let path = profilePath else { saveProfileAs(); return }
        if !commit() { return }
        write(to: path)
    }

    @objc func saveProfileAs() {
        if !commit() { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "My raid macro.acxmacro"
        if panel.runModal() != .OK { return }
        guard let url = panel.url else { return }
        var path = url.path
        if !path.lowercased().hasSuffix(".acxmacro") { path += ".acxmacro" }
        write(to: path)
    }

    func write(to path: String) {
        do {
            try profile.serialize().write(toFile: path, atomically: true, encoding: .utf8)
            profilePath = path
            refreshProfileLabel()
            addLog("Saved " + (path as NSString).lastPathComponent + ".")
        } catch {
            showAlert("The file could not be saved", error.localizedDescription)
        }
    }

    @objc func resetProfile() {
        if runner.isRunning { return }
        let a = NSAlert()
        a.messageText = "Reset everything to the default?"
        let raid = Raids.find(profile.get("raid"))
        a.informativeText = "All settings and steps go back to the built-in macro for " + raid.name + ". Your key choices are kept."
        a.addButton(withTitle: "Reset")
        a.addButton(withTitle: "Cancel")
        if a.runModal() != .alertFirstButtonReturn { return }
        var p = Profile.builtIn(raid.id)
        for k in ["mac_nav_key", "mac_interact_key", "mac_key_mode", "nav_key", "interact_key", "hotkey"] { p.set(k, profile.get(k)) }
        profile = p
        profilePath = nil
        refreshAll()
        addLog("Reset to the default macro for " + raid.name + ".")
    }

    func showAlert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.runModal()
    }

    // ------------------------------------------------------------------ running

    func addLog(_ s: String) {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        let line = f.string(from: Date()) + "  " + s + "\n"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
            .foregroundColor: NSColor.labelColor,
        ]
        logView.textStorage?.append(NSAttributedString(string: line, attributes: attrs))
        logView.scrollToEndOfDocument(nil)
    }

    func refreshRunUI(running: Bool) {
        let hk = profile.get("hotkey")
        let title = (running ? "Stop" : "Start") + "  (" + hk + ")"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: 22),
            .foregroundColor: NSColor.white,
        ]
        startButton.attributedTitle = NSAttributedString(string: title, attributes: attrs)
        let color = running ? NSColor(calibratedRed: 0.80, green: 0.18, blue: 0.16, alpha: 1)
                            : NSColor(calibratedRed: 0.13, green: 0.60, blue: 0.26, alpha: 1)
        startButton.layer?.cornerRadius = 10
        startButton.layer?.backgroundColor = color.cgColor
    }

    @objc func toggleFromButton() {
        if runner.isRunning {
            runner.stop()
        } else {
            start(section: -1, countdown: max(0, profile.getI("countdown")))
        }
    }

    @objc func hotkeyFired() {
        if isSpecialMode { return }
        if runner.isRunning {
            runner.stop()
        } else {
            start(section: -1, countdown: 0)
        }
    }

    func start(section: Int, countdown: Int) {
        if runner.isRunning { return }
        capturing = nil
        if !commit() { return }
        if let err = profile.validate() {
            showAlert("The macro has a mistake", err)
            return
        }
        if !Input.trusted(prompt: false) {
            addLog("Not started: this app is not allowed to press keys yet.")
            lastMessage = "Not started: allow this app under System Settings > Privacy & Security > Accessibility, then quit it and open it again."
            NSApp.activate(ignoringOtherApps: true)
            let a = NSAlert()
            a.messageText = "Allow ACX Raid Macro to press keys"
            a.informativeText = "macOS blocks key presses from this app until you allow it.\n\nOpen System Settings > Privacy & Security > Accessibility and switch on ACX Raid Macro. If it is already switched on, remove it with the minus button and add it again. Then quit this app and open it again."
            a.addButton(withTitle: "Open System Settings")
            a.addButton(withTitle: "Cancel")
            if a.runModal() == .alertFirstButtonReturn {
                _ = Input.trusted(prompt: true)
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                    NSWorkspace.shared.open(url)
                }
            }
            return
        }
        helpWindow?.close()
        lastRunWasTest = section >= 0
        saveState()
        addLog(section >= 0 ? "Testing section \(section + 1)." : "Macro started.")
        addLog(MacroApp.versionText + ", macOS " + ProcessInfo.processInfo.operatingSystemVersionString + ", keyboard layout " + Input.keyboardLayout() + ".")
        runner.start(profile, onlySection: section, countdown: countdown)
        refreshRunUI(running: true)
        wasRunning = true
    }

    @objc func tick() {
        for l in runner.drainLogs() { addLog(l) }
        let st = runner.snapshot()
        if let reason = runner.takeFinished() {
            addLog(reason)
            lastMessage = reason
            if case .inputTest = mode { finishInputTest(reason) }
            if case .normal = mode { runEnded(reason, runner.snapshot()) }
        }
        if st.running != wasRunning {
            wasRunning = st.running
            refreshRunUI(running: st.running)
        }
        var text: String
        if st.running {
            if st.state == "Running" {
                text = "Run \(st.loop)  -  \(st.section)  -  step \(st.stepIndex) of \(st.stepCount)\n" + st.stepText +
                    "\nTime: " + Runner.formatClock(st.elapsed)
            } else {
                text = st.state
            }
        } else {
            text = lastMessage
        }
        if statusLabel.stringValue != text { statusLabel.stringValue = text }
    }

    // ------------------------------------------------------------------ the "Not working?" window

    func pref(_ key: String, _ def: Bool) -> Bool {
        if UserDefaults.standard.object(forKey: key) == nil { return def }
        return UserDefaults.standard.bool(forKey: key)
    }

    @objc func helpClicked() {
        showHelp(topic: -1, mode: 0, reason: nil)
    }

    // A run that ends during the first two raids usually means that something went wrong:
    // a missed Retry, for example, only shows after the first raid.
    func runEnded(_ reason: String, _ st: RunStatus) {
        if st.loop == 0 {
            lastRunInfo = reason
        } else {
            let place = "run \(st.loop), \(st.section), step \(st.stepIndex) of \(st.stepCount) (\(st.stepText)), after " +
                Runner.formatClock(st.elapsed) + "."
            lastRunInfo = reason == "Stopped." ? "Stopped by you in " + place : reason + " It was in " + place
        }
        if lastRunWasTest || !pref("ask_on_stop", true) { return }
        var topic = -1
        if reason.hasPrefix("Not started") {
            topic = HelpTopics.noStart
        } else if st.loop < 1 || st.loop > 2 {
            return
        } else if reason.hasPrefix("Stopped: Roblox") {
            topic = HelpTopics.stopsAlone
        } else if reason != "Stopped." {
            return
        }
        showHelp(topic: topic, mode: 1, reason: reason)
    }

    // mode 0: opened with the button, 1: by the app after an early stop, 2: at the very first start
    func showHelp(topic: Int, mode: Int, reason: String?, layoutOverride: String? = nil) {
        helpWindow?.close()
        let layout = layoutOverride ?? Input.keyboardLayout()
        let us = Input.layoutIsUS(layout)
        let layoutName = us ? "English (US)" : layout
        var head = "What goes wrong?"
        var detail = "Pick the problem on the left.\nLast run: " + lastRunInfo
        if mode == 2 {
            head = "Before your first run"
            detail = "A few things to check once. You find this window again under \"Not working?\" at the top."
        } else if mode == 1, let r = reason, r.hasPrefix("Not started") {
            head = "The macro did not start"
            detail = r
        } else if mode == 1 {
            head = "Is the macro working?"
            detail = lastRunInfo + "\nIf something went wrong, pick it on the left. If it works, just close this window."
        }
        let warn: String? = us ? nil : "Your keyboard layout is " + layoutName + ", not English (US). With another layout the cards, " +
            "Next Stage and Retry are often not selected. Switch it with the input menu in the menu bar."
        let h = HelpWindow(topics: HelpTopics.build(hotkey: profile.get("hotkey"), layout: layoutName, layoutIsUS: us),
                           headline: head, detail: detail, warning: warn, topic: topic, passive: mode == 1,
                           askOnStop: pref("ask_on_stop", true))
        h.applyFix = { [weak self] id in
            guard let me = self else { return "" }
            return me.applyFix(id)
        }
        h.buildInfo = { [weak self] in
            guard let me = self else { return "" }
            return me.buildInfo()
        }
        h.askChanged = { on in UserDefaults.standard.set(on, forKey: "ask_on_stop") }
        helpWindow = h
        h.show(over: window, passive: mode == 1)
    }

    func bump(_ key: String, _ by: Double) {
        profile.setD(key, min(3600, profile.getD(key) + by))
    }

    func shown(_ key: String) -> String {
        return fmtNum(profile.getD(key), 3)
    }

    // The one-click fixes of the "Not working?" window. Returns the text shown under the button.
    func applyFix(_ id: String) -> String {
        if runner.isRunning { return "Stop the macro first." }
        readFields()
        var msg = ""
        switch id {
        case "room3+5":
            // the last room of a stage: room 3, or room 4 in a raid with four rooms
            let lastRoom: Int = Raids.find(profile.get("raid")).rooms
            let last = "_r\(lastRoom)"
            for s in 1...3 { bump("fight_s\(s)" + last, 5) }
            msg = "Room \(lastRoom) now waits " + shown("fight_s1" + last) + " / " + shown("fight_s2" + last) + " / " + shown("fight_s3" + last) + " seconds (stage 1 / 2 / 3)."
        case "boss+5":
            bump("fight_boss", 5)
            msg = "The boss fight now waits " + shown("fight_boss") + " seconds."
        case "extra+5":
            bump("extra_fight", 5)
            msg = "Every fight now gets " + shown("extra_fight") + " extra seconds."
        case "menu+0.5":
            bump("menu_delay", 0.5)
            msg = "The pause between menu key presses is now " + shown("menu_delay") + " seconds."
        case "load+2":
            bump("load_stage", 2)
            bump("load_boss", 2)
            bump("load_retry", 2)
            msg = "Loading times are now " + shown("load_stage") + " / " + shown("load_boss") + " / " + shown("load_retry") + " seconds (next stage / boss / after Retry)."
        case "smallchest":
            profile.set("chest", "small")
            msg = "The macro now opens the small chest only."
        case "direct":
            profile.set("mac_key_mode", "1")
            msg = "Keys are now sent straight to Roblox."
        default:
            return ""
        }
        refreshFields()
        refreshSummary()
        let small = profile.get("chest") == "small"
        chestBig.state = small ? .off : .on
        chestSmall.state = small ? .on : .off
        keyModePopup.selectItem(at: profile.getI("mac_key_mode") == 1 ? 1 : 0)
        if !isSpecialMode { saveState() }
        addLog("Changed from the \"Not working?\" window: " + msg)
        return "Done. " + msg
    }

    // A few lines for the "Copy info for Discord" button.
    func buildInfo() -> String {
        var lines: [String] = []
        lines.append(MacroApp.appTitle + " " + MacroApp.versionText + ", macOS " + ProcessInfo.processInfo.operatingSystemVersionString)
        lines.append("Keyboard layout: " + Input.keyboardLayout())
        lines.append("Last run: " + lastRunInfo)
        lines.append("Raid: " + Raids.find(profile.get("raid")).name)
        let chestText: String = profile.get("chest") == "small" ? "small only" : "big and small"
        let modeText: String = profile.getI("mac_key_mode") == 1 ? "straight to Roblox" : "normal"
        let navText: String = KeyTable.display(code: profile.getI("mac_nav_key"))
        let interactText: String = KeyTable.display(code: profile.getI("mac_interact_key"))
        var keys: String = "Chest: " + chestText
        keys += ", menu key: " + navText
        keys += ", chest key: " + interactText
        keys += ", hotkey: " + profile.get("hotkey")
        keys += ", keys sent: " + modeText
        lines.append(keys)
        let skip = ["settings_ver", "raid", "nav_key", "interact_key", "mac_nav_key", "mac_interact_key", "mac_key_mode", "hotkey", "chest", "topmost"]
        let def = Profile.builtIn(profile.get("raid"))
        var diff: [String] = []
        for d in Profile.defaults where !skip.contains(d.0) {
            if profile.get(d.0) != def.get(d.0) { diff.append(d.0 + "=" + profile.get(d.0)) }
        }
        lines.append("Changed settings: " + (diff.isEmpty ? "none" : diff.joined(separator: ", ")))
        lines.append("Steps: " + (profile.stepsHash() == def.stepsHash() ? "built-in" : "edited"))
        return lines.joined(separator: "\n") + "\n"
    }

    func writePicture(of v: NSView, to path: String) {
        guard let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
        v.cacheDisplay(in: v.bounds, to: rep)
        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: URL(fileURLWithPath: path))
        }
    }

    // Pictures of the "Not working?" window for the build check.
    func renderHelpSnapshots(_ dir: String) {
        lastRunInfo = "Stopped by you in run 1, Stage 2, step 31 of 52 (Press: Menu key), after 0:02:14."
        let cases: [(String, Int, Int, String)] = [
            ("help_first", HelpTopics.checklist, 2, "US"),
            ("help_stop", -1, 1, "US"),
            ("help_cards_layout", HelpTopics.cards, 1, "Russian"),
            ("help_nextretry", HelpTopics.nextRetry, 0, "US"),
            ("help_walking", HelpTopics.walking, 0, "US"),
            ("help_nostart", HelpTopics.noStart, 0, "US"),
        ]
        for c in cases {
            showHelp(topic: c.1, mode: c.2, reason: "Stopped.", layoutOverride: c.3)
            guard let h = helpWindow, let hv = h.win.contentView else { continue }
            if c.0 == "help_nextretry" { h.pressFix(0) }
            hv.layoutSubtreeIfNeeded()
            h.win.displayIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            writePicture(of: hv, to: (dir as NSString).appendingPathComponent(c.0 + ".png"))
        }
        helpWindow?.close()
        print("help window pictures written; info for Discord:\n" + buildInfo())
    }

    // ------------------------------------------------------------------ build checks

    func renderSnapshots(_ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true, attributes: nil)
        guard let v = window.contentView else { return }
        lastMessage = "Ready. Go into the raid and press F8 to start."
        statusLabel.stringValue = lastMessage
        addLog("Snapshot of the window.")
        for i in 0..<tabs.numberOfTabViewItems {
            tabs.selectTabViewItem(at: i)
            v.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            guard let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { continue }
            v.cacheDisplay(in: v.bounds, to: rep)
            if let data = rep.representation(using: .png, properties: [:]) {
                try? data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("tab\(i).png"))
            }
        }
        // the Settings tab once more with a raid that has four rooms
        let shownProfile = profile
        profile = Profile.builtIn("marines")
        refreshAll()
        tabs.selectTabViewItem(at: 0)
        v.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        writePicture(of: v, to: (dir as NSString).appendingPathComponent("tab0_marines.png"))
        profile = shownProfile
        refreshAll()
        let cs = tabs.contentRect.size
        print("snapshots written; tab content size \(Int(cs.width)) x \(Int(cs.height))")
        renderHelpSnapshots(dir)
        tabs.selectTabViewItem(at: 0)
        v.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        writePicture(of: v, to: (dir as NSString).appendingPathComponent("tab0_after_fix.png"))
    }

    static let inputTestSteps =
        "[section] Input test\n" +
        "press A\nwait 100\nhold W 300\nwait 100\npress NAV\nwait 60\npress INTERACT 2 150\nwait 60\n" +
        "press Enter\nwait 60\npress Right\nwait 60\ndown S\nwait 60\ndown A\nwait 60\nup S\nwait 60\nup A\nwait 100\n" +
        "click 30 70\nwait 200\n"
    static let inputTestExpected = "d0 u0 d13 u13 d42 u42 d14 u14 d14 u14 d36 u36 d124 u124 d1 d0 u1 u0"

    func beginInputTest() {
        print("accessibility allowed: \(Input.trusted(prompt: false))")
        _ = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .leftMouseDown, .leftMouseUp]) { [weak self] ev in
            guard let me = self, me.testStarted else { return ev }
            me.recordTestEvent(ev)
            return nil
        }
        perform(#selector(startInputTest), with: nil, afterDelay: 2.0)
        perform(#selector(inputTestTimeout), with: nil, afterDelay: 30.0)
    }

    func recordTestEvent(_ ev: NSEvent) {
        let ms = Int(ev.timestamp * 1000) % 100000
        switch ev.type {
        case .keyDown:
            if !ev.isARepeat {
                testEvents.append("d\(ev.keyCode)")
                let f = ev.modifierFlags.intersection([.function, .control, .option, .command, .shift])
                let arrow = ev.keyCode >= 123 && ev.keyCode <= 126
                let bad = arrow ? !f.subtracting(.function).isEmpty : !f.isEmpty
                if bad { testBadFlags = true }
                print("  key down \(ev.keyCode) at \(ms)" + (bad ? "  UNEXPECTED MODIFIER FLAGS \(f.rawValue)" : ""))
            }
        case .keyUp:
            testEvents.append("u\(ev.keyCode)"); print("  key up   \(ev.keyCode) at \(ms)")
        case .leftMouseDown, .leftMouseUp:
            guard let v = window.contentView else { return }
            let p = ev.locationInWindow
            let x = Double(p.x / v.bounds.width * 100)
            let y = Double((v.bounds.height - p.y) / v.bounds.height * 100)
            let s = (ev.type == .leftMouseDown ? "down" : "up") + " at " + fmtNum(x, 1) + "% " + fmtNum(y, 1) + "%"
            testClicks.append(s)
            print("  mouse " + s + " at \(ms)")
            if ev.type == .leftMouseDown && (abs(x - 30) > 1.5 || abs(y - 70) > 1.5) { testClicks.append("WRONG PLACE") }
        default: break
        }
    }

    @objc func startInputTest() {
        let own = ProcessInfo.processInfo.processIdentifier
        print("this app is the active app: \(Input.frontPid() == own)")
        if let area = Input.gameArea(pid: own), let v = window.contentView {
            print("window area found: \(Int(area.width)) x \(Int(area.height)) (content view is \(Int(v.bounds.width)) x \(Int(v.bounds.height)))")
        } else {
            print("window area not found")
        }
        guard var p = try? Profile.parse(MacroApp.inputTestSteps) else { print("RESULT: FAIL (test steps do not parse)"); exit(1) }
        p.set("loops", "1")
        p.set("mac_key_mode", testDirect ? "1" : "0")
        print("keys are sent " + (testDirect ? "straight to the app" : "the normal way"))
        profile = p
        runner.targetOverride = own
        testStarted = true
        runner.start(p, onlySection: -1, countdown: 0)
    }

    func finishInputTest(_ reason: String) {
        print("runner: " + reason)
        perform(#selector(reportInputTest), with: nil, afterDelay: 0.7)
    }

    @objc func reportInputTest() {
        if testDone { return }
        testDone = true
        let got = testEvents.joined(separator: " ")
        print("keys got:      " + got)
        print("keys expected: " + MacroApp.inputTestExpected)
        print("clicks: " + testClicks.joined(separator: ", "))
        let keysOk = got == MacroApp.inputTestExpected && !testBadFlags
        let clicksOk = testClicks.count == 2 && !testClicks.contains("WRONG PLACE")
        print("RESULT: keys " + (keysOk ? "PASS" : "FAIL") + ", click " + (clicksOk ? "PASS" : "FAIL"))
        fflush(stdout)
        exit(keysOk && clicksOk ? 0 : 1)
    }

    @objc func inputTestTimeout() {
        print("timed out")
        runner.stop()
        reportInputTest()
    }
}
