import CoreGraphics

public enum GameResolution: String, Codable, CaseIterable, Sendable {
    case automatic
    case r1920x1080 = "1920x1080"
    case r1920x1200 = "1920x1200"
    case r2560x1440 = "2560x1440"
    case r1680x1050 = "1680x1050"

    var aspectRatio: CGFloat? {
        switch self {
        case .automatic: nil
        case .r1920x1080, .r2560x1440: 16.0 / 9.0
        case .r1920x1200, .r1680x1050: 16.0 / 10.0
        }
    }
}

/// Decides whether an automatic click would land on the Diablo III interface.
///
/// The interface scales with the height of the picture, so zones are described
/// in pixels of a 1080-line picture and work at any size. The coordinates are
/// approximations, not values taken from the game.
public enum ClickGuard {
    private enum Anchor { case left, center, right }

    private struct Zone {
        let anchor: Anchor
        let x: ClosedRange<CGFloat>
        let y: ClosedRange<CGFloat>
    }

    private static let zones = [
        Zone(anchor: .center, x: -330...330, y: 975...1080),  // skill bar and menu buttons
        Zone(anchor: .center, x: -500 ... -310, y: 900...1080),  // health globe
        Zone(anchor: .center, x: 310...500, y: 900...1080),  // resource globe
        Zone(anchor: .left, x: 0...110, y: 0...480),  // party portraits
        Zone(anchor: .left, x: 0...70, y: 1000...1080),  // chat button
        Zone(anchor: .right, x: -330...0, y: 0...340),  // minimap
    ]

    /// `point` and `window` share one coordinate space with the origin at the top left.
    public static func isInterface(_ point: CGPoint, window: CGRect, resolution: GameResolution) -> Bool {
        let picture = pictureFrame(in: window, resolution: resolution)
        guard picture.height > 0, picture.contains(point) else { return false }
        let scale = 1080 / picture.height
        let y = (point.y - picture.minY) * scale
        return zones.contains { zone in
            let origin = switch zone.anchor {
            case .left: picture.minX
            case .center: picture.midX
            case .right: picture.maxX
            }
            return zone.x.contains((point.x - origin) * scale) && zone.y.contains(y)
        }
    }

    /// The game picture inside the window, without letterbox bars.
    static func pictureFrame(in window: CGRect, resolution: GameResolution) -> CGRect {
        guard let aspect = resolution.aspectRatio, window.height > 0 else { return window }
        let width = min(window.width, window.height * aspect)
        let height = width / aspect
        return CGRect(x: window.midX - width / 2, y: window.midY - height / 2, width: width, height: height)
    }
}
