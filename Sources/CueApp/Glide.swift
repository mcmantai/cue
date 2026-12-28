import Foundation

/// A number that is drawn towards where it should be. It keeps its speed when that changes, so that quick keys never make it jump.
struct Pull {
    private(set) var x: Double, to: Double
    private var speed = 0.0
    /// The higher, the sooner it is there.
    private let pace: Double

    init(_ x: Double = 0, pace: Double) {
        self.x = x
        to = x
        self.pace = pace
    }

    mutating func aim(_ to: Double) { self.to = to }
    mutating func jump(_ to: Double) { self.to = to; arrive() }
    /// Goes along with what it is on, as when a list is scrolled.
    mutating func shift(_ by: Double) { x += by; to += by }
    mutating func arrive() { x = to; speed = 0 }
    mutating func step(_ d: Double) {
        speed += (pace * pace * (to - x) - 2 * pace * speed) * d
        x += speed * d
    }
    var still: Bool { abs(to - x) < 0.002 * (1 + abs(to)) && abs(speed) < 0.02 * (1 + abs(to)) }
}

/// Everything in the window that moves, and when it is where.
struct Glide {
    /// What the window should look like once nothing moves.
    struct Rest: Equatable {
        /// The middle of what is selected, from the top of the window, and how high it is.
        var y: Double, high: Double
        /// How far from the left the light is.
        var x: Double
        /// How high the window is.
        var tall: Double
        /// What is selected has no colour when its icon has none.
        var shade: Shade?
        /// Whether something is selected.
        var chosen: Bool
    }
    enum Change {
        /// The window appears.
        case open
        /// To another page.
        case page
        /// Something else is selected.
        case selection
        /// Something else is in the list, as while typing. A highlight that slides about then would be in the way.
        case list
        /// All stayed as it was, but may be scrolled.
        case none
    }

    private(set) var rest = Rest(y: 0, high: 44, x: 110, tall: 0, shade: nil, chosen: false)
    /// The light that leads the way, and the one that follows it with the colour from before.
    private(set) var lead = Pull(pace: 30), trail = Pull(pace: 15)
    private var near = [Pull](repeating: Pull(pace: 26), count: 3), far = [Pull](repeating: Pull(pace: 12), count: 3)
    private(set) var x = Pull(pace: 26), glow = Pull(pace: 26)
    /// The highlight: its middle, how high it is and whether it is there.
    private(set) var band = Pull(pace: 36), high = Pull(44, pace: 36), seen = Pull(pace: 26)
    private(set) var tall = Pull(pace: 30)
    /// How far the change to another page is.
    private var page = Pull(1, pace: 26)
    private var since = 9.0

    mutating func go(_ to: Rest, _ change: Change, still: Bool) {
        let from = rest
        rest = to
        if still || change == .open {
            arrive()
            if !still { since = 0 }
            return
        }
        if change == .none {
            for p in [\Glide.lead, \.trail, \.band] as [WritableKeyPath<Glide, Pull>] { self[keyPath: p].shift(to.y - from.y) }
        } else {
            lead.aim(to.y)
            trail.aim(to.y)
            if change == .list { band.jump(to.y) } else { band.aim(to.y) }
        }
        if change == .list { high.jump(to.high) } else { high.aim(to.high) }
        if change == .list { tall.jump(to.tall) } else { tall.aim(to.tall) }
        x.aim(to.x)
        // What wasn't seen has nowhere to come from.
        if seen.x < 0.01 && to.chosen { band.jump(to.y); high.jump(to.high) }
        if change == .list { seen.jump(to.chosen ? 1 : 0) } else { seen.aim(to.chosen ? 1 : 0) }
        glow.aim(to.shade == nil ? 0 : 1)
        if let lab = to.shade?.lab {
            for i in 0..<3 {
                if glow.x < 0.01 { near[i].jump(lab[i]); far[i].jump(lab[i]) } else { near[i].aim(lab[i]); far[i].aim(lab[i]) }
            }
        }
    }

    /// Has the page go, so that another can come.
    mutating func leave() {
        page.jump(0)
        page.aim(1)
    }

    /// Has everything be where it should.
    mutating func arrive() {
        for p in [\Glide.lead, \.trail, \.band] as [WritableKeyPath<Glide, Pull>] { self[keyPath: p].jump(rest.y) }
        high.jump(rest.high)
        x.jump(rest.x)
        tall.jump(rest.tall)
        seen.jump(rest.chosen ? 1 : 0)
        glow.jump(rest.shade == nil ? 0 : 1)
        if let lab = rest.shade?.lab { for i in 0..<3 { near[i].jump(lab[i]); far[i].jump(lab[i]) } }
        page.jump(1)
        since = 9
    }

    private var all: [Pull] { [lead, trail, x, glow, band, high, seen, tall, page] + near + far }
    var still: Bool { since > 0.6 && all.allSatisfy(\.still) }

    mutating func step(_ time: Double) {
        since += time
        var left = time
        while left > 0 {
            let d = min(0.002, left)
            left -= d
            lead.step(d); trail.step(d); x.step(d); glow.step(d); band.step(d); high.step(d); seen.step(d); tall.step(d); page.step(d)
            for i in 0..<3 { near[i].step(d); far[i].step(d) }
        }
        if still { arrive() }
    }

    var color: Shade { Shade(lab: SIMD3(near[0].x, near[1].x, near[2].x)) }
    var before: Shade { Shade(lab: SIMD3(far[0].x, far[1].x, far[2].x)) }
    /// How much of the light there is as the window opens: it comes from the icon and spreads.
    var spread: Double { 1 - pow(1 - min(1, since / 0.42), 4) }
    /// How far the light behind stays behind, which draws it out.
    var reach: Double { min(90, abs(lead.x - trail.x) / 2) }

    /// The page before is gone before the next can be read, so that two texts never lie over each other.
    var leaving: Double { max(0, 1 - page.x * 2.6) }
    /// Whether the page before can no longer be seen.
    var gone: Bool { leaving <= 0 }
    var coming: Double { min(1, max(0, (page.x - 0.38) / 0.62)) }
    /// How much an icon has grown whose row has its middle here.
    func grown(_ y: Double) -> Double { seen.x * max(0, 1 - abs(y - band.x) / 44) }
}
