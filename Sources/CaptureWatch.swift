// KeepCursor — notices a pointer WoW left captured.
// All rights reserved. Copyright (c) 2026 Bates LLC / Daniel Bates.
//
// Watches mouse movement only: it never posts input or moves the pointer. While a
// capture is suspected, the visibility repair and the backup pointer act even if
// the system still reports the cursor as visible.

import AppKit
import CoreGraphics

enum KCLog {
    static let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/KeepCursor.log")
    static func write(_ message: String) {
        let stamp = ISO8601DateFormatter().string(from: Date())
        let line = "\(stamp) \(message)\n"
        let fm = FileManager.default
        if let size = (try? fm.attributesOfItem(atPath: url.path))?[.size] as? Int, size > 1_000_000 {
            try? fm.removeItem(at: url)
        }
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: url)
        }
    }
}

final class CaptureWatcher {
    private(set) var detector = CapturedPointerDetector()
    private var tap: CFMachPort?
    private var fallbackMonitor: Any?
    private var retryTimer: Timer?
    private var frontIsWoW = false
    private var tapEvents = 0, monEvents = 0, lastTapEvent = 0.0, beatAt = 0.0, reenables = 0
    var isEnabled: () -> Bool = { true }

    var inputMonitoringGranted: Bool { CGPreflightListenEventAccess() }

    func start() {
        updateFront(NSWorkspace.shared.frontmostApplication)
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            self?.updateFront(note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
        }
        installTap()
        installFallback()
        // Grants made later take effect without a relaunch; tick also expires verifies.
        retryTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.tap == nil, self.inputMonitoringGranted { self.installTap() }
            if let t = self.tap, !CGEvent.tapIsEnabled(tap: t) {
                if self.inputMonitoringGranted { CGEvent.tapEnable(tap: t, enable: true); self.reenables += 1; if self.reenables <= 3 { KCLog.write("event tap was disabled; re-enabled") } }
                else { CFMachPortInvalidate(t); self.tap = nil; KCLog.write("tap dropped (no Input Monitoring); using NSEvent monitor") }
            }
            let now = ProcessInfo.processInfo.systemUptime
            if self.frontIsWoW, now - self.beatAt >= 300 {
                self.beatAt = now
                KCLog.write("heartbeat WoW-front tapEvents=\(self.tapEvents) monitorEvents=\(self.monEvents) inputMonitoring=\(self.inputMonitoringGranted)")
            }
            if self.detector.tick(now: ProcessInfo.processInfo.systemUptime) == .verifyFailed {
                KCLog.write("pointer still frozen after \(CapturedPointerDetector.verifyWindow)s; next check in \(Int(self.detector.cooldown))s")
            }
        }
        KCLog.write("start v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") ?? "?") inputMonitoring=\(inputMonitoringGranted) source=\(tap != nil ? "eventTap" : "NSEvent")")
    }

    private func updateFront(_ app: NSRunningApplication?) {
        frontIsWoW = app.map { $0.bundleIdentifier?.lowercased().hasPrefix("com.blizzard.worldofwarcraft") == true } ?? false
    }

    private func installTap() {
        guard tap == nil else { return }
        let mask = CGEventMask(1 << CGEventType.mouseMoved.rawValue)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let me = Unmanaged<CaptureWatcher>.fromOpaque(refcon).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let t = me.tap { CGEvent.tapEnable(tap: t, enable: true) }
                } else {
                    let dx = Double(event.getIntegerValueField(.mouseEventDeltaX))
                    let dy = Double(event.getIntegerValueField(.mouseEventDeltaY))
                    me.tapEvents += 1
                    me.lastTapEvent = ProcessInfo.processInfo.systemUptime
                    me.handleMotion(delta: hypot(dx, dy))
                }
                return Unmanaged.passUnretained(event)
            }, userInfo: refcon) else { return }
        tap = port
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        KCLog.write("listen-only mouse event tap installed")
    }

    private func installFallback() {
        fallbackMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] e in
            guard let self else { return }
            self.monEvents += 1
            // Only drive detection when the tap is silent (no permission / disabled).
            if ProcessInfo.processInfo.systemUptime - self.lastTapEvent > 1.0 {
                self.handleMotion(delta: hypot(e.deltaX, e.deltaY))
            }
        }
    }

    private func handleMotion(delta: Double) {
        guard isEnabled() else { return }
        let mouse = NSEvent.mouseLocation
        let buttons = NSEvent.pressedMouseButtons != 0
            || CursorFixer.buttonMask(.hidSystemState) != 0
        let atEdge = NSScreen.screens.contains { screen in
            let f = screen.frame
            return f.insetBy(dx: -1, dy: -1).contains(mouse)
                && (abs(mouse.x - f.minX) <= 1 || abs(mouse.x - f.maxX) <= 1
                    || abs(mouse.y - f.minY) <= 1 || abs(mouse.y - f.maxY) <= 1)
        }
        let now = ProcessInfo.processInfo.systemUptime
        switch detector.motion(isTarget: frontIsWoW, buttons: buttons ? 1 : 0,
                               x: Double(mouse.x), y: Double(mouse.y),
                               delta: delta, atScreenEdge: atEdge, now: now) {
        case .fire:
            KCLog.write("captured pointer suspected (WoW frontmost, buttons up, pointer frozen) #\(detector.fired)")
        case .freed:
            KCLog.write("pointer moving again (\(detector.freed)/\(detector.fired))")
        default:
            break
        }
    }
}
