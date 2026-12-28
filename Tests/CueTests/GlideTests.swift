import AppKit
import Testing
@testable import CueApp
@testable import CueCore

/// What moves in the window, and the colours it moves between.
@MainActor struct GlideTests {
    let top = Glide.Rest(y: 110, high: 44, x: 110, tall: 454, shade: Shade(0x4999f6), chosen: true)
    func rest(_ y: Double, _ shade: UInt32? = 0xfd6067, tall: Double = 454) -> Glide.Rest {
        .init(y: y, high: 44, x: 110, tall: tall, shade: shade.map { Shade($0) }, chosen: true)
    }
    func opened(still: Bool = true) -> Glide {
        var g = Glide()
        g.go(top, .open, still: still)
        return g
    }
    /// How long until this is so, by the frame.
    func time(_ g: inout Glide, _ done: (Glide) -> Bool) -> Double {
        var t = 0.0
        while !done(g) && t < 5 { g.step(1 / 120); t += 1 / 120 }
        return t
    }

    @Test func theLightSpreadsAsTheWindowOpensAndTheRestIsThereAtOnce() {
        var g = opened(still: false)
        #expect(g.spread == 0 && g.band.x == 110 && g.tall.x == 454 && g.coming == 1 && !g.still)
        g.step(0.12)
        #expect(g.spread > 0.6)
        #expect(time(&g, \.still) < 0.6 && g.spread == 1)
    }

    @Test func theHighlightIsSoonThereAndNothingOvershootsOrJumps() {
        var g = opened()
        g.go(rest(330), .selection, still: false)
        var was = g.band.x, most = 0.0, t = 0.0, there: Double?
        while !g.still {
            g.step(1 / 60)
            t += 1 / 60
            most = max(most, abs(g.band.x - was))
            was = g.band.x
            #expect(g.band.x <= 330.01 && g.lead.x <= 330.01 && g.trail.x <= g.lead.x + 0.01)
            if there == nil && abs(g.band.x - 330) < 1 { there = t }
        }
        #expect(there! < 0.25 && t < 0.8 && most < 60)
        #expect(g.color == Shade(0xfd6067) && g.before == g.color && g.reach == 0)
    }

    @Test func aChangeOfMindOnTheWayGoesOnFromThere() {
        var g = opened()
        g.go(rest(330), .selection, still: false)
        g.step(0.05)
        let at = g.band.x
        g.go(rest(110), .selection, still: false)
        #expect(g.band.x == at && at > 110 && at < 330)
        _ = time(&g, \.still)
        #expect(g.band.x == 110)
    }

    @Test func whileTypingTheHighlightIsThereAtOnceAndOnlyTheColourBlends() {
        var g = opened()
        g.go(rest(88, tall: 120), .list, still: false)
        #expect(g.band.x == 88 && g.tall.x == 120 && g.color != Shade(0xfd6067) && !g.still)
    }

    @Test func aScrolledListTakesTheHighlightAlongAlsoOnItsWay() {
        var g = opened()
        g.go(rest(154), .selection, still: false)
        g.step(0.04)
        let at = g.band.x
        g.go(rest(124), .none, still: false)
        #expect(abs(g.band.x - (at - 30)) < 0.001 && g.band.to == 124)
    }

    @Test func onePageIsGoneBeforeTheNextCanBeRead() {
        var g = opened()
        g.leave()
        #expect(g.leaving == 1 && g.coming == 0 && !g.still)
        let gone = time(&g, \.gone)
        g.go(rest(109, tall: 478), .page, still: false)
        #expect(gone < 0.07 && g.coming < 0.05 && g.tall.x == 454)
        let readable = gone + time(&g) { #expect(min($0.leaving, $0.coming) < 0.05); return $0.coming > 0.9 }
        #expect(readable < 0.2)
        _ = time(&g, \.still)
        #expect(g.leaving == 0 && g.coming == 1 && g.tall.x == 478)
        // What is on the page may come later, and make it higher.
        g.go(rest(109, tall: 300), .none, still: false)
        #expect(g.tall.x == 478 && g.tall.to == 300)
    }

    @Test func whatHasNoColourFadesAndWhatHasOneAgainComesInItsOwn() {
        var g = opened()
        g.go(rest(154, nil), .selection, still: false)
        g.step(0.05)
        #expect(g.glow.x > 0 && g.glow.x < 1 && g.color == Shade(0x4999f6))
        _ = time(&g, \.still)
        #expect(g.glow.x == 0)
        g.go(rest(198), .selection, still: false)
        #expect(g.color == Shade(0xfd6067) && g.glow.x == 0)
    }

    @Test func withLessMotionEverythingIsWhereItGoes() {
        var g = opened()
        for change in [Glide.Change.open, .page, .selection, .list] {
            g.go(rest(200, tall: 300), change, still: true)
            #expect(g.still && g.band.x == 200 && g.tall.x == 300 && g.coming == 1 && g.spread == 1)
            g.go(top, change, still: true)
        }
    }

    @Test func onlyDullColoursGlowRicher() {
        func hex(_ s: Shade) -> [Int] { let c = s.color; return [c.redComponent, c.greenComponent, c.blueComponent].map { Int(($0 * 255).rounded()) } }
        #expect(hex(Shade(0x4999f6)) == [0x49, 0x99, 0xf6])
        for good in [0x4999f6, 0x41d75a, 0xfd6067, 0xf99f0c, 0xb382d3] as [UInt32] {
            for dark in [true, false] { #expect(Shade.glowing(good, dark: dark) == Shade(good)) }
        }
        // Yellow is only olive on dark glass.
        #expect(Shade.glowing(0xfcd838, dark: false) == Shade(0xfcd838))
        let gold = hex(Shade.glowing(0xfcd838, dark: true))
        #expect(gold[0] == 255 && gold[1] < 0xd0)
        // Magnifier's grey-green and Voice Memos' grey-red.
        for dull in [0xaa9c63, 0xb3918f] as [UInt32] {
            func strength(_ s: Shade) -> Double { hypot(s.lab.y, s.lab.z) }
            #expect(strength(.glowing(dull, dark: true)) > strength(Shade(dull)) * 1.2)
        }
        #expect(Shade.glowing(0x888888, dark: true) == Shade(0x888888))
    }
}
