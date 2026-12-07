// ACX Raid Macro for Mac - keys, steps and profiles.
// Same .acxmacro file format as the Windows app, so profiles can be shared.

import Foundation

// ---------------------------------------------------------------------- Keys

struct KeyInfo {
    let name: String
    let code: Int   // macOS virtual key code (a physical key position)
}

enum KeyTable {
    static let nav = "NAV"
    static let interact = "INTERACT"

    static let all: [KeyInfo] = [
        KeyInfo(name: "A", code: 0), KeyInfo(name: "B", code: 11), KeyInfo(name: "C", code: 8),
        KeyInfo(name: "D", code: 2), KeyInfo(name: "E", code: 14), KeyInfo(name: "F", code: 3),
        KeyInfo(name: "G", code: 5), KeyInfo(name: "H", code: 4), KeyInfo(name: "I", code: 34),
        KeyInfo(name: "J", code: 38), KeyInfo(name: "K", code: 40), KeyInfo(name: "L", code: 37),
        KeyInfo(name: "M", code: 46), KeyInfo(name: "N", code: 45), KeyInfo(name: "O", code: 31),
        KeyInfo(name: "P", code: 35), KeyInfo(name: "Q", code: 12), KeyInfo(name: "R", code: 15),
        KeyInfo(name: "S", code: 1), KeyInfo(name: "T", code: 17), KeyInfo(name: "U", code: 32),
        KeyInfo(name: "V", code: 9), KeyInfo(name: "W", code: 13), KeyInfo(name: "X", code: 7),
        KeyInfo(name: "Y", code: 16), KeyInfo(name: "Z", code: 6),
        KeyInfo(name: "1", code: 18), KeyInfo(name: "2", code: 19), KeyInfo(name: "3", code: 20),
        KeyInfo(name: "4", code: 21), KeyInfo(name: "5", code: 23), KeyInfo(name: "6", code: 22),
        KeyInfo(name: "7", code: 26), KeyInfo(name: "8", code: 28), KeyInfo(name: "9", code: 25),
        KeyInfo(name: "0", code: 29),
        KeyInfo(name: "Up", code: 126), KeyInfo(name: "Down", code: 125),
        KeyInfo(name: "Left", code: 123), KeyInfo(name: "Right", code: 124),
        KeyInfo(name: "Enter", code: 36), KeyInfo(name: "Space", code: 49),
        KeyInfo(name: "Esc", code: 53), KeyInfo(name: "Tab", code: 48),
        KeyInfo(name: "Shift", code: 56), KeyInfo(name: "Ctrl", code: 59), KeyInfo(name: "Alt", code: 58),
        KeyInfo(name: "Backspace", code: 51),
        KeyInfo(name: "F1", code: 122), KeyInfo(name: "F2", code: 120), KeyInfo(name: "F3", code: 99),
        KeyInfo(name: "F4", code: 118), KeyInfo(name: "F5", code: 96), KeyInfo(name: "F6", code: 97),
        KeyInfo(name: "F7", code: 98), KeyInfo(name: "F8", code: 100), KeyInfo(name: "F9", code: 101),
        KeyInfo(name: "F10", code: 109), KeyInfo(name: "F11", code: 103), KeyInfo(name: "F12", code: 111),
        KeyInfo(name: "Backslash", code: 42), KeyInfo(name: "Minus", code: 27), KeyInfo(name: "Equals", code: 24),
        KeyInfo(name: "LBracket", code: 33), KeyInfo(name: "RBracket", code: 30),
        KeyInfo(name: "Semicolon", code: 41), KeyInfo(name: "Quote", code: 39), KeyInfo(name: "Backquote", code: 50),
        KeyInfo(name: "Comma", code: 43), KeyInfo(name: "Period", code: 47), KeyInfo(name: "Slash", code: 44),
    ]

    static let byName: [String: KeyInfo] = {
        var d = [String: KeyInfo]()
        for k in all { d[k.name.lowercased()] = k }
        return d
    }()

