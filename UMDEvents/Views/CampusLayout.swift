import Foundation

/// Use the current window so resizing in place follows the same rules as rotation.
enum CampusLayout {
    /// Only allow rotation on displays that can fit both panes in either orientation.
    static func supportsLandscape(on display: CGSize) -> Bool {
        let shortEdge = min(display.width, display.height)
        return hasRoomForSidebar(CGSize(width: shortEdge, height: shortEdge), accessibility: false)
    }

    static func sidebarWidth(_ width: CGFloat) -> CGFloat {
        min(400, max(320, width * 0.45))
    }

    static func hasRoomForSidebar(_ size: CGSize, accessibility: Bool) -> Bool {
        !accessibility && size.height >= 280 && size.width - sidebarWidth(size.width) >= 290
    }

    static func weekWidth(available: CGFloat, timeline: Bool) -> CGFloat {
        max(available, 7 * 36 + (timeline ? 34 : 0))
    }

    static func mapCardHeight(_ height: CGFloat) -> CGFloat {
        max(0, min(390, height * 0.48))
    }
}
