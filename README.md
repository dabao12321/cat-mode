# Cat Mode 🐈

A tiny macOS menu bar app that freezes your keyboard and trackpad when a cat sits on your laptop.

**Double-tap ⌃ Control + ⌥ Option + ⌘ Command** (all three together, twice, quickly) to turn Cat Mode on.
Every key, click, scroll, swipe and cursor movement is swallowed. A little "Cat mode on" pill shows at the
bottom of each screen. Double-tap ⌃⌥⌘ again to unlock.

## Install

```bash
make install
```

This builds `CatMode.app`, copies it to `~/Applications`, and launches it. The first launch asks for
**Accessibility** access (System Settings → Privacy & Security → Accessibility). Turn on Cat Mode there; the
app picks up the permission within a couple of seconds, no restart needed.

Use the menu bar cat to turn on **Open at Login**, or to lock from the mouse with **Turn On Cat Mode**.

## How the shortcut works

A *tap* is: ⌃⌥⌘ become held together (no Shift or Fn), stay held under 0.5 s, then all are released, with no
other key pressed in between. A *double tap* is a second tap that starts within 0.5 s of the first one ending.
It fires on the second release.

That makes it hard for a cat to trigger by accident: mashing adds other keys or modifiers, which cancels the
gesture. It also won't clash with real ⌃⌥⌘+key shortcuts, since pressing a key cancels it.

Timings live in [`ChordDetector.swift`](Sources/CatModeCore/ChordDetector.swift) (`maxHold`, `maxGap`).

## If you're ever stuck

- macOS automatically drops the event tap if the app hangs, so input comes back on its own.
- Quitting the app (e.g. `pkill CatMode` over SSH, or from another keyboard via Activity Monitor) unlocks
  immediately.
- The power button and Touch ID are never blocked.

## Known limits

- Password fields with Secure Input enabled may hide keystrokes from event taps, including the unlock chord.
  Click out of the field before locking.
- The build is ad-hoc signed, and macOS ties the Accessibility grant to the signature, so after each rebuild
  you'll be asked to re-approve. `make install` clears the stale grant for you. Set `CODESIGN_IDENTITY` to a
  real signing identity to avoid this.

## Development

```bash
make test      # chord detector unit tests (Swift Testing)
make app       # build build/CatMode.app without installing
```

- `Sources/CatModeCore/ChordDetector.swift`: double-tap detection, pure logic, fully tested.
- `Sources/CatMode/InputBlocker.swift`: the `CGEventTap` (HID level, own thread) that blocks input.
- `Sources/CatMode/LockOverlay.swift`: the on-screen "Cat mode on" pill.
- `Sources/CatMode/AppDelegate.swift`: menu bar item, permission handling, Open at Login.
