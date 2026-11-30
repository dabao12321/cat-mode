import Testing
@testable import CatModeCore

/// Simulates pressing ⌃ then ⌥ then ⌘ a few ms apart, holding, then releasing in
/// reverse. Returns whether the detector fired at any point and the release time.
@discardableResult
private func tap(
    _ d: inout ChordDetector,
    at t: Double,
    hold: Double = 0.1,
    extra: Modifiers = []
) -> (fired: Bool, end: Double) {
    var fired = false
    fired = d.modifiersChanged([.control], at: t) || fired
    fired = d.modifiersChanged([.control, .option], at: t + 0.01) || fired
    fired = d.modifiersChanged(Modifiers.catChord.union(extra), at: t + 0.02) || fired
    let releaseAt = t + 0.02 + hold
    fired = d.modifiersChanged([.control, .option], at: releaseAt) || fired
    fired = d.modifiersChanged([.control], at: releaseAt + 0.01) || fired
    fired = d.modifiersChanged([], at: releaseAt + 0.02) || fired
    return (fired, releaseAt + 0.02)
}

@Test func doubleTapFires() {
    var d = ChordDetector()
    let first = tap(&d, at: 0)
    #expect(!first.fired)
    let second = tap(&d, at: first.end + 0.15)
    #expect(second.fired)
}

@Test func singleTapDoesNotFire() {
    var d = ChordDetector()
    #expect(!tap(&d, at: 0).fired)
}

@Test func slowSecondTapDoesNotFire() {
    var d = ChordDetector()
    let first = tap(&d, at: 0)
    let second = tap(&d, at: first.end + 1.0)
    #expect(!second.fired)
    // ...but the slow tap counts as a new first tap.
    let third = tap(&d, at: second.end + 0.1)
    #expect(third.fired)
}

@Test func longHoldDoesNotCount() {
    var d = ChordDetector()
    let first = tap(&d, at: 0, hold: 1.0)
    let second = tap(&d, at: first.end + 0.1)
    #expect(!second.fired)
}

@Test func keyPressDuringHoldCancels() {
    var d = ChordDetector()
    let first = tap(&d, at: 0)
    _ = d.modifiersChanged(.catChord, at: first.end + 0.1)
    d.keyPressed() // e.g. ⌃⌥⌘T, someone's real shortcut
    _ = d.modifiersChanged([], at: first.end + 0.2)
    let third = tap(&d, at: first.end + 0.3)
    #expect(!third.fired)
}

@Test func keyPressBetweenTapsCancels() {
    var d = ChordDetector()
    let first = tap(&d, at: 0)
    d.keyPressed()
    #expect(!tap(&d, at: first.end + 0.1).fired)
}

@Test func extraModifierCancels() {
    var d = ChordDetector()
    let first = tap(&d, at: 0, extra: .shift)
    #expect(!tap(&d, at: first.end + 0.1).fired)

    var d2 = ChordDetector()
    let a = tap(&d2, at: 0)
    #expect(!tap(&d2, at: a.end + 0.1, extra: .fn).fired)
}

@Test func partialChordBetweenTapsCancels() {
    var d = ChordDetector()
    let first = tap(&d, at: 0)
    _ = d.modifiersChanged([.control, .option], at: first.end + 0.05)
    _ = d.modifiersChanged([], at: first.end + 0.1)
    #expect(!tap(&d, at: first.end + 0.15).fired)
}

@Test func shiftOnlyBetweenTapsCancels() {
    var d = ChordDetector()
    let first = tap(&d, at: 0)
    _ = d.modifiersChanged([.shift], at: first.end + 0.05)
    _ = d.modifiersChanged([], at: first.end + 0.1)
    #expect(!tap(&d, at: first.end + 0.15).fired)
}

@Test func tripleTapFiresOnceThenStartsOver() {
    var d = ChordDetector()
    let a = tap(&d, at: 0)
    let b = tap(&d, at: a.end + 0.1)
    #expect(b.fired)
    let c = tap(&d, at: b.end + 0.1)
    #expect(!c.fired)
    let e = tap(&d, at: c.end + 0.1)
    #expect(e.fired)
}

@Test func catMashingDoesNotFire() {
    // Random-ish modifier soup plus key presses, like a cat sitting down.
    var d = ChordDetector()
    let soup: [Modifiers] = [
        [.shift], [.shift, .control], [.control, .option], .catChord.union(.shift),
        [.option, .command], .catChord, [.command], [], [.fn, .control], .catChord, [],
    ]
    var t = 0.0
    var fired = false
    for (i, mods) in soup.enumerated() {
        fired = d.modifiersChanged(mods, at: t) || fired
        if i % 3 == 0 { d.keyPressed() }
        t += 0.05
    }
    #expect(!fired)
}

@Test func resetClearsPendingTap() {
    var d = ChordDetector()
    let first = tap(&d, at: 0)
    d.reset()
    #expect(!tap(&d, at: first.end + 0.1).fired)
}
