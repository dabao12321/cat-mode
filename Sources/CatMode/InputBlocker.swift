import AppKit
import CatModeCore
import os

private let log = Logger(subsystem: "dev.catmode.CatMode", category: "InputBlocker")

/// Owns a CGEventTap that sees every keyboard, trackpad and mouse event.
/// While locked it swallows all of them; it always watches modifier changes so
/// the ⌃⌥⌘ double tap can lock and unlock.
///
/// The tap runs on its own thread so a busy main thread can never stall input.
/// If this process hangs or dies, macOS drops the tap and input comes back.
final class InputBlocker {
    /// Called on the main thread whenever the lock state changes.
    var onLockChange: ((Bool) -> Void)?

    private let stateLock = NSLock()
    private var locked = false
    private var detector = ChordDetector()
    private var lockedCursor: CGPoint?

    private var tap: CFMachPort?
    private var tapThread: Thread?

    var isRunning: Bool { tap != nil }

    var isLocked: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return locked
    }

    /// Creates the event tap. Fails (returns false) until Accessibility access is granted.
    func start() -> Bool {
        guard tap == nil else { return true }

        let mask = CGEventMask.max // every event type, incl. gestures and media keys
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        // HID level sits below everything else, so dropped events never reach the
        // window server (cursor, gestures, Mission Control). Fall back to session level.
        let created = [CGEventTapLocation.cghidEventTap, .cgSessionEventTap].lazy.compactMap { location in
            CGEvent.tapCreate(
                tap: location,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: eventTapCallback,
                userInfo: refcon
            ).map { (location, $0) }
        }.first

        guard let (location, port) = created else {
            log.error("Could not create event tap; Accessibility access is probably missing")
            return false
        }
        tap = port
        log.info("Event tap created at \(location == .cghidEventTap ? "HID" : "session", privacy: .public) level")

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        let thread = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: port, enable: true)
            CFRunLoopRun()
        }
        thread.name = "CatMode.EventTap"
        thread.qualityOfService = .userInteractive
        thread.start()
        tapThread = thread
        return true
    }

    func setLocked(_ newValue: Bool) {
        stateLock.lock()
        let changed = applyLock(newValue)
        stateLock.unlock()
        if changed { notify(newValue) }
    }

    // MARK: - Tap callback (runs on the tap thread)

    fileprivate func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            log.warning("Event tap was disabled (type \(type.rawValue, privacy: .public)); re-enabling")
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }

        stateLock.lock()
        let wasLocked = locked
        var toggled = false
        switch type {
        case .flagsChanged:
            let now = ProcessInfo.processInfo.systemUptime
            if detector.modifiersChanged(Self.modifiers(from: event.flags), at: now) {
                toggled = applyLock(!wasLocked)
            }
        case .keyDown:
            detector.keyPressed()
        case .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
            if wasLocked, let lockedCursor {
                CGWarpMouseCursorPosition(lockedCursor)
            }
        default:
            break
        }
        stateLock.unlock()

        if toggled { notify(!wasLocked) }
        // Decide based on the state *before* this event: the release that locks
        // passes through normally, the release that unlocks is swallowed, so the
        // system always sees matched modifier presses and releases.
        return wasLocked ? nil : Unmanaged.passUnretained(event)
    }

    // MARK: - Helpers

    /// Must be called with `stateLock` held. Returns whether the state changed.
    private func applyLock(_ newValue: Bool) -> Bool {
        guard newValue != locked else { return false }
        locked = newValue
        detector.reset()
        lockedCursor = newValue ? CGEvent(source: nil)?.location : nil
        log.info("Cat mode \(newValue ? "ON" : "OFF", privacy: .public)")
        return true
    }

    private func notify(_ isLocked: Bool) {
        DispatchQueue.main.async { [weak self] in self?.onLockChange?(isLocked) }
    }

    private static func modifiers(from flags: CGEventFlags) -> Modifiers {
        var mods: Modifiers = []
        if flags.contains(.maskShift) { mods.insert(.shift) }
        if flags.contains(.maskControl) { mods.insert(.control) }
        if flags.contains(.maskAlternate) { mods.insert(.option) }
        if flags.contains(.maskCommand) { mods.insert(.command) }
        if flags.contains(.maskSecondaryFn) { mods.insert(.fn) }
        return mods
    }
}

private func eventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let blocker = Unmanaged<InputBlocker>.fromOpaque(refcon).takeUnretainedValue()
    return blocker.handle(type: type, event: event)
}
