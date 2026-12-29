import AppKit
import Carbon
import CueCore

/// A shortcut that works in every app. Carbon is still the only way to have one without asking the user
/// for permission to watch the keyboard.
final class Shortcut {
    private var ref: EventHotKeyRef?
    private let id: EventHotKeyID
    private let pressed: () -> Void

    /// Lives as long as Cue does.
    init(_ opens: Opens, _ pressed: @escaping () -> Void) {
        id = EventHotKeyID(signature: 0x43756521, id: opens.rawValue)  // "Cue!"
        self.pressed = pressed
        var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, me in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let which = id.id
            return MainActor.assumeIsolated {
                let it = Unmanaged<Shortcut>.fromOpaque(me!).takeUnretainedValue()
                // Each is told about every shortcut, and leaves the others to the next.
                guard which == it.id.id else { return OSStatus(eventNotHandledErr) }
                it.pressed()
                return noErr
            }
        }, 1, &kind, Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    /// Takes the place of the one before it. False when macOS refuses it.
    func bind(_ hotkey: Hotkey?) -> Bool {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        guard let hotkey else { return true }
        return RegisterEventHotKey(hotkey.code, Self.carbon(hotkey.mods), id, GetApplicationEventTarget(), 0, &ref) == noErr && ref != nil
    }

    private static func carbon(_ mods: Mods) -> UInt32 {
        var out = 0
        if mods.contains(.cmd) { out |= cmdKey }
        if mods.contains(.shift) { out |= shiftKey }
        if mods.contains(.opt) { out |= optionKey }
        if mods.contains(.ctrl) { out |= controlKey }
        return UInt32(out)
    }

    /// Whether macOS itself has this shortcut turned on, such as Spotlight's.
    static func taken(_ hotkey: Hotkey) -> Bool {
        var found: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&found) == noErr, let all = found?.takeRetainedValue() as? [[String: Any]] else { return false }
        let every = UInt32(cmdKey | shiftKey | optionKey | controlKey)
        return all.contains { k in
            k[kHISymbolicHotKeyEnabled] as? Bool == true
                && (k[kHISymbolicHotKeyCode] as? NSNumber)?.uint32Value == hotkey.code
                && (k[kHISymbolicHotKeyModifiers] as? NSNumber).map { $0.uint32Value & every } == carbon(hotkey.mods)
        }
    }

    /// What the current keyboard layout prints for a key, or "".
    static func text(_ code: UInt32) -> String {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return "" }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var dead: UInt32 = 0, chars = [UniChar](repeating: 0, count: 4), count = 0
        let status = data.withUnsafeBytes {
            UCKeyTranslate($0.baseAddress!.assumingMemoryBound(to: UCKeyboardLayout.self), UInt16(code), UInt16(kUCKeyActionDisplay), 0,
                           UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, chars.count, &count, &chars)
        }
        guard status == noErr, count > 0, chars[0] > 0x20, chars[0] != 0x7f else { return "" }
        return String(utf16CodeUnits: chars, count: count).uppercased()
    }
}
