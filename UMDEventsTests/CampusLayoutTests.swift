import Foundation
import Testing

@testable import UMDEvents

@MainActor
struct CampusLayoutTests {
    @Test func traditionalPhonesKeepPortraitAndSingleColumn() {
        for size in [
            CGSize(width: 320, height: 568), CGSize(width: 375, height: 667), CGSize(width: 390, height: 844),
            CGSize(width: 402, height: 874), CGSize(width: 440, height: 956), CGSize(width: 466, height: 678),
        ] {
            #expect(!CampusLayout.supportsLandscape(on: size))
            #expect(!CampusLayout.supportsLandscape(on: CGSize(width: size.height, height: size.width)))
            #expect(!CampusLayout.hasRoomForSidebar(size, accessibility: false))
        }
    }

    @Test func expandedDisplaySupportsRotationEvenWhenTheContentNeedsOneColumn() {
        let panel = CGSize(width: 669, height: 951)
        #expect(CampusLayout.supportsLandscape(on: panel))
        #expect(CampusLayout.supportsLandscape(on: CGSize(width: panel.height, height: panel.width)))
        #expect(!CampusLayout.hasRoomForSidebar(panel, accessibility: true))
        #expect(!CampusLayout.hasRoomForSidebar(CGSize(width: 550, height: 700), accessibility: false))
    }

    @Test func rotationAndResizingKeepRoomForBothPanes() {
        for size in [CGSize(width: 466, height: 678), CGSize(width: 669, height: 951)] {
            let landscape = CGSize(width: size.height, height: size.width)
            #expect(CampusLayout.hasRoomForSidebar(size, accessibility: false) == (size.width == 669))
            #expect(CampusLayout.hasRoomForSidebar(landscape, accessibility: false))
            #expect(!CampusLayout.hasRoomForSidebar(landscape, accessibility: true))
            let side = CampusLayout.sidebarWidth(landscape.width)
            #expect(side - 32 >= CampusLayout.weekWidth(available: 0, timeline: true))
            #expect(landscape.width - side >= 300)
        }
        #expect(!CampusLayout.hasRoomForSidebar(CGSize(width: 900, height: 240), accessibility: false))
    }

    @Test func dayColumnsShareOneWidthWithTheTimeGrid() {
        for width in [CGFloat(200), 250, 278, 320, 680] {
            let grid = CampusLayout.weekWidth(available: width, timeline: true)
            #expect((grid - 34) / 7 >= 36)
            #expect(grid == max(286, width))
            #expect(CampusLayout.weekWidth(available: width, timeline: false) == max(252, width))
        }
    }

    @Test func bottomCardLeavesAtLeastHalfTheMapVisible() {
        for height in [CGFloat(0), 170, 340, 600, 920] {
            let card = CampusLayout.mapCardHeight(height)
            #expect(card >= 0 && card <= height / 2)
            #expect(card <= 390)
        }
    }
}