    static let byCode: [Int: KeyInfo] = {
        var d = [Int: KeyInfo]()
        for k in all where d[k.code] == nil { d[k.code] = k }
        return d
    }()

    static func find(_ name: String) -> KeyInfo? {
        return byName[name.lowercased()]
    }

    static func isKnown(_ name: String) -> Bool {
        let l = name.lowercased()
        return l == "nav" || l == "interact" || byName[l] != nil
    }

    // Canonical spelling of a key name ("nav" -> "NAV", "enter" -> "Enter").
    static func canon(_ name: String) -> String {
        let l = name.lowercased()
        if l == "nav" { return nav }
        if l == "interact" { return interact }
        if let k = byName[l] { return k.name }
        return name
    }

    // What to show for a key code in the window.
    static func display(code: Int) -> String {
        if code == 42 { return "\\  (backslash key)" }
        if code == 10 { return "§  (key left of 1 / Z)" }
        if let k = byCode[code] { return k.name }
        return "key code \(code)"
    }
}

// ---------------------------------------------------------------------- Numbers

func fmtNum(_ d: Double, _ decimals: Int) -> String {
    var s = String(format: "%.\(decimals)f", d)
    if s.contains(".") {
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
    }
    if s == "-0" { s = "0" }
    return s
}

func parseNum(_ s: String) -> Double? {
    let t = s.trimmingCharacters(in: .whitespaces)
    if t.isEmpty { return nil }
    for ch in t.unicodeScalars {
        let ok = (ch.value >= 48 && ch.value <= 57) || ch == "." || ch == "-" || ch == "+" || ch == "e" || ch == "E"
        if !ok { return nil }
    }
    guard let d = Double(t), d.isFinite else { return nil }
    return d
}

// ---------------------------------------------------------------------- Steps

enum StepKind { case hold, press, down, up, wait, click }

struct ProfileError: Error {
    let message: String
}

struct Step {
    var kind: StepKind = .wait
    var key = ""
    var time = ""     // milliseconds, or a setting name, or setting+ms / setting-ms
    var count = ""    // number, or a setting name
    var x = 50.0      // click position in % of the game window
    var y = 50.0
    var note = ""

    func toLine() -> String {
        var s: String
        switch kind {
        case .hold: s = "hold \(key) \(time)"
        case .press:
            s = "press \(key)"
            if count != "" || time != "" { s += " " + (count == "" ? "1" : count) }
            if time != "" { s += " " + time }
        case .down: s = "down \(key)"
        case .up: s = "up \(key)"
        case .click:
            s = "click \(fmtNum(x, 2)) \(fmtNum(y, 2)) " + (count == "" ? "1" : count)
            if time != "" { s += " " + time }
        case .wait: s = "wait \(time)"
        }
        if note != "" {
            s += " ; " + note.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
        }
        return s
    }

    static func parse(_ text: String) throws -> Step {
        var st = Step()
        var line = text
        if let semi = line.firstIndex(of: ";") {
            st.note = String(line[line.index(after: semi)...]).trimmingCharacters(in: .whitespaces)
            line = String(line[..<semi])
        }
        let t = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).map { String($0) }
        if t.isEmpty { throw ProfileError(message: "empty step") }
        let kind = t[0].lowercased()
        if kind == "hold" {
            if t.count != 3 { throw ProfileError(message: "use: hold KEY MILLISECONDS") }
            st.kind = .hold; st.key = KeyTable.canon(t[1]); st.time = t[2]
        } else if kind == "press" {
            if t.count < 2 || t.count > 4 { throw ProfileError(message: "use: press KEY [COUNT [GAP]]") }
            st.kind = .press; st.key = KeyTable.canon(t[1])
            if t.count > 2 { st.count = t[2] }
            if t.count > 3 { st.time = t[3] }
        } else if kind == "down" || kind == "up" {
            if t.count != 2 { throw ProfileError(message: "use: \(kind) KEY") }
            st.kind = kind == "down" ? .down : .up
            st.key = KeyTable.canon(t[1])
        } else if kind == "wait" {
            if t.count != 2 { throw ProfileError(message: "use: wait MILLISECONDS") }
            st.kind = .wait; st.time = t[1]
        } else if kind == "click" {
            if t.count < 3 || t.count > 5 { throw ProfileError(message: "use: click X% Y% [COUNT [GAP]]") }
            st.kind = .click
            guard let px = parseNum(t[1]), let py = parseNum(t[2]) else {
                throw ProfileError(message: "click position must be two numbers (percent of the game window)")
            }
            st.x = px; st.y = py
            if t.count > 3 { st.count = t[3] }
            if t.count > 4 { st.time = t[4] }
        } else {
            throw ProfileError(message: "unknown step '\(t[0])'")
        }
        if st.count == "1" { st.count = "" }
        return st
    }
}

