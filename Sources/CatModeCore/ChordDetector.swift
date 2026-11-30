/// Modifier keys the detector cares about. Caps Lock and the like are ignored.
public struct Modifiers: OptionSet, Hashable, Sendable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }

    public static let shift = Modifiers(rawValue: 1 << 0)
    public static let control = Modifiers(rawValue: 1 << 1)
    public static let option = Modifiers(rawValue: 1 << 2)
    public static let command = Modifiers(rawValue: 1 << 3)
    public static let fn = Modifiers(rawValue: 1 << 4)

    /// The Cat Mode chord: ⌃⌥⌘.
    public static let catChord: Modifiers = [.control, .option, .command]
}

/// Detects a "double tap" of a modifier chord, e.g. ⌃⌥⌘ ⌃⌥⌘.
///
/// A *tap* is: the chord becomes held (exactly those modifiers, nothing else),
/// stays held no longer than `maxHold`, and is fully released, with no regular
/// key pressed and no extra modifier added in between.
/// A *double tap* is two taps where the second chord is completed within
/// `maxGap` of the first one being released. It fires on the second release, so
/// the system never ends up with a half-seen modifier press.
public struct ChordDetector: Sendable {
    public var chord: Modifiers
    public var maxHold: Double
    public var maxGap: Double

    /// Modifiers seen on the previous flags change.
    private var previous: Modifiers = []
    /// When the chord became fully held, if it is currently being held.
    private var chordStart: Double?
    /// The current hold was spoiled by a key press or an extra modifier.
    private var chordDirty = false
    /// Release time of a valid first tap waiting for its second tap.
    private var firstTapReleasedAt: Double?

    public init(chord: Modifiers = .catChord, maxHold: Double = 0.5, maxGap: Double = 0.5) {
        self.chord = chord
        self.maxHold = maxHold
        self.maxGap = maxGap
    }

    /// Feed the current modifier state. Returns true when a double tap completes.
    public mutating func modifiersChanged(_ modifiers: Modifiers, at time: Double) -> Bool {
        defer { previous = modifiers }

        guard let start = chordStart else {
            if modifiers == chord {
                if let released = firstTapReleasedAt, time - released > maxGap {
                    firstTapReleasedAt = nil
                }
                chordStart = time
                chordDirty = false
            } else if !modifiers.subtracting(chord).isEmpty {
                // Some other modifier (shift, fn) got involved: not our gesture.
                firstTapReleasedAt = nil
            } else if modifiers.isEmpty && !previous.isEmpty {
                // Pressed part of the chord and let go without completing it.
                firstTapReleasedAt = nil
            }
            return false
        }

        if !modifiers.subtracting(chord).isEmpty {
            chordDirty = true
        }
        guard modifiers.isEmpty else { return false }

        // Chord fully released: was it a clean, quick tap?
        chordStart = nil
        guard !chordDirty, time - start <= maxHold else {
            firstTapReleasedAt = nil
            return false
        }
        if let released = firstTapReleasedAt, start - released <= maxGap {
            firstTapReleasedAt = nil
            return true
        }
        firstTapReleasedAt = time
        return false
    }

    /// Feed a regular (non-modifier) key press. Any key press cancels the gesture.
    public mutating func keyPressed() {
        if chordStart != nil {
            chordDirty = true
        }
        firstTapReleasedAt = nil
    }

    public mutating func reset() {
        previous = []
        chordStart = nil
        chordDirty = false
        firstTapReleasedAt = nil
    }
}
