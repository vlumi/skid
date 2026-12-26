import SkidCore
import SwiftUI

/// **Launch arguments, for screenshots and automated checks.**
///
/// Split out of `CouchGame` on the file-length limit, and it is a clean subject: none of
/// this is reachable by a player, and all of it exists because `simctl` cannot tap. A
/// screen several taps in is otherwise unreachable for a screenshot.
///
///     -skid-players N        seat N people
///     -skid-ai N             any N > 0 means "fill the grid"
///     -skid-track ID         pick a track
///     -skid-mode NAME        race | timeTrial | tournament
///     -skid-setup            open the race options
///     -skid-tracks           open the track browser (with -skid-setup)
///     -skid-colors           open seat 1's color palette (with -skid-setup)
///     -skid-tracks-library   open the track library (top → tracks)
///     -skid-share            open the first track's share sheet (with the library)
///     (a shared link is testable with `simctl openurl`, which needs no argument)
///     -skid-edit             open the editor canvas
///     -skid-edit-track ID    ...on a copy of that built-in (with -skid-edit)
///     -skid-levels           start the editor's Levels mode on (with -skid-edit)
///     -skid-testdrive        go straight into an editor test drive (with -skid-edit)
///     -skid-pro              put every seat on Pro controls
///     -skid-autostart        start the race, past the ready gate
///     -skid-demo-drive       the AI drives the human seats too (with -skid-autostart)
///     -skid-tuning           open the tuning panel (simctl cannot shake)
///     -skid-settings         open the settings sheet
///     -skid-about            open the about sheet
extension CouchGame {
    func applyLaunchArguments() {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-skid-players"),
            index + 1 < arguments.count, let count = Int(arguments[index + 1])
        {
            playerCount = max(1, min(localSeatLimit, count))
        }
        if let index = arguments.firstIndex(of: "-skid-ai"),
            index + 1 < arguments.count, let count = Int(arguments[index + 1])
        {
            // Kept for the screenshot/test launch arguments: any positive count means
            // "fill the grid", which is the only AI choice there is now.
            fillWithAI = count > 0
        }
        if let index = arguments.firstIndex(of: "-skid-track"), index + 1 < arguments.count {
            trackID = TrackLibrary.track(id: arguments[index + 1]).id
        }
        // Before `-skid-autostart`, which builds the race from whatever mode is set.
        if let named = Self.mode(from: arguments) {
            mode = named
        }
        // Straight to the race options, skipping the front door — for screenshots of
        // the setup screen, which is otherwise two taps in and unreachable from a
        // launch argument.
        if arguments.contains("-skid-setup") {
            phase = .setup
        }
        // The editor canvas, for the same reason `-skid-setup` exists: it is
        // several taps in and `simctl` cannot tap.
        if arguments.contains("-skid-edit") {
            openEditor(from: arguments)
        }
        // The track library, one level above the editor.
        if arguments.contains("-skid-tracks-library") {
            phase = .tracks
        }
        // Straight into a test drive, for the same reason the rest of these
        // exist: `simctl` cannot tap the editor's play button, so a screenshot
        // of the drive — the thing that came out blank — is otherwise
        // unreachable. Last, so the editor layout it drives is already restored.
        if arguments.contains("-skid-testdrive") {
            testDriveEditorTrack()
        }
        // Pro for everyone, so the pad itself can be screenshotted: the
        // default is Casual, and `simctl` cannot tap the scheme toggle.
        if arguments.contains("-skid-pro") {
            schemes = Array(repeating: .pro, count: schemes.count)
        }
        if arguments.contains("-skid-autostart") {
            autostart(demoDrive: arguments.contains("-skid-demo-drive"))
        }
    }

    /// `-skid-edit`, on a copy of `-skid-edit-track ID`'s built-in when one is
    /// named: an empty canvas says nothing in a screenshot.
    private func openEditor(from arguments: [String]) {
        if let index = arguments.firstIndex(of: "-skid-edit-track"),
            index + 1 < arguments.count,
            let builtin = TrackLibrary.builtins.first(where: { $0.id == arguments[index + 1] })
        {
            _ = startFrom(code: builtin.code, name: builtin.name)
        }
        phase = .editing
    }

    /// `-skid-autostart`: a running race, not the ready gate. With `demoDrive`
    /// the AI takes the human seats too — a seat nobody is holding sits on the
    /// grid while the field drives off, which is no race to photograph.
    private func autostart(demoDrive: Bool) {
        startRace()
        session?.started = true
        guard demoDrive else { return }
        for seat in 0..<humanCount {
            aiFleet.drivers[PlayerID(seat)] = AIDriver.make(aiDifficulty, gridIndex: seat)
        }
    }

    /// `-skid-mode NAME`, or nil when absent or unrecognized — an unknown name leaves the
    /// mode alone rather than guessing at one.
    private static func mode(from arguments: [String]) -> Mode? {
        guard let index = arguments.firstIndex(of: "-skid-mode"),
            index + 1 < arguments.count
        else { return nil }
        switch arguments[index + 1] {
        case "timeTrial": return .timeTrial
        case "race": return .race
        case "tournament": return .tournament
        default: return nil
        }
    }
}

/// **A launch argument that fires ONCE.** The view-level screenshot hooks
/// (`-skid-colors`, `-skid-settings`, …) used to read `ProcessInfo` straight
/// from `@State` initializers — and process arguments outlive the first
/// screen, so every later rebuild of the same view re-opened its sheet: press
/// Start in a process launched with `-skid-colors` and the palette greeted
/// you every time, forever. Reported from exactly that session. Consuming the
/// flag keeps the screenshot (the first construction still sees it) and kills
/// the haunting.
enum LaunchFlag {
    @MainActor private static var consumed: Set<String> = []

    /// True the FIRST time this flag is asked about in a launched-with state,
    /// false ever after.
    @MainActor
    static func consume(_ flag: String) -> Bool {
        guard ProcessInfo.processInfo.arguments.contains(flag),
            !consumed.contains(flag)
        else { return false }
        consumed.insert(flag)
        return true
    }
}