struct Section {
    var name = "Section"
    var when = "always"   // always | chest:big | chest:small
    var enabled = true
    var steps: [Step] = []
}

// ---------------------------------------------------------------------- Raids

struct RaidInfo {
    let id: String
    let name: String
    let rooms: Int                     // rooms in a stage: the last one is the room before the card
    let steps: String
    let settings: [(String, String)]   // the default settings of this raid that differ from Profile.defaults
}

enum Raids {
    static let all: [RaidInfo] = [
        RaidInfo(id: "curse", name: "Curse City", rooms: 3, steps: defaultProfileText, settings: []),
        RaidInfo(id: "fire", name: "Fire Clan", rooms: 3, steps: fireProfileText, settings: []),   // same default times as Curse City
        // Marines has four rooms: 10 seconds for rooms 1 to 3, 20 for the last one (fight_sN_r4 is 20 already)
        RaidInfo(id: "marines", name: "Marines", rooms: 4, steps: marinesProfileText, settings: [
            ("fight_s1_r3", "10"), ("fight_s2_r3", "10"), ("fight_s3_r3", "10"),
        ]),
        // Ant Hive: the default times of Curse City, but room 2 of stage 3 took 13 seconds in the recorded run
        RaidInfo(id: "ant", name: "Ant Hive", rooms: 3, steps: antProfileText, settings: [("fight_s3_r2", "15")]),
    ]

    // An unknown or missing name is the first raid: files from before 1.7 have no raid line and are Curse City.
    static func index(of id: String) -> Int {
        let want = id.lowercased()
        for (i, r) in all.enumerated() where r.id == want { return i }
        return 0
    }

    static func find(_ id: String) -> RaidInfo {
        return all[index(of: id)]
    }
}

// ---------------------------------------------------------------------- Profile

struct Profile {
    static let header = "ACX-RAID-MACRO 1"

    // name, default. Times are in seconds unless the name ends in _ms.
    // nav_key, interact_key and topmost belong to the Windows app; they are kept so a file
    // saved on a Mac still opens unchanged on Windows.
    static let defaults: [(String, String)] = [
        ("nav_key", "43"), ("interact_key", "18"),
        ("mac_nav_key", "42"),        // key code 42: the \ key
        ("mac_interact_key", "14"),   // key code 14: E
        ("mac_key_mode", "0"),        // 0: keys go through macOS like real key presses, 1: straight to the game
        ("hotkey", "F8"),
        ("raid", "curse"),            // which raid the steps and times are for, see Raids
        ("fight_s1_r1", "10"), ("fight_s1_r2", "10"), ("fight_s1_r3", "20"),
        ("fight_s2_r1", "10"), ("fight_s2_r2", "10"), ("fight_s2_r3", "20"),
        ("fight_s3_r1", "10"), ("fight_s3_r2", "10"), ("fight_s3_r3", "20"),
        // a fourth room, only used by raids with four rooms in a stage (Marines)
        ("fight_s1_r4", "20"), ("fight_s2_r4", "20"), ("fight_s3_r4", "20"),
        ("fight_boss", "30"),
        ("extra_fight", "0"),
        ("menu_delay", "2"),
        ("card_wait", "5"),
        ("load_stage", "6"),
        ("load_boss", "9"),
        ("load_retry", "13"),
        ("chest", "big"),
        ("e_presses", "10"),
        ("clicks", "3"),
        ("tap_ms", "140"),
        ("loops", "0"),
        ("countdown", "5"),
        ("focus_guard", "1"),
        ("topmost", "1"),
        ("settings_ver", settingsVer),   // which built-in macro the file was saved with, see savedSettingsVer
    ]

