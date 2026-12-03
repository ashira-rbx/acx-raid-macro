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

    // The same numbers as the Windows app (version 1.3) with the default settings.
    check("Stage 1", p.sectionMs(p.sections[0]), 91221)
    check("Stage 2", p.sectionMs(p.sections[1]), 93189)
    check("Stage 3", p.sectionMs(p.sections[2]), 92924)
    check("Boss + big and small chest", p.sectionMs(p.sections[3]), 74713)
    check("Boss + small chest", p.sectionMs(p.sections[4]), 75033)
    check("One run, big chest", p.loopMs(), 352047)
    var small = p
    small.set("chest", "small")
    check("One run, small chest", small.loopMs(), 352367)
    flag("the steps are exactly the Windows steps (unchanged since 1.2)", p.stepsHash() == "29db7a705c9064b2")

    // Settings saved by an older version: values still at the old defaults get the new ones, others are kept.
    let oldText = "ACX-RAID-MACRO 1\n[settings]\nfight_s1_r3=10\nfight_s2_r3=12.5\nfight_s3_r3=10\nfight_s1_r1=10\nfight_boss=20\n\n[section] Test\nwait 100\n"
    if var old = try? Profile.parse(oldText) {
        let changed = Profile.isOldSettingsText(oldText) && old.upgradeOldDefaults()
        flag("old saved settings get the new third-room defaults", changed && old.get("fight_s1_r3") == "15" &&
             old.get("fight_s2_r3") == "12.5" && old.get("fight_s3_r3") == "15" && old.get("fight_s1_r1") == "10")
        flag("old saved settings get the new boss default", old.get("fight_boss") == "25")
        flag("settings saved by this version are left alone", !Profile.isOldSettingsText(old.serialize()))
    } else {
        flag("old saved settings open", false)
    }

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
