// ACX Raid Macro for Mac - plays the steps on its own thread.

import AppKit
import Foundation

struct StopRun: Error {
    let why: String
}

struct RunStatus {
    var running = false
    var loop = 0
    var stepIndex = 0
    var stepCount = 0
    var section = ""
    var stepText = ""
    var state = ""
    var elapsed = 0.0   // seconds since the macro really started
}

final class Runner {
    // Used by the built-in input test: send to this app instead of looking for Roblox.
    var targetOverride: pid_t = 0

    private let lock = NSLock()
    private var status = RunStatus()
    private var logs: [String] = []
    private var finishedReason: String?
    private var stopReq = false

    private var p = Profile()
    private var onlySection = -1
    private var countdown = 0
    private var target: pid_t = 0
    private var guardFocus = true
    private var due = 0.0
    private var tap = 140.0
    private var direct = false
    private var startTime = 0.0
    private var clockRunning = false
    private var lastFocusCheck = 0.0
    private var held: [Int] = []
    private var mouseHeld = false
    private var mousePos = CGPoint.zero
    private var activity: NSObjectProtocol?

    // ------------------------------------------------------------ called from the window

    var isRunning: Bool {
        lock.lock(); defer { lock.unlock() }
        return status.running
    }

    func snapshot() -> RunStatus {
        lock.lock(); defer { lock.unlock() }
        var s = status
        if clockRunning { s.elapsed = Runner.now() - startTime }
        return s
    }

    func drainLogs() -> [String] {
        lock.lock(); defer { lock.unlock() }
        let l = logs
        logs.removeAll()
        return l
    }

    func takeFinished() -> String? {
        lock.lock(); defer { lock.unlock() }
        let r = finishedReason
        finishedReason = nil
        return r
    }

    func start(_ snapshot: Profile, onlySection: Int, countdown: Int) {
        lock.lock()
        if status.running { lock.unlock(); return }
        p = snapshot
        self.onlySection = onlySection
        self.countdown = countdown
        stopReq = false
        finishedReason = nil
        status = RunStatus()
        status.running = true
        status.state = "Starting"
        lock.unlock()
        let t = Thread { [weak self] in self?.run() }
        t.name = "MacroRunner"
        t.qualityOfService = .userInteractive
        t.start()
    }

    func stop() {
        lock.lock(); stopReq = true; lock.unlock()
    }

    // ------------------------------------------------------------ runner thread

    private static func now() -> Double {
        return ProcessInfo.processInfo.systemUptime
    }

    private func say(_ s: String) {
        lock.lock(); logs.append(s); lock.unlock()
    }

    private func update(_ f: (inout RunStatus) -> Void) {
        lock.lock(); f(&status); lock.unlock()
    }

    private func stopRequested() -> Bool {
        lock.lock(); defer { lock.unlock() }
        return stopReq
    }

    static func formatClock(_ seconds: Double) -> String {
        let t = Int(seconds)
        return String(format: "%d:%02d:%02d", t / 3600, (t / 60) % 60, t % 60)
    }

