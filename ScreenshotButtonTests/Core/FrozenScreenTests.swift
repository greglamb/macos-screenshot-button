import CoreGraphics
import Testing

@testable import ScreenshotButton

@Suite("FrozenScreen")
struct FrozenScreenTests {
    /// A 100x50 pt display to the right of and above the primary, at 2x.
    private static let displayFrame = CGRect(x: 1000, y: 200, width: 100, height: 50)

    private func frozen(redBlock: CGRect = .zero, menus: [OpenMenu] = []) throws -> FrozenScreen {
        FrozenScreen(
            image: try TestImage.blue(width: 200, height: 100, redBlock: redBlock),
            displayFrame: Self.displayFrame,
            menus: menus)
    }

    private func window(_ id: CGWindowID, _ frame: CGRect, pid: pid_t = 1) -> CapturedWindow {
        CapturedWindow(id: id, frame: frame, title: nil, ownerName: nil, ownerPID: pid)
    }

    // MARK: - picture(of:)

    @Test("The whole display returns the whole picture")
    func wholeDisplay() throws {
        let picture = try #require(try frozen().picture(of: Self.displayFrame))
        #expect(picture.width == 200)
        #expect(picture.height == 100)
    }

    @Test("A region is scaled to pixels and flipped to the picture's top-left origin")
    func regionIsScaledAndFlipped() throws {
        // Red block: pixels 20...59 across, 10...29 down. In points that is
        // 10...30 across and 5...15 below the top edge of the display.
        let screen = try frozen(redBlock: CGRect(x: 20, y: 10, width: 40, height: 20))
        let region = CGRect(x: 1010, y: 235, width: 20, height: 10)

        let picture = try #require(screen.picture(of: region))

        #expect(picture.width == 40)
        #expect(picture.height == 20)
        #expect(try TestImage.colors(in: picture) == [.red])
    }

    @Test("A region that runs off the display is cut at its edge")
    func regionIsClampedToDisplay() throws {
        let region = CGRect(x: 1090, y: 190, width: 500, height: 20)
        let picture = try #require(try frozen().picture(of: region))
        #expect(picture.width == 20)
        #expect(picture.height == 20)
    }

    @Test("A region on another display has no picture")
    func regionOffDisplay() throws {
        #expect(try frozen().picture(of: CGRect(x: 0, y: 0, width: 50, height: 50)) == nil)
    }

    // MARK: - frame(of:)

    private static let windowFrame = CGRect(x: 1010, y: 210, width: 40, height: 30)

    @Test("A window without open menus keeps its frame")
    func frameWithoutMenus() throws {
        #expect(try frozen().frame(of: window(1, Self.windowFrame)) == Self.windowFrame)
    }

    @Test("An open menu that touches the window grows the frame")
    func frameIncludesTouchingMenu() throws {
        // Shares only an edge with the window, as a drop-down often does.
        let menu = OpenMenu(frame: CGRect(x: 1050, y: 215, width: 20, height: 10), ownerPID: 1)
        let frame = try frozen(menus: [menu]).frame(of: window(1, Self.windowFrame))
        #expect(frame == CGRect(x: 1010, y: 210, width: 60, height: 30))
    }

    @Test("A submenu joins through its parent menu, whatever the order")
    func frameIncludesSubmenu() throws {
        let submenu = OpenMenu(frame: CGRect(x: 1070, y: 215, width: 20, height: 10), ownerPID: 1)
        let menu = OpenMenu(frame: CGRect(x: 1050, y: 215, width: 20, height: 10), ownerPID: 1)
        let frame = try frozen(menus: [submenu, menu]).frame(of: window(1, Self.windowFrame))
        #expect(frame == CGRect(x: 1010, y: 210, width: 80, height: 30))
    }

    @Test("Menus of another app, or away from the window, do not grow the frame")
    func frameIgnoresUnrelatedMenus() throws {
        let otherApp = OpenMenu(frame: CGRect(x: 1050, y: 215, width: 20, height: 10), ownerPID: 2)
        let farAway = OpenMenu(frame: CGRect(x: 1080, y: 215, width: 10, height: 10), ownerPID: 1)
        let frame = try frozen(menus: [otherApp, farAway]).frame(of: window(1, Self.windowFrame))
        #expect(frame == Self.windowFrame)
    }

    // MARK: - window(at:in:)

    @Test("A point on a menu picks the window the menu belongs to")
    func pointOnMenuPicksOwner() throws {
        let menu = OpenMenu(frame: CGRect(x: 1050, y: 215, width: 20, height: 10), ownerPID: 1)
        let owner = window(1, Self.windowFrame)
        let behind = window(2, Self.displayFrame, pid: 2)
        let screen = try frozen(menus: [menu])

        #expect(screen.window(at: CGPoint(x: 1060, y: 220), in: [owner, behind])?.id == 1)
        #expect(screen.window(at: CGPoint(x: 1060, y: 240), in: [owner, behind])?.id == 2)
    }

    @Test("A menu that touches no window of its app is captured by itself, with its submenu")
    func pointOnDetachedMenu() throws {
        let menu = OpenMenu(frame: CGRect(x: 1050, y: 215, width: 20, height: 10), ownerPID: 9)
        let submenu = OpenMenu(frame: CGRect(x: 1070, y: 215, width: 20, height: 10), ownerPID: 9)
        let behind = window(2, Self.displayFrame, pid: 2)
        let screen = try frozen(menus: [menu, submenu])

        let target = try #require(screen.window(at: CGPoint(x: 1060, y: 220), in: [behind]))

        #expect(target.id != 2)
        #expect(screen.frame(of: target) == CGRect(x: 1050, y: 215, width: 40, height: 10))
    }
}
