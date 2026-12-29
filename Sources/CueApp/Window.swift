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
    private let tint = Box(radius: 20), wash = Wash(), band = Band()
    /// What moves, and what has it move.
    private(set) var glide = Glide()
    private var link: CADisplayLink?, last: CFTimeInterval?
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
        for v in [wash, band] { tint.addSubview(v) }
        panel.contentView = shape
        glass.frame = shape.bounds
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [unowned self] event in take(event) ? nil : event }
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .scrollWheel, .mouseMoved]) { [unowned self] event in
            guard event.window === panel, going else { return event }
            // Pointing means nothing on a page that goes, but anything else is meant for the next one.
            if event.type == .mouseMoved { return nil }
            land()
            return event
        }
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
                going = false
                glide.arrive()
                move()
                before = nil
                link?.isPaused = true
            }
            return
        }
        let opening = !panel.isVisible, turning = !opening && (before?.list.page != s.page || before?.list.inside != (s.page == .search && s.inside))
        // The page before goes as it is, and the next is only drawn once that is out of sight.
        if going && !glide.gone { return }
        if turning && !going && !s.still {
            from = glide.coming
            glide.leave()
            going = true
            run()
            return
        }
        going = false
        panel.appearance = NSAppearance(named: s.dark ? .darkAqua : .aqua)
        // A page is as high as what is on it, which is only known once it is drawn.
        if s.listed { fit(s.listHeight) }
        drawPage()
        if !s.listed, let view = page as? PageView { fit(min(view.wanted, Launcher.height)) }
        aim(opening ? .open : turning ? .page : nil)
        move()
        if !panel.isVisible {
            panel.orderFrontRegardless()
            panel.makeKey()
        }
        shade()
        if !glide.still { run() }
        focus()
    }

    /// The size the shadow was last drawn for.
    private var drawn = CGSize.zero

    /// The shadow follows what is drawn, so it can only be right after that.
    private func shade() {
        guard panel.isVisible, panel.frame.size != drawn else { return }
        drawn = panel.frame.size
        panel.displayIfNeeded()
        panel.invalidateShadow()
    }

    /// How high the page is. While the window still grows or shrinks to that, the page is laid out as it will be.
    private var high: CGFloat = Launcher.height

    private func fit(_ height: CGFloat) {
        guard height != high else { return }
        high = height
        page?.frame = whole
        page?.layoutSubtreeIfNeeded()
    }
    private var whole: CGRect { CGRect(x: 0, y: 0, width: Launcher.width, height: high) }

    // MARK: Moving

    /// What was in the list and selected when it was last drawn.
    private var before: (list: SearchPage.Shown, at: Int)?
    /// Whether the page before is still there, and how much of it was in sight when it began to go.
    private var going = false, from = 1.0

    /// Tells what moves where to go.
    private func aim(_ change: Glide.Change?) {
        let s = launcher, now = search.shown
        let change = change ?? (before?.list != now.list ? .list : before?.at != now.at ? .selection : .none)
        before = now
        let shade = s.accent == 0 ? nil : Shade.glowing(s.accent, dark: s.dark), chosen = s.listed && search.area != nil, at = search.spot
        let rest = Glide.Rest(y: Double(chosen ? at.y : 0), high: Double(chosen ? at.high : Launcher.row), x: s.listed ? 110 : 80, tall: Double(high), shade: shade, chosen: chosen)
        glide.go(rest, change, still: s.still)
    }

    /// Puts everything where it is now.
    private func move() {
        let s = launcher, plain = Look(dark: s.dark, opaque: s.opaque)
        let look = plain.tinted(glide.color.color, dark: s.dark), glow = CGFloat(min(1, max(0, glide.glow.x)))
        // To half a point, which is a pixel on most screens.
        if let frame = s.frame(height: CGFloat((glide.tall.x * 2).rounded() / 2)), panel.frame != frame {
            panel.setFrame(frame, display: false)
            panel.contentView?.layoutSubtreeIfNeeded()
        }
        wash.isHidden = !s.glows
        wash.draw(glide)
        if s.listed, let area = search.area {
            band.frame = area
            band.fade([.settings, .appearance, .setup, .pick].contains(s.page) ? (false, false) : s.more)
        }
        band.draw(glide, plain.selected.blended(withFraction: glow, of: look.selected) ?? look.selected)
        var tail = plain
        tail.mark = plain.mark.blended(withFraction: glow, of: look.mark) ?? look.mark
        if s.listed { search.move(glide, tail) }
        let coming = CGFloat(glide.coming), left = CGFloat(glide.leaving)
        page?.alphaValue = going ? left * CGFloat(from) : coming
        page?.setFrameOrigin(CGPoint(x: going ? -8 * (1 - left) : 8 * (1 - coming), y: 0))
    }

    private func run() {
        if link == nil {
            link = panel.contentView?.displayLink(target: self, selector: #selector(tick))
            link?.add(to: .main, forMode: .common)
        } else if link?.isPaused == false { return }
        last = nil
        link?.isPaused = false
    }

    @objc private func tick(_ link: CADisplayLink) {
        // After a hitch it goes on from where it was.
        advance(min(0.05, last.map { link.targetTimestamp - $0 } ?? link.duration))
        last = link.targetTimestamp
        if glide.still { link.isPaused = true }
    }

    /// Has everything move on by this many seconds.
    func advance(_ time: Double) {
        var left = time
        while going && left > 0 {
            let part = min(0.004, left)
            glide.step(part)
            left -= part
            if glide.gone { draw() }
        }
        glide.step(left)
        move()
        shade()
    }

    /// Has the next page be there at once, for a key or a click that is meant for it.
    private func land() {
        guard going else { return }
        glide.arrive()
        draw()
    }

    private func drawPage() {
        let s = launcher
        var look = Look(dark: s.dark, opaque: s.opaque)
        tint.fill = look.glass
        look = look.accented(s.accent, dark: s.dark)
        if s.listed {
            put(search)
            search.draw(look)
        } else {
            search.more.close()
            let view = pages[s.page] ?? make(s.page)
            put(view)
            view.draw(look)
        }
    }

    private func make(_ page: Page) -> PageView {
        let view: PageView = switch page {
        case .update: UpdatePage(launcher)
        case .notes, .search, .settings, .appearance, .setup, .pick, .yours: NotesPage(launcher)
        }
        pages[page] = view
        return view
    }

    private func put(_ view: NSView) {
        if page !== view {
            page?.removeFromSuperview()
            page = view
            view.translatesAutoresizingMaskIntoConstraints = true
            view.autoresizingMask = []
            tint.addSubview(view)
        }
        view.frame = whole
        view.layoutSubtreeIfNeeded()
    }

    /// The search field has the keyboard, unless something else is there to use it.
    private func focus() {
        guard launcher.listed, let field = search.typing else {
            if panel.firstResponder is NSText { panel.makeFirstResponder(nil) }
            return
        }
        if field.currentEditor() == nil {
            panel.makeFirstResponder(field)
            // Where it was, not with everything selected.
            field.currentEditor()?.selectedRange = NSRange(location: (field.stringValue as NSString).length, length: 0)
            again = true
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
        land()
        let mods = Mods(event.modifierFlags)
        if launcher.recording {
            if event.isARepeat { return true }
            launcher.send(event.keyCode == 53 && mods == [] ? .recordCancelled : .recorded(Hotkey(code: UInt32(event.keyCode), mods: mods)))
            return true
        }
        if launcher.listed && search.composing { return false }
        // Inside what was typed, the arrow moves the caret.
        if event.keyCode == 124 && launcher.page == .search && !launcher.menu && !search.atEnd { return false }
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
        case 125: self = .down
        case 126: self = .up
        case 123: self = .left
        case 124: self = .right
        case 48: self = .tab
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
