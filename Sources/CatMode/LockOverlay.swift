import AppKit

/// A small "Cat mode on" pill shown at the bottom of every screen while locked.
/// It ignores the mouse and never takes focus, so it can't be the thing the cat breaks.
final class LockOverlay {
    private var panels: [NSPanel] = []

    func show() {
        hide()
        for screen in NSScreen.screens {
            let panel = makePanel(on: screen)
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.2
                panel.animator().alphaValue = 1
            }
            panels.append(panel)
        }
    }

    func hide() {
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
    }

    private func makePanel(on screen: NSScreen) -> NSPanel {
        let size = NSSize(width: 440, height: 76)
        let frame = screen.visibleFrame
        let origin = NSPoint(x: frame.midX - size.width / 2, y: frame.minY + 48)

        let panel = NSPanel(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .screenSaver
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let background = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        background.material = .hudWindow
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 18
        background.layer?.masksToBounds = true

        let emoji = NSTextField(labelWithString: "🐈")
        emoji.font = .systemFont(ofSize: 34)

        let title = NSTextField(labelWithString: "Cat mode on")
        title.font = .systemFont(ofSize: 17, weight: .semibold)
        let hint = NSTextField(labelWithString: "Keyboard & trackpad frozen · double-tap ⌃⌥⌘ to unlock")
        hint.font = .systemFont(ofSize: 12)
        hint.textColor = .secondaryLabelColor

        let text = NSStackView(views: [title, hint])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 2

        let row = NSStackView(views: [emoji, text])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 14
        row.translatesAutoresizingMaskIntoConstraints = false

        background.addSubview(row)
        NSLayoutConstraint.activate([
            row.centerXAnchor.constraint(equalTo: background.centerXAnchor),
            row.centerYAnchor.constraint(equalTo: background.centerYAnchor),
        ])
        panel.contentView = background
        return panel
    }
}
