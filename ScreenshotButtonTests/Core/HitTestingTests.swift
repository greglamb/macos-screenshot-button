import CoreGraphics
import Testing

@testable import ScreenshotButton

@Suite("HitTesting")
struct HitTestingTests {
    private func w(_ id: CGWindowID, _ r: CGRect) -> CapturedWindow {
        CapturedWindow(id: id, frame: r, title: nil, ownerName: nil)
    }

    @Test("Empty list returns nil")
    func topmostReturnsNilForEmptyList() {
        #expect(HitTesting.topmost(at: .zero, in: []) == nil)
    }

    @Test("Point outside every frame returns nil")
    func topmostReturnsNilWhenNoneContainPoint() {
        let ws = [w(1, CGRect(x: 0, y: 0, width: 10, height: 10))]
        #expect(HitTesting.topmost(at: CGPoint(x: 100, y: 100), in: ws) == nil)
    }

    @Test("Returns frontmost window containing the point (front-to-back z-order)")
    func topmostReturnsFrontmostContainingPoint() {
        let ws = [
            w(1, CGRect(x: 0, y: 0, width: 100, height: 100)),
            w(2, CGRect(x: 0, y: 0, width: 200, height: 200)),
        ]
        #expect(HitTesting.topmost(at: CGPoint(x: 50, y: 50), in: ws)?.id == 1)
        #expect(HitTesting.topmost(at: CGPoint(x: 150, y: 150), in: ws)?.id == 2)
    }

    // MARK: - screenIndex(at:in:)

    @Test("Finds the screen containing the point in a side-by-side layout")
    func screenIndexFindsContainingScreen() {
        // Two 1000x800 displays, the second to the right of the first.
        let screens = [
            CGRect(x: 0, y: 0, width: 1000, height: 800),
            CGRect(x: 1000, y: 0, width: 1000, height: 800),
        ]
        #expect(HitTesting.screenIndex(at: CGPoint(x: 500, y: 400), in: screens) == 0)
        #expect(HitTesting.screenIndex(at: CGPoint(x: 1500, y: 400), in: screens) == 1)
    }

    @Test("A point on no screen returns nil")
    func screenIndexReturnsNilOffAllScreens() {
        let screens = [CGRect(x: 0, y: 0, width: 1000, height: 800)]
        #expect(HitTesting.screenIndex(at: CGPoint(x: 2000, y: 400), in: screens) == nil)
    }

    @Test("An empty screen list returns nil")
    func screenIndexReturnsNilForNoScreens() {
        #expect(HitTesting.screenIndex(at: .zero, in: []) == nil)
    }

    @Test("Displays offset vertically resolve to the right one")
    func screenIndexHandlesVerticalOffset() {
        // A smaller display sitting above-left of the primary, as happens with
        // a laptop under an external monitor.
        let screens = [
            CGRect(x: 0, y: 0, width: 1440, height: 900),
            CGRect(x: -200, y: 900, width: 2560, height: 1440),
        ]
        #expect(HitTesting.screenIndex(at: CGPoint(x: 100, y: 100), in: screens) == 0)
        #expect(HitTesting.screenIndex(at: CGPoint(x: 100, y: 1500), in: screens) == 1)
    }

    @Test("A pointer on a display's top edge belongs to that display")
    func screenIndexIncludesTopEdge() {
        // AppKit reports the topmost row as maxY, so `contains` alone misses it.
        let stacked = [
            CGRect(x: 0, y: 0, width: 1440, height: 900),
            CGRect(x: 0, y: 900, width: 1440, height: 900),
        ]
        #expect(HitTesting.screenIndex(at: CGPoint(x: 100, y: 900), in: stacked) == 0)
        #expect(HitTesting.screenIndex(at: CGPoint(x: 100, y: 1800), in: stacked) == 1)
        #expect(HitTesting.screenIndex(at: CGPoint(x: 100, y: 0), in: stacked) == 0)
    }
}
