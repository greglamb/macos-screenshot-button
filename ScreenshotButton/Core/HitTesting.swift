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
        let index = screenFrames.firstIndex { frame in
            (frame.minX..<frame.maxX).contains(point.x) && point.y > frame.minY && point.y <= frame.maxY
        }
        return index ?? screenFrames.firstIndex { $0.contains(point) }
    }
}
