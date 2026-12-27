import AppKit
import CueCore

/// Floats above other apps on every Space, full-screen ones too, and takes the keyboard without making Cue the
/// active app, so that the one before it has the keyboard back when it goes.
private final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    /// Keys that mean nothing here are let go without a sound.
    override func keyDown(with event: NSEvent) {}
}

/// Cue's window, which shows what the launcher says and tells it what was pressed.
final class Window: NSObject, NSWindowDelegate {
    private let launcher: Launcher
    let panel: NSPanel = Panel(contentRect: CGRect(x: 0, y: 0, width: Launcher.width, height: Launcher.height),
                              styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView], backing: .buffered, defer: false)
    private let tint = Box(radius: 20), wash = Wash()
    let search: SearchPage
    private var page: NSView?
    private var pages: [Page: PageView] = [:]
    private var drawing = false, again = false

    init(_ launcher: Launcher) {
        self.launcher = launcher
        search = SearchPage(launcher)
        super.init()
        panel.title = "Cue"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.animationBehavior = .none
        panel.autorecalculatesKeyViewLoop = true
        panel.delegate = self
        let glass = Self.glass(under: tint)
        let shape = Box(radius: 20)
        shape.layer!.masksToBounds = true
        shape.addSubview(glass)
        glass.autoresizingMask = [.width, .height]
        wash.frame = tint.bounds
        wash.autoresizingMask = [.width, .height]
        tint.addSubview(wash)
        panel.contentView = shape
        glass.frame = shape.bounds
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [unowned self] event in take(event) ? nil : event }
        NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [unowned self] event in hold(event); return event }
    }

    /// Liquid Glass where macOS has it, and a blur of the desktop before that.
    private static func glass(under view: NSView) -> NSView {
        if #available(macOS 26, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = 20
            glass.contentView = view
            return glass
        }
        let blur = NSVisualEffectView()
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        view.frame = blur.bounds
        view.autoresizingMask = [.width, .height]
        blur.addSubview(view)
        return blur
    }

    // Clicking anywhere else puts the launcher away.
    func windowDidBecomeKey(_ notification: Notification) { launcher.send(.focus(true)) }
    func windowDidResignKey(_ notification: Notification) { launcher.send(.focus(false)) }

    // MARK: Drawing

    /// Drawing may itself have something to tell the launcher, such as that the window has the keyboard.
    func draw() {
        if drawing { again = true; return }
        drawing = true
        defer { drawing = false }
        repeat {
            again = false
            drawOnce()
        } while again
    }

    private func drawOnce() {
        let s = launcher
        guard s.shown else {
            // Hidden, the Q has to keep still too.
            if panel.isVisible {
                drawPage()
                panel.orderOut(nil)
            }
            return
        }
        panel.appearance = NSAppearance(named: s.dark ? .darkAqua : .aqua)
        // A page is as high as what is on it, which is only known once it is drawn.
        if s.page == .search { fit(s.searchHeight) }
        drawPage()
        if s.page != .search, let view = page as? PageView { fit(min(view.wanted, Launcher.height)) }
        let resized = panel.frame.size != drawn || !panel.isVisible
        drawn = panel.frame.size
        if !panel.isVisible {
            panel.orderFrontRegardless()
            panel.makeKey()
        }
        if resized {
            // The shadow follows what is drawn, so it can only be right after that.
            panel.displayIfNeeded()
            panel.invalidateShadow()
        }
        focus()
    }

    /// The size the shadow was last drawn for.
    private var drawn = CGSize.zero

    private func fit(_ height: CGFloat) {
        guard let frame = launcher.frame(height: height), panel.frame != frame else { return }
        panel.setFrame(frame, display: false)
        panel.contentView?.layoutSubtreeIfNeeded()
        page?.frame = tint.bounds
        page?.layoutSubtreeIfNeeded()
    }

    private func drawPage() {
        let s = launcher
        var look = Look(dark: s.dark, opaque: s.opaque)
        tint.fill = look.glass
        look = look.accented(s.accent, dark: s.dark)
        if s.page == .search {
            // From where the colour was, but not from another page or from the last time.
            let moving = page === search && panel.isVisible && !s.still
            put(search)
            search.draw(look)
            wash.draw(look.wash, at: search.spot, moving: moving)
        } else {
            search.more.close()
            let view = pages[s.page] ?? make(s.page)
            put(view)
            view.draw(look)
            wash.draw(look.wash, at: CGPoint(x: 80, y: 0), moving: false)
        }
    }

    private func make(_ page: Page) -> PageView {
        let view: PageView = switch page {
        case .update: UpdatePage(launcher)
        case .notes: NotesPage(launcher)
        case .hidden: HiddenPage(launcher)
        case .settings, .search: SettingsPage(launcher)
        }
        pages[page] = view
        return view
    }

    private func put(_ view: NSView) {
        if page !== view {
            page?.removeFromSuperview()
            page = view
            view.translatesAutoresizingMaskIntoConstraints = true
            view.autoresizingMask = [.width, .height]
            tint.addSubview(view)
        }
        panel.contentView?.layoutSubtreeIfNeeded()
        view.frame = tint.bounds
    }

    /// The search field has the keyboard, unless something else is there to use it.
    private func focus() {
        let typing = launcher.page == .search && !launcher.menu
        if typing && search.field.currentEditor() == nil {
            panel.makeFirstResponder(search.field)
            // Where it was, not with everything selected.
            search.field.currentEditor()?.selectedRange = NSRange(location: (search.field.stringValue as NSString).length, length: 0)
            again = true
        } else if !typing && search.field.currentEditor() != nil {
            panel.makeFirstResponder(nil)
        }
    }

    // MARK: Keys

    /// ⌘ on its own shows the numbers. With another modifier it is on its way to something else.
    func hold(_ event: NSEvent) {
        let on = Mods(event.modifierFlags) == .cmd
        if event.window === panel && on != launcher.holding { launcher.send(.holding(on)) }
    }

    /// Before anything else sees a key, so that ⌘ shortcuts can be recorded too.
    func take(_ event: NSEvent) -> Bool {
        guard event.window === panel else { return false }
        let mods = Mods(event.modifierFlags)
        if launcher.recording {
            if event.isARepeat { return true }
            launcher.send(event.keyCode == 53 && mods == [] ? .recordCancelled : .recorded(Hotkey(code: UInt32(event.keyCode), mods: mods)))
            return true
        }
        if launcher.page == .search && search.composing { return false }
        if let key = Key(event), let message = launcher.message(for: key, mods) {
            launcher.send(message)
            return true
        }
        // Behind the menu nothing is typed.
        return launcher.menu && !mods.contains(.cmd)
    }
}

extension Mods {
    init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.command) { insert(.cmd) }
        if flags.contains(.shift) { insert(.shift) }
        if flags.contains(.option) { insert(.opt) }
        if flags.contains(.control) { insert(.ctrl) }
    }
}

extension Key {
    init?(_ event: NSEvent) {
        switch event.keyCode {
        case 123: self = .left
        case 124: self = .right
        case 125: self = .down
        case 126: self = .up
        case 121: self = .pageDown
        case 116: self = .pageUp
        case 36, 76: self = .enter
        case 53: self = .escape
        default:
            // The row of digits is that with ⌘ on every keyboard, also where it types something else, as in French.
            if event.modifierFlags.contains(.command), let n = [18, 19, 20, 21, 23, 22, 26, 28].firstIndex(of: event.keyCode) {
                self = .char(Character("\(n + 1)"))
                return
            }
            // What the key is with ⌘, which is a Latin letter on keyboards that type other ones.
            guard let c = event.characters(byApplyingModifiers: .command)?.lowercased().first else { return nil }
            self = .char(c)
        }
    }
}
