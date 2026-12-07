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

    // The same numbers as the Windows app (version 1.6) with the default settings.
    check("Stage 1", p.sectionMs(p.sections[0]), 100501)
    check("Stage 2", p.sectionMs(p.sections[1]), 102469)
    check("Stage 3", p.sectionMs(p.sections[2]), 102204)
    check("Boss + big and small chest", p.sectionMs(p.sections[3]), 79713)
    check("Boss + small chest", p.sectionMs(p.sections[4]), 80033)
    check("One run, big chest", p.loopMs(), 384887)
    var small = p
    small.set("chest", "small")
    check("One run, small chest", small.loopMs(), 385207)
    flag("the steps are exactly the Windows steps of 1.6", p.stepsHash() == "cbed0af4d41cbd8a")

    // 1.5 had one Right less before Next Stage, 1.2 to 1.4 also one Right less when picking the card.
    // A file that still has those built-in steps gets the new steps.
    let steps15 = defaultProfileText.replacingOccurrences(
        of: "press Right ; The game's update log button\nwait menu_delay\npress Right ; Next Stage\n", with: "press Right\n")
    let steps14 = steps15.replacingOccurrences(
        of: "press Right ; The game's update log button\nwait menu_delay\npress Right ; The card\n", with: "press Right\n")
    if var old = try? Profile.parse(steps15) {
        flag("the steps of 1.5 are recognised", old.stepsHash() == "b3777978f4e39094")
        flag("untouched steps of 1.5 are replaced with the new steps", old.upgradeUntouchedSteps() && old.stepsHash() == p.stepsHash())
    } else {
        flag("the steps of 1.5 open", false)
    }
    if var old = try? Profile.parse(steps14) {
        flag("the steps of 1.4 are recognised", old.stepsHash() == "29db7a705c9064b2")
        flag("untouched steps of 1.4 are replaced with the new steps", old.upgradeUntouchedSteps() && old.stepsHash() == p.stepsHash())
    } else {
        flag("the steps of 1.4 open", false)
    }

    // A save from before 1.6 is replaced by the built-in macro. Only the keys, the hotkey and the chest choice are kept.
    let oldSave = "ACX-RAID-MACRO 1\r\n[settings]\r\nhotkey=F6\r\nchest=small\r\nmac_nav_key=50\r\nfight_s1_r3=45\r\nmenu_delay=0.3\r\nsettings_ver=2\r\n\r\n[section] Test\r\nwait 100\r\n"
    flag("a save from 1.4 counts as old", Profile.savedSettingsVer(oldSave) == 2)
    flag("a save from 1.5 counts as old", Profile.savedSettingsVer("ACX-RAID-MACRO 1\n[settings]\nsettings_ver=3\n\n[section] Test\nwait 100\n") == 3 && Profile.settingsVerNumber > 3)
    flag("a save without a version counts as old", Profile.savedSettingsVer("ACX-RAID-MACRO 1\n[settings]\nfight_boss=20\n\n[section] Test\nwait 100\n") == 0)
    flag("a save from this version is current", Profile.savedSettingsVer(p.serialize()) == Profile.settingsVerNumber)
    if let old = try? Profile.parse(oldSave) {
        var fresh = Profile.builtIn()
        fresh.keepPersonal(from: old)
        flag("an old save gets the new steps and the default times",
             fresh.stepsHash() == p.stepsHash() && fresh.get("fight_s1_r3") == "20" && fresh.get("menu_delay") == "2")
        flag("keys, hotkey and chest choice are kept",
             fresh.get("hotkey") == "F6" && fresh.get("chest") == "small" && fresh.get("mac_nav_key") == "50")
    } else {
        flag("an old save opens", false)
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
    // Fire Clan: the same numbers as the Windows app (version 1.7) with its default times.
    let fire = Profile.builtIn("fire")
    flag("Fire Clan: five sections", fire.sections.count == 5)
    if fire.sections.count == 5 {
        check("Fire Clan: Stage 1", fire.sectionMs(fire.sections[0]), 75875)
        check("Fire Clan: Stage 2", fire.sectionMs(fire.sections[1]), 75172)
        check("Fire Clan: Stage 3", fire.sectionMs(fire.sections[2]), 78437)
        check("Fire Clan: Boss + big and small chest", fire.sectionMs(fire.sections[3]), 83833)
        check("Fire Clan: Boss + small chest", fire.sectionMs(fire.sections[4]), 77727)
    }
    check("Fire Clan: one run, big chest", fire.loopMs(), 313317)
    var fireSmall = fire
    fireSmall.set("chest", "small")
    check("Fire Clan: one run, small chest", fireSmall.loopMs(), 307211)
    flag("Fire Clan: the steps are exactly the Windows steps of 1.7", fire.stepsHash() == "60f307112049cd9f")
    flag("Fire Clan: the same default times as Curse City", fire.get("raid") == "fire" && fire.get("fight_s1_r1") == "10" &&
         fire.get("fight_s2_r2") == "10" && fire.get("fight_s3_r3") == "20" && fire.get("fight_boss") == "30")
    flag("Curse City keeps its default times", p.get("raid") == "curse" && Profile.builtIn("curse").get("fight_s1_r3") == "20" &&
         Profile.builtIn("curse").get("fight_boss") == "30" && Profile.builtIn("nothing").stepsHash() == p.stepsHash())
    if let again = try? Profile.parse(fire.serialize()) {
        flag("Fire Clan: saved and opened again", again.get("raid") == "fire" && again.serialize() == fire.serialize())
    } else {
        flag("Fire Clan: saved and opened again", false)
    }
    flag("a file without a raid line is Curse City",
         (try? Profile.parse("ACX-RAID-MACRO 1\n[settings]\nfight_boss=20\nsettings_ver=4\n\n[section] T\nwait 100\n"))?.get("raid") == "curse")
    flag("the raid name in a file is not case sensitive",
         (try? Profile.parse("ACX-RAID-MACRO 1\n[settings]\nraid=FIRE\n\n[section] T\nwait 100\n"))?.get("raid") == "fire")
    // Marines: four rooms in a stage. The same numbers as the Windows app (version 1.9).
    let marines = Profile.builtIn("marines")
    flag("Marines: five sections", marines.sections.count == 5)
    if marines.sections.count == 5 {
        check("Marines: Stage 1", marines.sectionMs(marines.sections[0]), 99313)
        check("Marines: Stage 2", marines.sectionMs(marines.sections[1]), 100281)
        check("Marines: Stage 3", marines.sectionMs(marines.sections[2]), 102422)
        check("Marines: Boss + big and small chest", marines.sectionMs(marines.sections[3]), 80094)
        check("Marines: Boss + small chest", marines.sectionMs(marines.sections[4]), 72653)
    }
    check("Marines: one run, big chest", marines.loopMs(), 382110)
    var marinesSmall = marines
    marinesSmall.set("chest", "small")
    check("Marines: one run, small chest", marinesSmall.loopMs(), 374669)
    flag("Marines: the steps are exactly the Windows steps of 1.9", marines.stepsHash() == "d7ef431acf7b73ee")
    // 1.8 left the fountain with D alone. A save or a file that still has those built-in steps gets the new steps,
    // and keeps its times.
    let marines18Text = marinesProfileText
        .replacingOccurrences(of: "hold W 5359 ; Walk to room 1 (into the fountain)\nwait fight_s1_r1\ndown W ; Walk to room 2 (W and D together out of the fountain)\ndown D\nwait 3031\nup W\nwait 32\nup D\nwait 359\nhold A 188\nwait 203\nhold W 2578\nwait 125\nhold A 469\nwait fight_s1_r2\nhold D 5656 ; Walk to room 3\n", with: "hold W 4953 ; Walk to room 1 (up to the fountain)\nwait fight_s1_r1\nhold D 2282 ; Walk to room 2\nwait 390\nhold A 219\nwait 141\nhold W 3375\nwait 156\nhold A 625\nwait fight_s1_r2\nhold D 5875 ; Walk to room 3\n")
        .replacingOccurrences(of: "hold W 6297 ; Walk to room 1 (into the fountain)\nwait fight_s2_r1\ndown W ; Walk to room 2 (W and D together out of the fountain)\ndown D\nwait 3031\nup W\nwait 32\nup D\nwait 359\nhold A 188\nwait 203\nhold W 2578\nwait 125\nhold A 469\nwait fight_s2_r2\nhold D 5656 ; Walk to room 3\n", with: "hold W 6297 ; Walk to room 1 (up to the fountain)\nwait fight_s2_r1\nhold D 2312 ; Walk to room 2\nwait 453\nhold A 235\nwait 78\nhold W 3375\nwait 93\nhold A 610\nwait fight_s2_r2\nhold D 5859 ; Walk to room 3\n")
        .replacingOccurrences(of: "hold W 5547 ; Walk to room 1 (into the fountain)\nwait fight_s3_r1\ndown W ; Walk to room 2 (W and D together out of the fountain)\ndown D\nwait 3031\nup W\nwait 32\nup D\nwait 359\nhold A 188\nwait 203\nhold W 2578\nwait 125\nhold A 469\nwait fight_s3_r2\nhold D 5656 ; Walk to room 3\n", with: "hold W 5547 ; Walk to room 1 (up to the fountain)\nwait fight_s3_r1\nhold D 1922 ; Walk to room 2\nwait 312\nhold A 282\nwait 93\nhold W 3375\nwait 141\nhold A 625\nwait fight_s3_r2\nhold D 5922 ; Walk to room 3\n")
    if var old = try? Profile.parse(marines18Text) {
        old.set("raid", "marines")
        old.set("fight_s2_r4", "33")
        flag("Marines: the steps of 1.8 are recognised", old.stepsHash() == "58388aed02817f5f")
        flag("Marines: untouched steps of 1.8 are replaced with the new steps, the times stay",
             old.upgradeUntouchedSteps() && old.stepsHash() == marines.stepsHash() && old.get("fight_s2_r4") == "33" && old.get("raid") == "marines")
    } else {
        flag("Marines: the steps of 1.8 open", false)
    }
    var antKeeps = Profile.builtIn("ant")
    flag("steps of the current version are left alone", !antKeeps.upgradeUntouchedSteps() && antKeeps.stepsHash() == Profile.builtIn("ant").stepsHash())
    flag("Marines: rooms 10 / 10 / 10 / 20 and boss 30", marines.get("raid") == "marines" && Raids.find("marines").rooms == 4 &&
         marines.get("fight_s1_r1") == "10" && marines.get("fight_s2_r2") == "10" && marines.get("fight_s3_r3") == "10" &&
         marines.get("fight_s1_r4") == "20" && marines.get("fight_s3_r4") == "20" && marines.get("fight_boss") == "30")
    flag("the other raids keep three rooms and 20 seconds in room 3", Raids.find("curse").rooms == 3 && Raids.find("fire").rooms == 3 &&
         p.get("fight_s2_r3") == "20" && fire.get("fight_s2_r3") == "20")
    if let again = try? Profile.parse(marines.serialize()) {
        flag("Marines: saved and opened again", again.get("raid") == "marines" && again.serialize() == marines.serialize())
    } else {
        flag("Marines: saved and opened again", false)
    }

    // Ant Hive: three rooms, W held while A or D steer. The same numbers as the Windows app (version 1.8).
    let ant = Profile.builtIn("ant")
    flag("Ant Hive: five sections", ant.sections.count == 5)
    if ant.sections.count == 5 {
        check("Ant Hive: Stage 1", ant.sectionMs(ant.sections[0]), 79375)
        check("Ant Hive: Stage 2", ant.sectionMs(ant.sections[1]), 79562)
        check("Ant Hive: Stage 3", ant.sectionMs(ant.sections[2]), 87203)
        check("Ant Hive: Boss + big and small chest", ant.sectionMs(ant.sections[3]), 81375)
        check("Ant Hive: Boss + small chest", ant.sectionMs(ant.sections[4]), 75641)
    }
    check("Ant Hive: one run, big chest", ant.loopMs(), 327515)
    var antSmall = ant
    antSmall.set("chest", "small")
    check("Ant Hive: one run, small chest", antSmall.loopMs(), 321781)
    flag("Ant Hive: the steps are exactly the Windows steps of 1.8", ant.stepsHash() == "b8d76a65bf62a6c4")
    flag("Ant Hive: rooms 10 / 10 / 20, stage 3 room 2 is 15, boss 30", ant.get("raid") == "ant" && Raids.find("ant").rooms == 3 &&
         Raids.all.count == 4 && ant.get("fight_s1_r1") == "10" && ant.get("fight_s2_r2") == "10" && ant.get("fight_s3_r2") == "15" &&
         ant.get("fight_s1_r3") == "20" && ant.get("fight_s3_r3") == "20" && ant.get("fight_boss") == "30")
    if let again = try? Profile.parse(ant.serialize()) {
        flag("Ant Hive: saved and opened again", again.get("raid") == "ant" && again.serialize() == ant.serialize())
    } else {
        flag("Ant Hive: saved and opened again", false)
    }

    // Switching the raid: keys and hotkey go along, times and chest choice belong to the raid.
    var curseSide = Profile.builtIn("curse")
    curseSide.set("hotkey", "F6")
    curseSide.set("mac_nav_key", "50")
    curseSide.set("chest", "small")
    curseSide.set("fight_boss", "44")
    var fireSide = Profile.builtIn("fire")
    fireSide.keepShared(from: curseSide)
    flag("switching the raid keeps the keys, not the times",
         fireSide.get("hotkey") == "F6" && fireSide.get("mac_nav_key") == "50" && fireSide.get("chest") == "big" &&
         fireSide.get("fight_boss") == "30" && fireSide.get("raid") == "fire")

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