    private func run() {
        var reason = "Stopped."
        // Keeps macOS from slowing the app down (App Nap) or sleeping the display while the macro runs.
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .latencyCritical, .idleDisplaySleepDisabled],
            reason: "Raid macro is running")
        do {
            tap = max(20, p.getD("tap_ms"))
            direct = p.getI("mac_key_mode") == 1
            Input.resetModifiers()
            let own = ProcessInfo.processInfo.processIdentifier
            var game: pid_t = 0
            if targetOverride != 0 {
                game = targetOverride
            } else if let app = Input.findRoblox() {
                game = app.processIdentifier
                Input.activate(app)
            } else {
                say("Roblox is not open, or was not found. Click on the game before the countdown ends.")
            }

            var i = countdown
            while i > 0 {
                update { $0.state = "Starting in \(i)..." }
                try plainSleep(1000)
                i -= 1
            }
            try plainSleep(300)
            target = Input.frontPid()
            if targetOverride == 0 && (target == 0 || target == own) {
                throw StopRun(why: "Not started: the game was not the active app. Click on Roblox, or press the hotkey while you are in the game.")
            }
            if game != 0 && target != game {
                throw StopRun(why: "Not started: Roblox was not the active app.")
            }
            guardFocus = p.getI("focus_guard") != 0
            say("Keyboard state at the start: " + Input.keyboardState() + ". Keys are sent " + (direct ? "straight to the game." : "the normal way."))

            update { $0.state = "Running" }
            lock.lock(); startTime = Runner.now(); clockRunning = true; lock.unlock()
            due = 0
            let loops = p.getI("loops")
            var loop = 1
            while loops <= 0 || loop <= loops {
                update { $0.loop = loop }
                var any = false
                for (si, sec) in p.sections.enumerated() {
                    if onlySection >= 0 ? si != onlySection : !p.isActive(sec) { continue }
                    if sec.steps.isEmpty { continue }
                    any = true
                    try runSection(sec)
                }
                if !any { throw StopRun(why: "Nothing to run: no section is switched on.") }
                if onlySection >= 0 { break }
                say("Run \(loop) finished after \(Runner.formatClock(Runner.now() - startTime)).")
                loop += 1
            }
            reason = onlySection >= 0 ? "Section test finished." : "Finished all runs."
        } catch let e as StopRun {
            reason = e.why
        } catch {
            reason = "Error: \(error)"
        }
        releaseAll()
        if let a = activity { ProcessInfo.processInfo.endActivity(a); activity = nil }
        lock.lock()
        if clockRunning { status.elapsed = Runner.now() - startTime }   // kept for "where did it stop"
        clockRunning = false
        status.state = ""
        status.running = false
        finishedReason = reason
        lock.unlock()
    }

    private func runSection(_ sec: Section) throws {
        update { $0.section = sec.name; $0.stepCount = sec.steps.count }
        for (i, st) in sec.steps.enumerated() {
            let text = Profile.kindLabel(st.kind) + ": " + p.describeStep(st)
            update { $0.stepIndex = i + 1; $0.stepText = text }
            try check(force: true)
            switch st.kind {
            case .down: try keyDown(st.key)
            case .up: try keyUp(st.key)
            case .hold:
                try keyDown(st.key)
                try wait(p.ms(st.time) ?? 0)
                try keyUp(st.key)
            case .press:
                let n = p.count(st.count) ?? 0
                var k = 0
                while k < n {
                    if k > 0 { try wait(p.gapMs(st)) }
                    try keyDown(st.key)
                    try wait(tap)
                    try keyUp(st.key)
                    k += 1
                }
            case .click:
                let n = p.count(st.count) ?? 0
                var k = 0
                while k < n {
                    if k > 0 { try wait(p.gapMs(st)) }
                    moveMouse(st.x, st.y)
                    try wait(40)
                    Input.mouseLeft(mousePos, down: true); mouseHeld = true
                    try wait(tap)
                    Input.mouseLeft(mousePos, down: false); mouseHeld = false
                    k += 1
                }
            case .wait:
                try wait(p.ms(st.time) ?? 0)
            }
        }
    }

    private func moveMouse(_ xPct: Double, _ yPct: Double) {
        guard let area = Input.gameArea(pid: target) else {
            say("Could not find the game window for a click.")
            return
        }
        let pt = CGPoint(x: (area.minX + area.width * CGFloat(xPct) / 100.0).rounded(),
                         y: (area.minY + area.height * CGFloat(yPct) / 100.0).rounded())
        // A tiny real movement makes the game notice the cursor, then put it exactly on the spot.
        CGWarpMouseCursorPosition(pt)
        Input.mouseMove(CGPoint(x: pt.x + 1, y: pt.y))
        Input.mouseMove(pt)
        mousePos = pt
    }

    private func code(_ key: String) throws -> Int {
        if key == KeyTable.nav { return p.getI("mac_nav_key") }
        if key == KeyTable.interact { return p.getI("mac_interact_key") }
        guard let k = KeyTable.find(key) else { throw StopRun(why: "Stopped: unknown key '\(key)'.") }
        return k.code
    }

    private func keyDown(_ key: String) throws {
        let c = try code(key)
        Input.key(c, down: true, directTo: direct ? target : 0)
        if !held.contains(c) { held.append(c) }
    }

    private func keyUp(_ key: String) throws {
        let c = try code(key)
        Input.key(c, down: false, directTo: direct ? target : 0)
        held.removeAll { $0 == c }
    }

    private func releaseAll() {
        for c in held { Input.key(c, down: false, directTo: direct ? target : 0) }
        held.removeAll()
        if mouseHeld { Input.mouseLeft(mousePos, down: false); mouseHeld = false }
    }

    private func check(force: Bool) throws {
        if stopRequested() { throw StopRun(why: "Stopped.") }
        if !guardFocus { return }
        let t = Runner.now()
        if !force && t - lastFocusCheck < 0.05 { return }
        lastFocusCheck = t
        if Input.frontPid() != target { throw StopRun(why: "Stopped: Roblox is no longer the active app.") }
    }

    // Waits are scheduled on one running clock, so small delays never add up over a long run.
    private func wait(_ ms: Double) throws {
        due += ms
        while true {
            try check(force: false)
            let left = due - (Runner.now() - startTime) * 1000.0
            if left <= 0 { break }
            Thread.sleep(forTimeInterval: left > 20 ? 0.010 : 0.001)
        }
    }

    private func plainSleep(_ ms: Double) throws {
        let end = Runner.now() + ms / 1000.0
        while Runner.now() < end {
            if stopRequested() { throw StopRun(why: "Stopped.") }
            Thread.sleep(forTimeInterval: 0.02)
        }
    }
}
