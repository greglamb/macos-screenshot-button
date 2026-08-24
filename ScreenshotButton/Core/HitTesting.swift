import CoreGraphics

enum HitTesting {
    /// `windows` must be in front-to-back z-order (index 0 is frontmost).
    static func topmost(at point: CGPoint, in windows: [CapturedWindow]) -> CapturedWindow? {
        windows.first { $0.frame.contains(point) }
    }

    /// Index of the screen whose frame contains `point`, in the same order the
    /// frames were given. Screen frames never overlap, so first-match is the
    /// only match.
    static func screenIndex(at point: CGPoint, in screenFrames: [CGRect]) -> Int? {
        screenFrames.firstIndex { $0.contains(point) }
    }
}