    // Which built-in macro a file was saved with: no line = before 1.3, 2 = 1.3 and 1.4,
    // 3 = 1.5 (the game got an update log button: one more Right when picking the card),
    // 4 = 1.6 (one more Right before Next Stage as well).
    static let settingsVer = "4"
    static let settingsVerNumber = 4

    // The settings_ver of a saved file, 0 when it has none.
    static func savedSettingsVer(_ textIn: String) -> Int {
        let text = textIn.replacingOccurrences(of: "\r", with: "")
        for raw in text.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces).lowercased()
            if line.hasPrefix("[section]") { break }
            if line.hasPrefix("settings_ver=") {
                let value = String(line.dropFirst("settings_ver=".count)).trimmingCharacters(in: .whitespaces)
                return Int(value) ?? 0
            }
        }
        return 0
    }

    // What a person chose for their own computer. Kept when an old save is replaced by the built-in macro.
    static let personalKeys = ["nav_key", "interact_key", "hotkey", "chest", "mac_nav_key", "mac_interact_key", "mac_key_mode"]

    mutating func keepPersonal(from old: Profile) {
        for k in Profile.personalKeys {
            if let v = old.s[k] { s[k] = v }
        }
    }

    // What stays the same when the raid is switched: the keys and how the app runs.
    // The steps, the times and the chest choice belong to each raid.
    static let sharedKeys = ["nav_key", "interact_key", "hotkey", "mac_nav_key", "mac_interact_key", "mac_key_mode",
                             "tap_ms", "loops", "countdown", "focus_guard", "topmost"]

    mutating func keepShared(from old: Profile) {
        for k in Profile.sharedKeys {
            if let v = old.s[k] { s[k] = v }
        }
    }

    static let timeVars = ["fight_s1_r1", "fight_s1_r2", "fight_s1_r3", "fight_s2_r1", "fight_s2_r2", "fight_s2_r3",
                           "fight_s3_r1", "fight_s3_r2", "fight_s3_r3", "fight_s1_r4", "fight_s2_r4", "fight_s3_r4", "fight_boss",
                           "menu_delay", "card_wait", "load_stage", "load_boss", "load_retry"]
    static let countVars = ["e_presses", "clicks"]

    var s: [String: String] = [:]
    var sections: [Section] = []

    init() {
        for d in Profile.defaults { s[d.0] = d.1 }
    }

    static func friendlyVar(_ n: String) -> String {
        let name = n.lowercased()
        if name == "fight_boss" { return "Boss fight" }
        if name.hasPrefix("fight_s") && name.count == 11 {
            let c = Array(name)
            return "Fight: stage \(c[7]), room \(c[10])"
        }
        if name == "menu_delay" { return "Menu pause" }
        if name == "card_wait" { return "Wait after card" }
        if name == "load_stage" { return "Loading next stage" }
        if name == "load_boss" { return "Loading boss stage" }
        if name == "load_retry" { return "Loading after Retry" }
        if name == "e_presses" { return "chest key presses" }
        if name == "clicks" { return "clicks to continue" }
        return name
    }

    func get(_ k: String) -> String { return s[k.lowercased()] ?? "" }
    func getD(_ k: String) -> Double { return parseNum(get(k)) ?? 0 }
    func getI(_ k: String) -> Int {
        let d = getD(k).rounded()
        if d > 1_000_000 { return 1_000_000 }
        if d < -1_000_000 { return -1_000_000 }
        return Int(d)
    }
    mutating func set(_ k: String, _ v: String) { s[k.lowercased()] = v }
    mutating func setD(_ k: String, _ v: Double) { s[k.lowercased()] = fmtNum(v, 3) }

    func isActive(_ sec: Section) -> Bool {
        if !sec.enabled { return false }
        if sec.when == "chest:big" { return get("chest") != "small" }
        if sec.when == "chest:small" { return get("chest") == "small" }
        return true
    }

    // Splits "fight_boss-6400" into the setting name and the offset in ms.
    private static func splitVar(_ token: String) -> (name: String, offset: Double, op: Character?)? {
        let c = Array(token)
        var op = -1
        var i = c.count - 1
        while i >= 0 {
            if c[i] == "+" || c[i] == "-" { op = i; break }
            i -= 1
        }
        if op > 0 {
            let name = String(c[0..<op]).trimmingCharacters(in: .whitespaces)
            guard let o = parseNum(String(c[(op + 1)...])) else { return nil }
            return (name, c[op] == "-" ? -o : o, c[op])
        }
        return (token, 0, nil)
    }

    // Time token -> milliseconds. Accepts "1500", "fight_boss", "fight_boss-6400", "menu_delay+200".
    func ms(_ tokenIn: String) -> Double? {
        let token = tokenIn.trimmingCharacters(in: .whitespaces)
        if token.isEmpty { return nil }
        if let d = parseNum(token) {
            return (d < 0 || d > 86_400_000) ? nil : d
        }
        guard let parts = Profile.splitVar(token) else { return nil }
        let name = parts.name.lowercased()
        if !Profile.timeVars.contains(name) { return nil }
        var v = getD(name) * 1000.0
        if name.hasPrefix("fight_") { v += getD("extra_fight") * 1000.0 }
        return max(0, v + parts.offset)
    }

    func count(_ tokenIn: String) -> Int? {
        let token = tokenIn.trimmingCharacters(in: .whitespaces)
        if token.isEmpty { return 1 }
        if let n = Int(token) { return (n >= 0 && n <= 10000) ? n : nil }
        if !Profile.countVars.contains(token.lowercased()) { return nil }
        return max(0, getI(token))
    }

    func gapMs(_ st: Step) -> Double {
        if st.time != "", let g = ms(st.time) { return g }
        return st.kind == .click ? 1000 : 300
    }

    static func formatMs(_ ms: Double) -> String {
        if ms < 10000 { return "\(Int(ms.rounded())) ms" }
        return fmtNum(ms / 1000.0, 1) + " s"
    }

    static func formatDuration(_ ms: Double) -> String {
        let total = Int((ms / 1000.0).rounded())
        if total < 60 { return "\(total) s" }
        return "\(total / 60) min \(total % 60) s"
    }

    func describeTime(_ token: String) -> String {
        guard let v = ms(token) else { return "?? " + token }
        if parseNum(token) != nil { return Profile.formatMs(v) }
        var name = token
        var tail = ""
        if let parts = Profile.splitVar(token.trimmingCharacters(in: .whitespaces)) {
            name = parts.name
            if let op = parts.op {
                tail = (op == "-" ? " - " : " + ") + fmtNum(abs(parts.offset) / 1000.0, 3) + " s"
            }
        }
        return Profile.friendlyVar(name) + tail + "  (" + fmtNum(v / 1000.0, 1) + " s)"
    }

    func keyLabel(_ key: String) -> String {
        if key == KeyTable.nav { return "Menu key" }
        if key == KeyTable.interact { return "Chest key" }
        return key
    }

    func describeStep(_ st: Step) -> String {
        switch st.kind {
        case .hold: return keyLabel(st.key) + " for " + describeTime(st.time)
        case .press:
            if st.count == "" { return keyLabel(st.key) }
            return keyLabel(st.key) + " x \(count(st.count) ?? 0), gap " + Profile.formatMs(gapMs(st))
        case .down, .up: return keyLabel(st.key)
        case .click:
            let pos = "at " + fmtNum(st.x, 1) + "%, " + fmtNum(st.y, 1) + "%"
            if st.count == "" { return pos }
            return pos + " x \(count(st.count) ?? 0), gap " + Profile.formatMs(gapMs(st))
        case .wait: return describeTime(st.time)
        }
    }

    static func kindLabel(_ k: StepKind) -> String {
        switch k {
        case .hold: return "Hold key"
        case .press: return "Press key"
        case .down: return "Key down"
        case .up: return "Key up"
        case .click: return "Mouse click"
        case .wait: return "Wait"
        }
    }

    // Returns nil if the step can run, otherwise what is wrong with it.
    func checkStep(_ st: Step) -> String? {
        let needsKey = st.kind == .hold || st.kind == .press || st.kind == .down || st.kind == .up
        if needsKey && !KeyTable.isKnown(st.key) { return "unknown key '\(st.key)'" }
        if (st.kind == .hold || st.kind == .wait) && ms(st.time) == nil {
            return "'\(st.time)' is not a time (use milliseconds or a setting name)"
        }
        if st.kind == .press || st.kind == .click {
            if st.time != "" && ms(st.time) == nil { return "'\(st.time)' is not a time (use milliseconds or a setting name)" }
            if count(st.count) == nil { return "'\(st.count)' is not a count" }
        }
        if st.kind == .click && (st.x < 0 || st.x > 100 || st.y < 0 || st.y > 100) { return "click position must be 0-100 %" }
        return nil
    }

    func validate() -> String? {
        for sec in sections {
            for (i, st) in sec.steps.enumerated() {
                if let e = checkStep(st) { return "Section \"\(sec.name)\", step \(i + 1): \(e)" }
            }
        }
        return nil
    }

    func stepMs(_ st: Step) -> Double {
        let tap = max(20, getD("tap_ms"))
        switch st.kind {
        case .hold, .wait: return ms(st.time) ?? 0
        case .press:
            let n = count(st.count) ?? 0
            return n <= 0 ? 0 : Double(n) * tap + Double(n - 1) * gapMs(st)
        case .click:
            let n = count(st.count) ?? 0
            return n <= 0 ? 0 : Double(n) * (tap + 40) + Double(n - 1) * gapMs(st)
        default: return 0
        }
    }

    func sectionMs(_ sec: Section) -> Double {
        var t = 0.0
        for st in sec.steps { t += stepMs(st) }
        return t
    }

    func loopMs() -> Double {
        var t = 0.0
        for sec in sections where isActive(sec) { t += sectionMs(sec) }
        return t
    }

    // Fingerprints of the built-in steps of earlier versions and the raid they are for, the same values as in
    // the Windows app: Curse City before 1.6, and Marines of 1.8 (it could get stuck in the fountain).
    static let oldBuiltInSteps: [String: String] = [
        "14593edbdae53050": "curse", "ef23fdc1b5823dda": "curse", "29db7a705c9064b2": "curse", "b3777978f4e39094": "curse",
        "58388aed02817f5f": "marines",
    ]

    // Fingerprint of the sections (names, conditions and steps), without the on/off ticks.
    func stepsHash() -> String {
        var text = ""
        for sec in sections {
            text += sec.name + "\n" + sec.when + "\n"
            for st in sec.steps { text += st.toLine() + "\n" }
        }
        var h: UInt64 = 14695981039346656037
        for u in text.utf16 {
            h ^= UInt64(u)
            h = h &* 1099511628211
        }
        let hex = String(h, radix: 16)
        return String(repeating: "0", count: max(0, 16 - hex.count)) + hex
    }

    // If the steps are still exactly the built-in steps of an older version (nobody edited them),
    // replace them with the current built-in steps. Settings are kept.
    mutating func upgradeUntouchedSteps() -> Bool {
        guard let raid = Profile.oldBuiltInSteps[stepsHash()] else { return false }
        var fresh = Profile.builtIn(raid)
        if fresh.sections.count == sections.count {
            for i in 0..<sections.count { fresh.sections[i].enabled = sections[i].enabled }
        }
        sections = fresh.sections
        return true
    }

    func sectionsText() -> String {
        var out = ""
        for sec in sections {
            out += "[section] " + sec.name + "\n"
            out += "when=" + sec.when + "\n"
            out += "enabled=" + (sec.enabled ? "1" : "0") + "\n"
            for st in sec.steps { out += st.toLine() + "\n" }
            out += "\n"
        }
        return out
    }

    func serialize() -> String {
        var out = Profile.header + "\n"
        out += "# Times in [settings] are seconds. Times in steps are milliseconds or a setting name.\n"
        out += "[settings]\n"
        for d in Profile.defaults { out += d.0 + "=" + get(d.0) + "\n" }
        out += "\n"
        out += sectionsText()
        return out
    }

    static func parse(_ textIn: String) throws -> Profile {
        var p = Profile()
        var cur = -1
        var inSettings = false
        let text = textIn.replacingOccurrences(of: "\u{FEFF}", with: "").replacingOccurrences(of: "\r", with: "")
        let lines = text.components(separatedBy: "\n")
        for (i, raw) in lines.enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix("ACX-RAID-MACRO") { continue }
            let lower = line.lowercased()
            if line.hasPrefix("[") {
                if lower == "[settings]" { inSettings = true; cur = -1; continue }
                if lower.hasPrefix("[section]") {
                    inSettings = false
                    var sec = Section()
                    sec.name = String(line.dropFirst(9)).trimmingCharacters(in: .whitespaces)
                    if sec.name.isEmpty { sec.name = "Section \(p.sections.count + 1)" }
                    p.sections.append(sec)
                    cur = p.sections.count - 1
                    continue
                }
                throw ProfileError(message: "Line \(i + 1): unknown block \(line)")
            }
            if inSettings {
                guard let eq = line.firstIndex(of: "="), eq != line.startIndex else {
                    throw ProfileError(message: "Line \(i + 1): expected name=value")
                }
                let k = String(line[..<eq]).trimmingCharacters(in: .whitespaces).lowercased()
                if p.s[k] != nil { p.s[k] = String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces) }
                continue
            }
            if cur < 0 { throw ProfileError(message: "Line \(i + 1): step outside of a [section]") }
            if lower.hasPrefix("when=") {
                let w = String(lower.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                p.sections[cur].when = (w == "chest:big" || w == "chest:small") ? w : "always"
                continue
            }
            if lower.hasPrefix("enabled=") {
                p.sections[cur].enabled = String(line.dropFirst(8)).trimmingCharacters(in: .whitespaces) != "0"
                continue
            }
            do {
                p.sections[cur].steps.append(try Step.parse(line))
            } catch let e as ProfileError {
                throw ProfileError(message: "Line \(i + 1): \(e.message)")
            }
        }
        p.s["settings_ver"] = settingsVer
        p.s["raid"] = Raids.find(p.get("raid")).id
        if let err = p.validate() { throw ProfileError(message: err) }
        return p
    }

    static func builtIn() -> Profile {
        return builtIn("curse")
    }

    // The built-in macro of one raid: its steps and its default times.
    static func builtIn(_ raid: String) -> Profile {
        let r = Raids.find(raid)
        var p: Profile
        do {
            p = try parse(r.steps)
        } catch {
            p = Profile()
        }
        p.s["raid"] = r.id
        for d in r.settings { p.s[d.0] = d.1 }
        return p
    }
}
