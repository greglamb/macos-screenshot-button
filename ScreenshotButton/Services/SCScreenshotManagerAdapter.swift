import CoreGraphics
import ScreenCaptureKit

struct SCScreenshotManagerAdapter: ScreenshotManaging {
    func capture(_ target: CaptureTarget) async throws -> CGImage {
        let content = try await SCShareableContent.current
        switch target {
        case .window(let id):
            guard let scWindow = content.windows.first(where: { $0.windowID == id }) else {
                throw CaptureError.windowGone
            }
            let filter = SCContentFilter(desktopIndependentWindow: scWindow)
            return try await captureImage(filter: filter, points: scWindow.frame.size, sourceRect: nil)

        case .area(let rect, let displayID):
            let filter = try displayFilter(displayID: displayID, in: content)
            return try await captureImage(filter: filter, points: rect.size, sourceRect: rect)

        case .fullScreen(let displayID):
            let filter = try displayFilter(displayID: displayID, in: content)
            // No sourceRect: the whole display is the capture. Sizing off the
            // SCDisplay's own frame keeps this correct even when AppKit's
            // NSScreen geometry disagrees (mirrored or scaled displays).
            return try await captureImage(filter: filter, points: filter.contentRect.size, sourceRect: nil)
        }
    }

    private func displayFilter(
        displayID: CGDirectDisplayID,
        in content: SCShareableContent
    ) throws -> SCContentFilter {
        guard let scDisplay = content.displays.first(where: { $0.displayID == displayID }) else {
            throw CaptureError.displayGone
        }
        return SCContentFilter(display: scDisplay, excludingWindows: [])
    }

    private func captureImage(
        filter: SCContentFilter,
        points: CGSize,
        sourceRect: CGRect?
    ) async throws -> CGImage {
        let config = SCStreamConfiguration()
        if let sourceRect { config.sourceRect = sourceRect }
        let (w, h) = PixelSizing.pixels(points: points, scale: CGFloat(filter.pointPixelScale))
        config.width = w
        config.height = h
        config.showsCursor = false
        return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    }
}

enum CaptureError: Error, Equatable {
    case windowGone
    case displayGone
}
