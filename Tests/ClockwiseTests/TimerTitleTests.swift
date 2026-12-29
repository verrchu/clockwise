import SwiftUI
import Testing

@testable import Clockwise

private let review = "Prepare quarterly product review for the "
private let berlin = "Prepare the quarterly product review for the engineering team in Berlin"
private let copenhagen =
    "Prepare quarterly product review and collect feedback from the engineering team in Copenhagen"

@MainActor
@Test(arguments: [CGFloat(1), 2])
func taskTitlesKeepShortNamesAndWrapLongNamesAtThePreviewSizes(scale: CGFloat) throws {
    func pixels(_ view: some View, height: CGFloat) throws -> Data {
        let renderer = ImageRenderer(
            content:
                view
                .frame(width: 294, height: height, alignment: .leading)
                .foregroundStyle(.white)
                .environment(\.displayScale, scale))
        renderer.scale = scale
        let image = try #require(renderer.cgImage)
        return try #require(image.dataProvider?.data) as Data
    }

    // Compare against native Text on the same display scale, without stored screenshots.
    for (name, points, extra) in [
        ("Writing", 23, 0), (review + "design team", 19, 18),
        (review + "engineering team", 19, 45), (berlin, 18, 45), (copenhagen, 18, 72),
    ] {
        let title = TimerTitle(name: name)
        let growth = title.growth(available: 300)
        #expect(growth == CGFloat(extra))
        let compact = Text(verbatim: name)
            .font(.system(size: CGFloat(points), weight: .medium))
            .lineLimit(2)
            .truncationMode(.tail)
        let rest = try pixels(title, height: 50)
        #expect(try rest == pixels(compact, height: 50))

        let full = Text(verbatim: name).font(.system(size: 23, weight: .medium))
        let opened = try pixels(title, height: 50 + growth)
        #expect(try opened == pixels(full, height: 50 + growth))
    }
}

@MainActor
@Test func titleHeightLeavesRoomForReadingsAndLimitsVeryLongNames() {
    for name in [
        String(repeating: "Quarterly review ", count: 40), String(repeating: "W", count: 200),
    ] {
        let title = TimerTitle(name: name)
        #expect(title.growth(available: 500) == 72)
        #expect(title.growth(available: 35) == 35)
        #expect(title.growth(available: 0) == 0)
        #expect(title.growth(available: -5) == 0)
        let status = TimerStatus(.paused(.init(session: .zero, total: .zero)))
        #expect(
            status.description(task: name, session: "00:00:00", total: "00:00:00").contains(name))
    }
}

@Test(arguments: [TimerView.size, TimerView.breakSize], [0, 16, 45, 80, 450] as [CGFloat])
func growingTheTitleKeepsItsHoverRegionAndRestoresThePanel(size: CGSize, top: CGFloat) {
    let screen = CGRect(x: -1200, y: 48, width: 1200, height: 760)
    var placement = TimerPlacement(visibleFrame: screen)
    let original = CGRect(origin: CGPoint(x: -720, y: screen.maxY - top - size.height), size: size)
    placement.move(to: original)
    let up = placement.growsUp(from: original, by: 45)
    #expect(up == (top >= 45))
    let resting = TimerShape.titleFrame(in: size).offsetBy(dx: original.minX, dy: original.minY)
    #expect(resting.width == 294)
    #expect(resting.height == 50)
    #expect(resting.maxX == original.maxX - 33)

    for extra: CGFloat in [1, 21, 45, 29, 4] {
        let opened = placement.panelFrame(for: size, extra: extra, up: up)
        let title = TimerShape.titleFrame(in: opened.size).offsetBy(
            dx: opened.minX, dy: opened.minY)
        #expect(title.contains(resting))
        #expect(screen.contains(opened))
        #expect(up ? opened.minY == original.minY : opened.maxY == original.maxY)
        #expect(placement.growsUp(from: opened, by: 0) == up)
    }
    #expect(placement.panelFrame(for: size) == original)
}

@Test(arguments: [true, false])
func draggingAnOpenTitleKeepsTheNewPositionOnItsDisplayOnly(up: Bool) {
    let screen = CGRect(x: 0, y: 24, width: 1280, height: 780)
    var placement = TimerPlacement(visibleFrame: screen)
    let other = placement
    let size = TimerView.size
    let original = placement.panelFrame(for: size)
    let opened = placement.panelFrame(for: size, extra: 72, up: up)
    let moved = CGRect(origin: CGPoint(x: 123, y: 346), size: opened.size)
    placement.move(to: moved)
    #expect(placement.origin(for: moved.size) == moved.origin)
    let restored = placement.panelFrame(for: size)
    #expect(restored.minX == moved.minX)
    #expect(up ? restored.minY == moved.minY : restored.maxY == moved.maxY)
    #expect(other.origin(for: size) == original.origin)
}
