import CoreGraphics
import Foundation

/// The disk. Tests stand in for it.
public protocol Files {
    /// The names in a folder, or nil when it can't be read.
    func list(_ dir: String) -> [String]?
    /// Whether it is a folder itself, not a link to one.
    func isFolder(_ path: String) -> Bool
    func exists(_ path: String) -> Bool
    func read(_ path: String) -> Data?
    /// Writes all of it or nothing, and makes its folder. False when it couldn't.
    func write(_ data: Data, to path: String) -> Bool
}

public enum Login: Sendable { case off, on, needsApproval, unavailable }

/// Why an update failed.
public enum Why: Error, Sendable { case network, untrusted, system, place, install }

/// What Cue asks of macOS. Tests stand in for it. What takes time answers with a message.
@MainActor public protocol Mac: AnyObject {
    var systemDark: Bool { get }
    /// Whether macOS was asked for less transparency, or less motion.
    var opaque: Bool { get }
    var still: Bool { get }
    /// The accent colour chosen in System Settings, as 0xRRGGBB, light enough for black text.
    var accent: UInt32 { get }

    func open(_ path: String)
    func reveal(_ path: String)
    /// Whether this app is on this Mac.
    func has(_ app: Opener) -> Bool
    /// Opens a repo's folder.
    func open(_ folder: String, in app: Opener)
    /// Asks the user for an app to use as the editor or the terminal.
    func chooseApp(_ slot: Slot)
    /// Asks the user for a folder, starting at this one.
    func chooseFolder(_ now: String?)
    /// Looks for the repos in a folder.
    func findRepos(_ folder: String)
    func copy(_ text: String)
    /// Opens a page in the user's browser.
    func browse(_ url: URL)
    /// What this Mac writes before the decimals of a number.
    var decimal: String { get }
    func running(_ path: String) -> Bool
    /// Which of these apps are open, with a place in the Dock.
    func running(among paths: [String]) -> Set<String>
    func quit(_ path: String)

    /// The name macOS shows for an app, which may not be its file's, or "".
    func appName(_ path: String) -> String
    /// The colour an app's icon is known by, as 0xRRGGBB, or 0 for an icon in greys.
    func iconColor(_ path: String) -> UInt32
    /// Works that out soon, before it is needed.
    func learnColor(_ path: String)

    /// Where a window this size goes on the screen with the pointer. macOS measures from the bottom left.
    func place(_ size: CGSize) -> CGPoint

    var login: Login { get }
    func setLogin(_ on: Bool) -> Bool
    func openLoginSettings()

    /// Has this shortcut open Cue, or its repos, or none. False when macOS refuses it.
    func bind(_ hotkey: Hotkey?, for opens: Opens) -> Bool
    /// Whether macOS itself has this shortcut turned on, such as Spotlight's.
    func taken(_ hotkey: Hotkey) -> Bool
    /// What the keyboard layout prints for a key, or "".
    func keyText(_ code: UInt32) -> String

    /// Whether this copy can replace itself.
    var updatable: Bool { get }
    func watchUpdates(_ on: Bool)
    func checkUpdate()
    func installUpdate()
    func getNotes(_ version: String)

    func after(_ seconds: Double, _ message: Message)
    func quitCue()
}
