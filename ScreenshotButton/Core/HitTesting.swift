import CoreGraphics

enum HitTesting {
    /// `windows` must be in front-to-back z-order (index 0 is frontmost).
    static func topmost(at point: CGPoint, in windows: [CapturedWindow]) -> CapturedWindow? {
        windows.first { $0.frame.contains(point) }
    }

    /// Index of the screen whose frame contains `point`, in the same order the
    /// frames were given. Screen frames never overlap, so first-match is the
    /// only match.
    ///
    /// AppKit reports a pointer on the top row as `maxY`, which `contains`
    /// puts on the display above, or on none.
    static func screenIndex(at point: CGPoint, in screenFrames: [CGRect]) -> Int? {
        screenFrames.firstIndex {
            $0.minX <= point.x && point.x < $0.maxX && $0.minY < point.y && point.y <= $0.maxY
        } ?? screenFrames.firstIndex { $0.contains(point) }
    }
}
