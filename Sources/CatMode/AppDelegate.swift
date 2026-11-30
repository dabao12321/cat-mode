import AppKit
import ApplicationServices
import ServiceManagement
import os

private let log = Logger(subsystem: "dev.catmode.CatMode", category: "App")

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let blocker = InputBlocker()
    private let overlay = LockOverlay()
    private var statusItem: NSStatusItem!
    private var permissionTimer: Timer?

    private let stateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let lockItem = NSMenuItem(title: "Turn On Cat Mode", action: #selector(lockNow), keyEquivalent: "")
    private let permissionItem = NSMenuItem(
        title: "Grant Accessibility Access…", action: #selector(openAccessibilitySettings), keyEquivalent: ""
    )
    private let loginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleLoginItem), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.menu = buildMenu()

        blocker.onLockChange = { [weak self] locked in self?.lockChanged(locked) }
        startBlocker(prompt: true)
        refreshUI()
    }

    // MARK: - Permission + tap

    private func startBlocker(prompt: Bool) {
        if prompt {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }
        if blocker.start() {
            permissionTimer?.invalidate()
            permissionTimer = nil
            refreshUI()
            return
        }
        // Keep retrying quietly until the user flips the switch in System Settings.
        guard permissionTimer == nil else { return }
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            guard let self, AXIsProcessTrusted() else { return }
            self.startBlocker(prompt: false)
        }
    }

    // MARK: - Lock state

    private func lockChanged(_ locked: Bool) {
        if locked {
            overlay.show()
            NSSound(named: "Purr")?.play()
        } else {
            overlay.hide()
            NSSound(named: "Pop")?.play()
        }
        refreshUI()
    }

    @objc private func lockNow() {
        blocker.setLocked(true)
    }

    // MARK: - Menu

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self
        stateItem.isEnabled = false
        lockItem.target = self
        permissionItem.target = self
        loginItem.target = self

        let hint = NSMenuItem(title: "Double-tap ⌃⌥⌘ to toggle", action: nil, keyEquivalent: "")
        hint.isEnabled = false

        menu.addItem(stateItem)
        menu.addItem(hint)
        menu.addItem(.separator())
        menu.addItem(lockItem)
        menu.addItem(permissionItem)
        menu.addItem(.separator())
        menu.addItem(loginItem)
        menu.addItem(NSMenuItem(title: "Quit Cat Mode", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        return menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshUI()
    }

    private func refreshUI() {
        let locked = blocker.isLocked
        let running = blocker.isRunning

        if let button = statusItem.button {
            let symbol = locked ? "cat.fill" : "cat"
            if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Cat Mode") {
                image.isTemplate = true
                button.image = image
                button.title = ""
            } else {
                button.image = nil
                button.title = locked ? "😼" : "🐱"
            }
            button.appearsDisabled = !running
        }

        stateItem.title = !running ? "Cat Mode needs Accessibility access" : (locked ? "Cat Mode: On" : "Cat Mode: Off")
        lockItem.isHidden = !running
        permissionItem.isHidden = running
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
        startBlocker(prompt: true)
    }

    @objc private func toggleLoginItem() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            log.error("Failed to update login item: \(error.localizedDescription, privacy: .public)")
            let alert = NSAlert()
            alert.messageText = "Couldn't change Open at Login"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
        refreshUI()
    }
}
