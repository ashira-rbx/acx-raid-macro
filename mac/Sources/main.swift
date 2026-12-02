// ACX Raid Macro for Mac - made by Ashira RBX.

import AppKit

// Checks the built-in macro without opening a window (used by the build check on GitHub).
func selfTest() -> Int32 {
    var ok = true
    func check(_ name: String, _ got: Double, _ want: Double) {
        let pass = abs(got - want) < 0.5
        print((pass ? "ok    " : "FAIL  ") + name + ": \(Int(got.rounded())) ms (expected \(Int(want)))")
        if !pass { ok = false }
    }
    func flag(_ name: String, _ pass: Bool) {
        print((pass ? "ok    " : "FAIL  ") + name)
        if !pass { ok = false }
    }

    let p: Profile
    do {
        p = try Profile.parse(defaultProfileText)
    } catch let e as ProfileError {
        print("FAIL  built-in macro does not parse: " + e.message)
        return 1
    } catch {
        print("FAIL  built-in macro does not parse")
        return 1
    }
    flag("five sections", p.sections.count == 5)
    if p.sections.count != 5 { return 1 }

    // The same numbers as the Windows app (version 1.2) with the default settings.
    check("Stage 1", p.sectionMs(p.sections[0]), 86221)
    check("Stage 2", p.sectionMs(p.sections[1]), 88189)
    check("Stage 3", p.sectionMs(p.sections[2]), 87924)
    check("Boss + big and small chest", p.sectionMs(p.sections[3]), 69713)
    check("Boss + small chest", p.sectionMs(p.sections[4]), 70033)
    check("One run, big chest", p.loopMs(), 332047)
    var small = p
    small.set("chest", "small")
    check("One run, small chest", small.loopMs(), 332367)
    flag("the steps are exactly the Windows 1.2 steps", p.stepsHash() == "29db7a705c9064b2")

    let text = p.serialize()
    if let again = try? Profile.parse(text) {
        flag("save and open gives the same file", again.serialize() == text)
    } else {
        flag("saved file opens again", false)
    }
    let windowsFile = "\u{FEFF}ACX-RAID-MACRO 1\r\n[settings]\r\nnav_key=43\r\nfight_boss=25\r\nchest=small\r\n\r\n" +
        "[section] Test\r\nwhen=always\r\nenabled=1\r\nhold W 1000 ; walk\r\nwait fight_boss-6400\r\npress NAV\r\nclick 61.7 55.3 clicks 1100\r\n"
    if let w = try? Profile.parse(windowsFile) {
        flag("a file from the Windows app opens", w.sections.count == 1 && w.sections[0].steps.count == 4 && w.get("chest") == "small")
        check("its length", w.sectionMs(w.sections[0]), 22480)   // 1000 + 18600 + 140 + 3 x 180 + 2 x 1100
    } else {
        flag("a file from the Windows app opens", false)
    }
    flag("a wrong step is refused", (try? Profile.parse("[section] X\nhold Banana 100\n")) == nil)
    flag("key names", KeyTable.find("w")?.code == 13 && KeyTable.find("Enter")?.code == 36 && KeyTable.find("RIGHT")?.code == 124)
    print("one run takes about " + Profile.formatDuration(p.loopMs()))
    print(ok ? "SELFTEST PASSED" : "SELFTEST FAILED")
    return ok ? 0 : 1
}

let arguments = CommandLine.arguments
if arguments.contains("--selftest") {
    exit(selfTest())
}

let application = NSApplication.shared
let delegate = MacroApp()
if let i = arguments.firstIndex(of: "--snapshot"), i + 1 < arguments.count {
    delegate.mode = .snapshot(arguments[i + 1])
} else if arguments.contains("--inputtest") || arguments.contains("--inputtest-direct") {
    delegate.mode = .inputTest
    delegate.testDirect = arguments.contains("--inputtest-direct")
}
application.delegate = delegate
application.setActivationPolicy(.regular)
application.run()
